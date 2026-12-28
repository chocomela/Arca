import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FinancesRepository repo;
  late int bankId;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(
      name: 'Mi Bodega',
      pin: '123456',
      profileType: 'business',
    );
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
    final banks = await repo.listBanks();
    bankId = banks.firstWhere((b) => b.name == 'Efectivo').id;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<int> createProductWithStock(String name, int stock) async {
    final id = await repo.createProduct(
      name: name,
      costCents: 500,
      priceCents: 1000,
    );
    if (stock > 0) {
      await repo.addMovement(productId: id, type: 'in', quantity: stock);
    }
    return id;
  }

  Future<int> ventasCategoryId() async {
    final categories = await repo.listCategories(direction: 'income');
    return categories.firstWhere((c) => c.name == 'Ventas').id;
  }

  test('createSale con stock suficiente descuenta stock, crea tx income y movimiento', () async {
    final productId = await createProductWithStock('A', 10);
    final ventasId = await ventasCategoryId();

    final result = await repo.createSale(
      bankId: bankId,
      date: DateTime(2026, 6, 15, 10),
      lines: [(productId: productId, quantity: 3, unitPriceCents: 1000)],
    );

    expect(result.saleId, greaterThan(0));
    expect(result.transactionId, greaterThan(0));
    expect(await repo.stockForProduct(productId), 7);

    final tx = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(result.transactionId))).getSingle();
    expect(tx.profileId, greaterThan(0));
    expect(tx.direction, 'income');
    expect(tx.amountCents, 3000);
    expect(tx.categoryId, ventasId);
    expect(tx.bankId, bankId);
    expect(tx.periodKey, isNull);
    expect(tx.isAntExpense, isFalse);
    expect(tx.deletedAt, isNull);

    final movement =
        await (db.select(db.inventoryMovements)..where(
              (m) =>
                  m.referenceType.equals('sale') &
                  m.referenceId.equals(result.saleId),
            ))
            .getSingle();
    expect(movement.productId, productId);
    expect(movement.type, 'out');
    expect(movement.quantity, 3);
    expect(movement.unitCostCents, isNull);
    expect(movement.deletedAt, isNull);

    final saleRow = await (db.select(
      db.sales,
    )..where((s) => s.id.equals(result.saleId))).getSingle();
    expect(saleRow.transactionId, result.transactionId);
    expect(saleRow.subtotalCents, 3000);
    expect(saleRow.taxCents, 0);
    expect(saleRow.totalCents, 3000);
    expect(saleRow.isPaid, isTrue);
    expect(saleRow.paidDate, isNotNull);

    final sale = await repo.getSale(result.saleId);
    expect(sale, isNotNull);
    expect(sale!.bankName, 'Efectivo');
    expect(sale.bankCurrency, 'VES');
    expect(sale.customerName, isNull);
    expect(sale.totalCents, 3000);
    expect(sale.lines.length, 1);
    expect(sale.lines.single.productId, productId);
    expect(sale.lines.single.productName, 'A');
    expect(sale.lines.single.quantity, 3);
    expect(sale.lines.single.unitPriceCents, 1000);
    expect(sale.lines.single.lineTotalCents, 3000);
    expect(sale.itemCount, 3);

    final listed = (await repo.listSales()).items;
    expect(listed.length, 1);
    expect(listed.single.id, result.saleId);

    final transactions = await repo.listTransactions(limit: 100);
    expect(transactions.any((t) => t.id == result.transactionId), isTrue);
    expect(
      transactions.firstWhere((t) => t.id == result.transactionId).description,
      startsWith('Venta #'),
    );
  });

  test('createSale con stock insuficiente no persiste nada', () async {
    final pA = await createProductWithStock('A', 10);
    final pB = await createProductWithStock('B', 2);

    await expectLater(
      repo.createSale(
        bankId: bankId,
        date: DateTime(2026, 6, 15),
        lines: [
          (productId: pA, quantity: 3, unitPriceCents: 1000),
          (productId: pB, quantity: 5, unitPriceCents: 1000),
        ],
      ),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'message',
          'Stock insuficiente para B: hay 2, pides 5',
        ),
      ),
    );

    expect(await repo.stockForProduct(pA), 10);
    expect(await repo.stockForProduct(pB), 2);
    expect((await repo.listSales()).items, isEmpty);
    expect(await (db.select(db.sales)).get(), isEmpty);
    expect(await (db.select(db.transactions)).get(), isEmpty);
    final outs = await (db.select(
      db.inventoryMovements,
    )..where((m) => m.type.equals('out'))).get();
    expect(outs, isEmpty);
  });

  test('createSale valida líneas vacías, cantidades y total', () async {
    final productId = await createProductWithStock('A', 10);

    await expectLater(
      repo.createSale(
        bankId: bankId,
        date: DateTime(2026, 6, 15),
        lines: const [],
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.createSale(
        bankId: bankId,
        date: DateTime(2026, 6, 15),
        lines: [(productId: productId, quantity: 0, unitPriceCents: 1000)],
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.createSale(
        bankId: bankId,
        date: DateTime(2026, 6, 15),
        lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
        taxCents: -1,
      ),
      throwsA(isA<ProfileException>()),
    );
    expect((await repo.listSales()).items, isEmpty);
    expect(await repo.stockForProduct(productId), 10);
  });

  test(
    'createSale con taxCents > 0 y isPaid=false conserva la transacción',
    () async {
      final productId = await createProductWithStock('A', 10);

      final result = await repo.createSale(
        bankId: bankId,
        customerId: null,
        date: DateTime(2026, 6, 15),
        lines: [
          (productId: productId, quantity: 2, unitPriceCents: 1500),
          (productId: productId, quantity: 1, unitPriceCents: 1000),
        ],
        taxCents: 500,
        isPaid: false,
      );

      final sale = await repo.getSale(result.saleId);
      expect(sale!.subtotalCents, 4000);
      expect(sale.taxCents, 500);
      expect(sale.totalCents, 4500);
      expect(sale.isPaid, isFalse);
      expect(sale.paidDate, isNull);
      expect(sale.lines.length, 2);

      // La transacción siempre existe aunque la venta esté pendiente de cobro.
      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(result.transactionId))).getSingle();
      expect(tx.amountCents, 4500);
      expect(tx.deletedAt, isNull);
      expect(await repo.stockForProduct(productId), 7);
    },
  );

  test('createSale crea la categoría Ventas si no existe', () async {
    final productId = await createProductWithStock('A', 10);
    final categories = await repo.listCategories(direction: 'income');
    final ventas = categories.firstWhere((c) => c.name == 'Ventas');
    await repo.deleteCategory(ventas.id);

    final result = await repo.createSale(
      bankId: bankId,
      date: DateTime(2026, 6, 15),
      lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
    );

    final newCategories = await repo.listCategories(direction: 'income');
    final recreated = newCategories.firstWhere((c) => c.name == 'Ventas');
    final tx = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(result.transactionId))).getSingle();
    expect(tx.categoryId, recreated.id);
  });

  test(
    'deleteSale restaura stock, borra líneas y soft-delete tx/venta',
    () async {
      final productId = await createProductWithStock('A', 10);
      final result = await repo.createSale(
        bankId: bankId,
        date: DateTime(2026, 6, 15),
        lines: [(productId: productId, quantity: 4, unitPriceCents: 1000)],
      );
      expect(await repo.stockForProduct(productId), 6);

      await repo.deleteSale(result.saleId);

      expect(await repo.stockForProduct(productId), 10);
      expect((await repo.listSales()).items, isEmpty);
      expect(await repo.getSale(result.saleId), isNull);

      final saleRow = await (db.select(
        db.sales,
      )..where((s) => s.id.equals(result.saleId))).getSingle();
      expect(saleRow.deletedAt, isNotNull);

      final lines = await (db.select(
        db.saleLines,
      )..where((l) => l.saleId.equals(result.saleId))).get();
      expect(lines, hasLength(1));
      expect(lines.single.deletedAt, isNotNull);

      final movement = await (db.select(
        db.inventoryMovements,
      )..where((m) => m.referenceId.equals(result.saleId))).getSingle();
      expect(movement.deletedAt, isNotNull);

      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(result.transactionId))).getSingle();
      expect(tx.deletedAt, isNotNull);
      final activeTx = await repo.listTransactions(limit: 100);
      expect(activeTx.any((t) => t.id == result.transactionId), isFalse);

      await expectLater(
        repo.deleteSale(result.saleId),
        throwsA(isA<ProfileException>()),
      );
    },
  );

  test(
    'markSalePaid / markSaleUnpaid actualizan campos sin tocar la transacción',
    () async {
      final productId = await createProductWithStock('A', 10);
      final result = await repo.createSale(
        bankId: bankId,
        date: DateTime(2026, 6, 15),
        lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
        isPaid: false,
      );
      expect((await repo.getSale(result.saleId))!.isPaid, isFalse);

      final paidDate = DateTime(2026, 6, 20, 12);
      await repo.markSalePaid(result.saleId, paidDate: paidDate);
      var sale = await repo.getSale(result.saleId);
      expect(sale!.isPaid, isTrue);
      expect(sale.paidDate, paidDate);

      await repo.markSaleUnpaid(result.saleId);
      sale = await repo.getSale(result.saleId);
      expect(sale!.isPaid, isFalse);
      expect(sale.paidDate, isNull);

      // La transacción permanece activa en ambos cambios.
      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(result.transactionId))).getSingle();
      expect(tx.deletedAt, isNull);
    },
  );

  test(
    'listSales filtra por rango de fechas, cliente y onlyUnpaid con orden DESC',
    () async {
      final productId = await createProductWithStock('A', 20);
      final juan = await repo.createCustomer(name: 'Juan');
      final ana = await repo.createCustomer(name: 'Ana');

      final s1 = await repo.createSale(
        bankId: bankId,
        customerId: juan,
        date: DateTime(2026, 1, 10),
        lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
      );
      final s2 = await repo.createSale(
        bankId: bankId,
        customerId: ana,
        date: DateTime(2026, 2, 10),
        lines: [(productId: productId, quantity: 2, unitPriceCents: 1000)],
        isPaid: false,
      );
      final s3 = await repo.createSale(
        bankId: bankId,
        customerId: juan,
        date: DateTime(2026, 2, 15),
        lines: [(productId: productId, quantity: 1, unitPriceCents: 2000)],
      );

      final all = (await repo.listSales()).items;
      expect(all.map((s) => s.id).toList(), [s3.saleId, s2.saleId, s1.saleId]);

      final feb = (await repo.listSales(
        from: DateTime(2026, 2, 1),
        to: DateTime(2026, 3, 1),
      )).items;
      expect(feb.map((s) => s.id).toList(), [s3.saleId, s2.saleId]);

      final onlyJuan = (await repo.listSales(customerId: juan)).items;
      expect(onlyJuan.map((s) => s.id).toList(), [s3.saleId, s1.saleId]);

      final unpaid = (await repo.listSales(onlyUnpaid: true)).items;
      expect(unpaid.map((s) => s.id).toList(), [s2.saleId]);

      final limited = (await repo.listSales(limit: 1, offset: 1)).items;
      expect(limited.map((s) => s.id).toList(), [s2.saleId]);

      final withCustomer = await repo.getSale(s3.saleId);
      expect(withCustomer!.customerId, juan);
      expect(withCustomer.customerName, 'Juan');
    },
  );

  test('salesByMonth agrupa ventas no eliminadas por mes', () async {
    final productId = await createProductWithStock('A', 20);
    await repo.createSale(
      bankId: bankId,
      date: DateTime(2026, 4, 10),
      lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
    );
    await repo.createSale(
      bankId: bankId,
      date: DateTime(2026, 5, 5),
      lines: [(productId: productId, quantity: 1, unitPriceCents: 2000)],
    );
    final toDelete = await repo.createSale(
      bankId: bankId,
      date: DateTime(2026, 5, 6),
      lines: [(productId: productId, quantity: 1, unitPriceCents: 5000)],
    );
    await repo.deleteSale(toDelete.saleId);

    final result = await repo.salesByMonth(
      months: 3,
      now: DateTime(2026, 6, 15),
    );
    expect(result.map((r) => r.monthKey).toList(), [
      '2026-04',
      '2026-05',
      '2026-06',
    ]);
    expect(result[0].totalCents, 1000);
    expect(result[0].count, 1);
    expect(result[1].totalCents, 2000);
    expect(result[1].count, 1);
    expect(result[2].totalCents, 0);
    expect(result[2].count, 0);
  });
}

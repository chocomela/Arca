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
      costCents: 400,
      priceCents: 1000,
    );
    if (stock > 0) {
      await repo.addMovement(productId: id, type: 'in', quantity: stock);
    }
    return id;
  }

  Future<int> costoVentasCategoryId() async {
    final categories = await repo.listCategories(direction: 'expense');
    return categories.firstWhere((c) => c.name == 'Costo de ventas').id;
  }

  test(
    'createPurchase básico sube stock, crea movimiento in y tx expense',
    () async {
      final productId = await createProductWithStock('A', 5);
      final costoVentasId = await costoVentasCategoryId();

      final result = await repo.createPurchase(
        bankId: bankId,
        date: DateTime(2026, 6, 15, 10),
        lines: [(productId: productId, quantity: 20, unitCostCents: 400)],
      );

      expect(result.purchaseId, greaterThan(0));
      expect(result.transactionId, greaterThan(0));
      expect(await repo.stockForProduct(productId), 25);

      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(result.transactionId))).getSingle();
      expect(tx.direction, 'expense');
      expect(tx.amountCents, 8000);
      expect(tx.categoryId, costoVentasId);
      expect(tx.bankId, bankId);
      expect(tx.periodKey, isNull);
      expect(tx.isAntExpense, isFalse);
      expect(tx.deletedAt, isNull);

      final movement =
          await (db.select(db.inventoryMovements)..where(
                (m) =>
                    m.referenceType.equals('purchase') &
                    m.referenceId.equals(result.purchaseId),
              ))
              .getSingle();
      expect(movement.productId, productId);
      expect(movement.type, 'in');
      expect(movement.quantity, 20);
      expect(movement.unitCostCents, 400);
      expect(movement.deletedAt, isNull);

      final purchaseRow = await (db.select(
        db.purchases,
      )..where((p) => p.id.equals(result.purchaseId))).getSingle();
      expect(purchaseRow.transactionId, result.transactionId);
      expect(purchaseRow.subtotalCents, 8000);
      expect(purchaseRow.taxCents, 0);
      expect(purchaseRow.totalCents, 8000);
      expect(purchaseRow.isPaid, isTrue);
      expect(purchaseRow.paidDate, isNotNull);

      final purchase = await repo.getPurchase(result.purchaseId);
      expect(purchase, isNotNull);
      expect(purchase!.bankName, 'Efectivo');
      expect(purchase.bankCurrency, 'VES');
      expect(purchase.supplierName, isNull);
      expect(purchase.subtotalCents, 8000);
      expect(purchase.totalCents, 8000);
      expect(purchase.lines.length, 1);
      expect(purchase.lines.single.productId, productId);
      expect(purchase.lines.single.productName, 'A');
      expect(purchase.lines.single.quantity, 20);
      expect(purchase.lines.single.unitCostCents, 400);
      expect(purchase.lines.single.lineTotalCents, 8000);
      expect(purchase.itemCount, 20);

      final listed = (await repo.listPurchases()).items;
      expect(listed.length, 1);
      expect(listed.single.id, result.purchaseId);

      final transactions = await repo.listTransactions(limit: 100);
      expect(transactions.any((t) => t.id == result.transactionId), isTrue);
      expect(
        transactions
            .firstWhere((t) => t.id == result.transactionId)
            .description,
        startsWith('Compra #'),
      );
    },
  );

  test('createPurchase con taxCents > 0: total = subtotal + tax', () async {
    final productId = await createProductWithStock('A', 5);

    final result = await repo.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 6, 15),
      lines: [(productId: productId, quantity: 20, unitCostCents: 400)],
      taxCents: 1280,
    );

    final purchase = await repo.getPurchase(result.purchaseId);
    expect(purchase!.subtotalCents, 8000);
    expect(purchase.taxCents, 1280);
    expect(purchase.totalCents, 9280);
    final tx = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(result.transactionId))).getSingle();
    expect(tx.amountCents, 9280);
  });

  test(
    'createPurchase con producto inexistente o inactivo lanza ProfileException',
    () async {
      final productId = await createProductWithStock('A', 5);

      await expectLater(
        repo.createPurchase(
          bankId: bankId,
          date: DateTime(2026, 6, 15),
          lines: [(productId: 999999, quantity: 1, unitCostCents: 100)],
        ),
        throwsA(
          isA<ProfileException>().having(
            (e) => e.userMessage,
            'message',
            'Producto no encontrado: 999999',
          ),
        ),
      );

      await repo.setProductActive(productId, false);
      await expectLater(
        repo.createPurchase(
          bankId: bankId,
          date: DateTime(2026, 6, 15),
          lines: [(productId: productId, quantity: 1, unitCostCents: 100)],
        ),
        throwsA(
          isA<ProfileException>().having(
            (e) => e.userMessage,
            'message',
            'Producto no encontrado: $productId',
          ),
        ),
      );

      await expectLater(
        repo.createPurchase(
          bankId: bankId,
          date: DateTime(2026, 6, 15),
          lines: const [],
        ),
        throwsA(isA<ProfileException>()),
      );
      expect((await repo.listPurchases()).items, isEmpty);
      expect(await repo.stockForProduct(productId), 5);
      final expenseTx = await (db.select(
        db.transactions,
      )..where((t) => t.direction.equals('expense'))).get();
      expect(expenseTx, isEmpty);
    },
  );

  test('createPurchase con isPaid=false conserva la transacción', () async {
    final productId = await createProductWithStock('A', 5);
    final result = await repo.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 6, 15),
      lines: [(productId: productId, quantity: 2, unitCostCents: 500)],
      isPaid: false,
    );
    final purchase = await repo.getPurchase(result.purchaseId);
    expect(purchase!.isPaid, isFalse);
    expect(purchase.paidDate, isNull);
    final tx = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(result.transactionId))).getSingle();
    expect(tx.deletedAt, isNull);
    expect(await repo.stockForProduct(productId), 7);
  });

  test(
    'deletePurchase baja stock, borra líneas y soft-delete tx/compra',
    () async {
      final productId = await createProductWithStock('A', 5);
      final result = await repo.createPurchase(
        bankId: bankId,
        date: DateTime(2026, 6, 15),
        lines: [(productId: productId, quantity: 20, unitCostCents: 400)],
      );
      expect(await repo.stockForProduct(productId), 25);

      await repo.deletePurchase(result.purchaseId);

      expect(await repo.stockForProduct(productId), 5);
      expect((await repo.listPurchases()).items, isEmpty);
      expect(await repo.getPurchase(result.purchaseId), isNull);

      final purchaseRow = await (db.select(
        db.purchases,
      )..where((p) => p.id.equals(result.purchaseId))).getSingle();
      expect(purchaseRow.deletedAt, isNotNull);

      final lines = await (db.select(
        db.purchaseLines,
      )..where((l) => l.purchaseId.equals(result.purchaseId))).get();
      expect(lines, hasLength(1));
      expect(lines.single.deletedAt, isNotNull);

      final movement = await (db.select(
        db.inventoryMovements,
      )..where((m) => m.referenceId.equals(result.purchaseId))).getSingle();
      expect(movement.deletedAt, isNotNull);

      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(result.transactionId))).getSingle();
      expect(tx.deletedAt, isNotNull);
      final activeTx = await repo.listTransactions(limit: 100);
      expect(activeTx.any((t) => t.id == result.transactionId), isFalse);

      await expectLater(
        repo.deletePurchase(result.purchaseId),
        throwsA(isA<ProfileException>()),
      );
    },
  );

  test(
    'deletePurchase no valida stock y permite dejar stock negativo',
    () async {
      final productId = await createProductWithStock('A', 5);
      final purchase = await repo.createPurchase(
        bankId: bankId,
        date: DateTime(2026, 6, 15),
        lines: [(productId: productId, quantity: 20, unitCostCents: 400)],
      );
      // Vender todo el stock disponible antes de borrar la compra.
      await repo.createSale(
        bankId: bankId,
        date: DateTime(2026, 6, 16),
        lines: [(productId: productId, quantity: 25, unitPriceCents: 1000)],
      );
      expect(await repo.stockForProduct(productId), 0);

      // No debe lanzar: solo se soft-deletea el movimiento type='in'.
      await repo.deletePurchase(purchase.purchaseId);
      expect(await repo.stockForProduct(productId), -20);
    },
  );

  test('markPurchasePaid / markPurchaseUnpaid actualizan campos sin tocar la transacción', () async {
    final productId = await createProductWithStock('A', 5);
    final result = await repo.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 6, 15),
      lines: [(productId: productId, quantity: 1, unitCostCents: 1000)],
      isPaid: false,
    );
    expect((await repo.getPurchase(result.purchaseId))!.isPaid, isFalse);

    final paidDate = DateTime(2026, 6, 20, 12);
    await repo.markPurchasePaid(result.purchaseId, paidDate: paidDate);
    var purchase = await repo.getPurchase(result.purchaseId);
    expect(purchase!.isPaid, isTrue);
    expect(purchase.paidDate, paidDate);

    await repo.markPurchaseUnpaid(result.purchaseId);
    purchase = await repo.getPurchase(result.purchaseId);
    expect(purchase!.isPaid, isFalse);
    expect(purchase.paidDate, isNull);

    final tx = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(result.transactionId))).getSingle();
    expect(tx.deletedAt, isNull);
  });

  test('listPurchases filtra por rango de fechas, proveedor y onlyUnpaid con orden DESC', () async {
    final productId = await createProductWithStock('A', 5);
    final distX = await repo.createSupplier(name: 'Distribuidora X');
    final distY = await repo.createSupplier(name: 'Distribuidora Y');

    final p1 = await repo.createPurchase(
      bankId: bankId,
      supplierId: distX,
      date: DateTime(2026, 1, 10),
      lines: [(productId: productId, quantity: 1, unitCostCents: 1000)],
    );
    final p2 = await repo.createPurchase(
      bankId: bankId,
      supplierId: distY,
      date: DateTime(2026, 2, 10),
      lines: [(productId: productId, quantity: 2, unitCostCents: 1000)],
      isPaid: false,
    );
    final p3 = await repo.createPurchase(
      bankId: bankId,
      supplierId: distX,
      date: DateTime(2026, 2, 15),
      lines: [(productId: productId, quantity: 1, unitCostCents: 2000)],
    );

    final all = (await repo.listPurchases()).items;
    expect(all.map((p) => p.id).toList(), [
      p3.purchaseId,
      p2.purchaseId,
      p1.purchaseId,
    ]);

    final feb = (await repo.listPurchases(
      from: DateTime(2026, 2, 1),
      to: DateTime(2026, 3, 1),
    )).items;
    expect(feb.map((p) => p.id).toList(), [p3.purchaseId, p2.purchaseId]);

    final onlyX = (await repo.listPurchases(supplierId: distX)).items;
    expect(onlyX.map((p) => p.id).toList(), [p3.purchaseId, p1.purchaseId]);

    final unpaid = (await repo.listPurchases(onlyUnpaid: true)).items;
    expect(unpaid.map((p) => p.id).toList(), [p2.purchaseId]);

    final limited = (await repo.listPurchases(limit: 1, offset: 1)).items;
    expect(limited.map((p) => p.id).toList(), [p2.purchaseId]);

    final withSupplier = await repo.getPurchase(p3.purchaseId);
    expect(withSupplier!.supplierId, distX);
    expect(withSupplier.supplierName, 'Distribuidora X');
  });

  test('purchasesByMonth agrupa compras no eliminadas por mes', () async {
    final productId = await createProductWithStock('A', 5);
    await repo.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 4, 10),
      lines: [(productId: productId, quantity: 1, unitCostCents: 1000)],
    );
    await repo.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 5, 5),
      lines: [(productId: productId, quantity: 1, unitCostCents: 2000)],
    );
    final toDelete = await repo.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 5, 6),
      lines: [(productId: productId, quantity: 1, unitCostCents: 5000)],
    );
    await repo.deletePurchase(toDelete.purchaseId);

    final result = await repo.purchasesByMonth(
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

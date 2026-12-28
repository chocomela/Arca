import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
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

  Future<int> createProduct(
    String name, {
    int costCents = 400,
    int priceCents = 1000,
    int stock = 100,
  }) async {
    final id = await repo.createProduct(
      name: name,
      costCents: costCents,
      priceCents: priceCents,
    );
    if (stock > 0) {
      await repo.addMovement(productId: id, type: 'in', quantity: stock);
    }
    return id;
  }

  Future<({int saleId, int transactionId})> createSaleOn(
    DateTime date,
    List<({int productId, int quantity, int unitPriceCents})> lines, {
    int? customerId,
  }) {
    return repo.createSale(
      bankId: bankId,
      customerId: customerId,
      date: date,
      lines: lines,
    );
  }

  test(
    'topProductsByRevenue y topProductsByQuantity ordenan correctamente',
    () async {
      final a = await createProduct('A');
      final b = await createProduct('B');
      final c = await createProduct('C');
      final from = DateTime(2026, 1, 1);
      final to = DateTime(2026, 4, 1);

      await createSaleOn(DateTime(2026, 2, 10), [
        (productId: a, quantity: 2, unitPriceCents: 1000),
      ]); // A: 2 uds, 2000
      await createSaleOn(DateTime(2026, 2, 15), [
        (productId: b, quantity: 1, unitPriceCents: 3000),
      ]); // B: 1 ud, 3000
      await createSaleOn(DateTime(2026, 3, 1), [
        (productId: c, quantity: 4, unitPriceCents: 500),
      ]); // C: 4 uds, 2000

      // Venta fuera de rango: no debe contar.
      await createSaleOn(DateTime(2025, 12, 31), [
        (productId: b, quantity: 10, unitPriceCents: 9999),
      ]);

      // Venta eliminada: no debe contar.
      final deleted = await createSaleOn(DateTime(2026, 2, 20), [
        (productId: a, quantity: 50, unitPriceCents: 1000),
      ]);
      await repo.deleteSale(deleted.saleId);

      final byRevenue = await repo.topProductsByRevenue(from: from, to: to);
      expect(byRevenue.map((r) => r.productName).toList(), ['B', 'C', 'A']);
      expect(byRevenue[0].revenueCents, 3000);
      expect(byRevenue[0].quantitySold, 1);
      expect(byRevenue[1].revenueCents, 2000);
      expect(byRevenue[1].quantitySold, 4);
      expect(byRevenue[2].revenueCents, 2000);
      expect(byRevenue[2].quantitySold, 2);

      final byQuantity = await repo.topProductsByQuantity(from: from, to: to);
      expect(byQuantity.map((r) => r.productName).toList(), ['C', 'A', 'B']);
      expect(byQuantity[0].quantitySold, 4);
      expect(byQuantity[1].quantitySold, 2);
      expect(byQuantity[2].quantitySold, 1);

      final limited = await repo.topProductsByRevenue(
        from: from,
        to: to,
        limit: 1,
      );
      expect(limited.length, 1);
      expect(limited.single.productName, 'B');
    },
  );

  test(
    'productMargins calcula unitMarginPercent y estimatedMarginCents',
    () async {
      final p1 = await createProduct('P1', costCents: 600, priceCents: 1000);
      final p2 = await createProduct('P2', costCents: 100, priceCents: 1000);
      final p3 = await createProduct('P3', costCents: 900, priceCents: 1000);
      final p4 = await createProduct('P4', costCents: 100, priceCents: 0);
      final inactive = await createProduct(
        'Inactivo',
        costCents: 100,
        priceCents: 1000,
      );
      await repo.setProductActive(inactive, false);

      final from = DateTime(2026, 1, 1);
      final to = DateTime(2026, 4, 1);
      await createSaleOn(DateTime(2026, 2, 10), [
        (productId: p1, quantity: 2, unitPriceCents: 1000),
      ]);
      await createSaleOn(DateTime(2026, 2, 11), [
        (productId: p3, quantity: 3, unitPriceCents: 1000),
      ]);

      final margins = await repo.productMargins(from: from, to: to);
      expect(margins.map((m) => m.productId), [p2, p1, p3, p4]);

      final m2 = margins.firstWhere((m) => m.productId == p2);
      expect(m2.unitMarginPercent, closeTo(90.0, 0.0001));
      expect(m2.soldQuantity, 0);
      expect(m2.totalRevenueCents, 0);
      expect(m2.estimatedMarginCents, 0);

      final m1 = margins.firstWhere((m) => m.productId == p1);
      expect(m1.unitMarginPercent, closeTo(40.0, 0.0001));
      expect(m1.soldQuantity, 2);
      expect(m1.totalRevenueCents, 2000);
      expect(m1.estimatedMarginCents, 800);

      final m3 = margins.firstWhere((m) => m.productId == p3);
      expect(m3.unitMarginPercent, closeTo(10.0, 0.0001));
      expect(m3.soldQuantity, 3);
      expect(m3.totalRevenueCents, 3000);
      expect(m3.estimatedMarginCents, 300);

      final m4 = margins.firstWhere((m) => m.productId == p4);
      expect(m4.unitMarginPercent, 0.0);
    },
  );

  test('monthlyProfit con 6 meses devuelve ceros en meses sin datos y excluye soft-deleted', () async {
    final productId = await createProduct('A', costCents: 400);
    await createSaleOn(DateTime(2026, 4, 10), [
      (productId: productId, quantity: 3, unitPriceCents: 1000),
    ]); // abril ventas 3000
    await repo.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 5, 5),
      lines: [(productId: productId, quantity: 20, unitCostCents: 400)],
    ); // mayo compras 8000
    await createSaleOn(DateTime(2026, 6, 1), [
      (productId: productId, quantity: 1, unitPriceCents: 1000),
    ]); // junio ventas 1000

    final deletedSale = await createSaleOn(DateTime(2026, 6, 2), [
      (productId: productId, quantity: 5, unitPriceCents: 1000),
    ]);
    await repo.deleteSale(deletedSale.saleId);

    final deletedPurchase = await repo.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 6, 3),
      lines: [(productId: productId, quantity: 5, unitCostCents: 1000)],
    );
    await repo.deletePurchase(deletedPurchase.purchaseId);

    final result = await repo.monthlyProfit(
      months: 6,
      now: DateTime(2026, 6, 15),
    );
    expect(result.map((r) => r.monthKey).toList(), [
      '2026-01',
      '2026-02',
      '2026-03',
      '2026-04',
      '2026-05',
      '2026-06',
    ]);
    // Enero-Marzo sin datos.
    for (var i = 0; i < 3; i++) {
      expect(result[i].salesCents, 0);
      expect(result[i].purchasesCents, 0);
      expect(result[i].profitCents, 0);
    }
    expect(result[3].salesCents, 3000);
    expect(result[3].purchasesCents, 0);
    expect(result[3].profitCents, 3000);
    expect(result[4].salesCents, 0);
    expect(result[4].purchasesCents, 8000);
    expect(result[4].profitCents, -8000);
    expect(result[5].salesCents, 1000);
    expect(result[5].purchasesCents, 0);
    expect(result[5].profitCents, 1000);
  });

  test(
    'topCustomersByRevenue agrupa correctamente y excluye ventas eliminadas',
    () async {
      final productId = await createProduct('A');
      final juan = await repo.createCustomer(name: 'Juan');
      final ana = await repo.createCustomer(name: 'Ana');
      final pedro = await repo.createCustomer(name: 'Pedro');

      final from = DateTime(2026, 1, 1);
      final to = DateTime(2026, 4, 1);

      await createSaleOn(DateTime(2026, 2, 1), [
        (productId: productId, quantity: 2, unitPriceCents: 2000),
      ], customerId: juan); // Juan 4000
      await createSaleOn(DateTime(2026, 2, 2), [
        (productId: productId, quantity: 1, unitPriceCents: 1000),
      ], customerId: juan); // Juan +1000 = 5000, 2 órdenes
      await createSaleOn(DateTime(2026, 2, 3), [
        (productId: productId, quantity: 1, unitPriceCents: 7000),
      ], customerId: ana); // Ana 7000, 1 orden
      await createSaleOn(DateTime(2026, 2, 4), [
        (productId: productId, quantity: 1, unitPriceCents: 1000),
      ], customerId: pedro); // Pedro 1000
      final deleted = await createSaleOn(DateTime(2026, 2, 5), [
        (productId: productId, quantity: 1, unitPriceCents: 9000),
      ], customerId: pedro);
      await repo.deleteSale(deleted.saleId);
      // Venta sin cliente y venta fuera de rango.
      await createSaleOn(DateTime(2026, 2, 6), [
        (productId: productId, quantity: 1, unitPriceCents: 5000),
      ]);
      await createSaleOn(DateTime(2025, 12, 1), [
        (productId: productId, quantity: 1, unitPriceCents: 9000),
      ], customerId: ana);

      final result = await repo.topCustomersByRevenue(from: from, to: to);
      expect(result.map((r) => r.customerName).toList(), [
        'Ana',
        'Juan',
        'Pedro',
      ]);
      expect(result[0].customerId, ana);
      expect(result[0].orderCount, 1);
      expect(result[0].revenueCents, 7000);
      expect(result[1].customerId, juan);
      expect(result[1].orderCount, 2);
      expect(result[1].revenueCents, 5000);
      expect(result[2].customerId, pedro);
      expect(result[2].orderCount, 1);
      expect(result[2].revenueCents, 1000);
    },
  );

  test('slowMovingProducts excluye productos con ventas recientes y ordena por stock DESC', () async {
    final slow = await createProduct('Lento', stock: 8);
    final slowBig = await createProduct('Muy lento', stock: 15);
    final recent = await createProduct('Reciente', stock: 10);
    await createProduct('Sin stock', stock: 0);
    final inactive = await createProduct('Inactivo', stock: 10);
    await repo.setProductActive(inactive, false);

    // Reciente: venta dentro de los últimos 30 días.
    await createSaleOn(DateTime.now().subtract(const Duration(days: 2)), [
      (productId: recent, quantity: 1, unitPriceCents: 1000),
    ]);

    // Producto con venta hace 40 días: no tiene ventas recientes.
    final old = await createProduct('Viejo', stock: 5);
    await createSaleOn(DateTime.now().subtract(const Duration(days: 40)), [
      (productId: old, quantity: 1, unitPriceCents: 1000),
    ]);

    // Producto con venta reciente eliminada: vuelve a ser lento.
    final deletedSaleProduct = await createProduct('Venta borrada', stock: 6);
    final deleted = await createSaleOn(
      DateTime.now().subtract(const Duration(days: 1)),
      [(productId: deletedSaleProduct, quantity: 1, unitPriceCents: 1000)],
    );
    await repo.deleteSale(deleted.saleId);

    final slowMovers = await repo.slowMovingProducts(days: 30, limit: 20);
    final ids = slowMovers.map((p) => p.id).toList();
    expect(ids, [slowBig, slow, deletedSaleProduct, old]);
    expect(ids, isNot(contains(recent)));
    expect(ids, isNot(contains(inactive)));

    final limited = await repo.slowMovingProducts(days: 30, limit: 2);
    expect(limited.map((p) => p.id).toList(), [slowBig, slow]);
  });
}

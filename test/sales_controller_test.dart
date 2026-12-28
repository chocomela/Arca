import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/inventory_controller.dart';
import 'package:arca/features/finances/state/products_controller.dart';
import 'package:arca/features/finances/state/sales_controller.dart';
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

  Future<SalesState> waitSales() async {
    for (var i = 0; i < 100; i++) {
      final state = container.read(salesControllerProvider);
      if (!state.loading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return container.read(salesControllerProvider);
  }

  Future<ProductsState> waitProducts() async {
    for (var i = 0; i < 100; i++) {
      final state = container.read(productsControllerProvider);
      if (!state.loading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return container.read(productsControllerProvider);
  }

  Future<InventoryState> waitInventory() async {
    for (var i = 0; i < 100; i++) {
      final state = container.read(inventoryControllerProvider);
      if (!state.loading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return container.read(inventoryControllerProvider);
  }

  test('loadAll carga lista y setFilters aplica filtros', () async {
    final productId = await repo.createProduct(name: 'A', priceCents: 1000);
    await repo.addMovement(productId: productId, type: 'in', quantity: 10);
    final juan = await repo.createCustomer(name: 'Juan');
    await repo.createSale(
      bankId: bankId,
      date: DateTime(2026, 6, 1),
      lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
    );
    await repo.createSale(
      bankId: bankId,
      customerId: juan,
      date: DateTime(2026, 6, 2),
      lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
      isPaid: false,
    );

    var state = await waitSales();
    expect(state.error, isNull);
    expect(state.sales.length, 2);
    expect(state.sales.first.date, DateTime(2026, 6, 2));

    final ctrl = container.read(salesControllerProvider.notifier);
    await ctrl.setFilters(onlyUnpaid: true);
    state = container.read(salesControllerProvider);
    expect(state.filters.onlyUnpaid, isTrue);
    expect(state.sales.length, 1);
    expect(state.sales.single.isPaid, isFalse);

    await ctrl.setFilters(customerId: juan, onlyUnpaid: false);
    state = container.read(salesControllerProvider);
    expect(state.sales.every((s) => s.customerId == juan), isTrue);

    await ctrl.loadAll(filters: const SalesFilters());
    state = container.read(salesControllerProvider);
    expect(state.sales.length, 2);
  });

  test('createSale refresca sales + products + inventory y deleteSale revierte stock', () async {
    final productId = await repo.createProduct(name: 'A', priceCents: 1000);
    await repo.addMovement(productId: productId, type: 'in', quantity: 10);
    await waitProducts();
    await waitInventory();
    final initialSales = await waitSales();
    expect(initialSales.sales, isEmpty);

    final ctrl = container.read(salesControllerProvider.notifier);
    final result = await ctrl.createSale(
      bankId: bankId,
      date: DateTime(2026, 6, 15),
      lines: [(productId: productId, quantity: 3, unitPriceCents: 1000)],
    );
    expect(result.saleId, greaterThan(0));
    expect(result.transactionId, greaterThan(0));

    var salesState = container.read(salesControllerProvider);
    expect(salesState.loading, isFalse);
    expect(salesState.sales.length, 1);
    expect(salesState.sales.single.id, result.saleId);
    expect(salesState.sales.single.totalCents, 3000);

    final productsState = await waitProducts();
    expect(productsState.byId(productId)!.currentStock, 7);
    final inventoryState = await waitInventory();
    expect(inventoryState.stocks[productId], 7);
    expect(
      inventoryState.movements.any((m) => m.referenceType == 'sale'),
      isTrue,
    );

    await ctrl.deleteSale(result.saleId);
    salesState = container.read(salesControllerProvider);
    expect(salesState.sales, isEmpty);
    final productsAfter = await waitProducts();
    expect(productsAfter.byId(productId)!.currentStock, 10);
    final inventoryAfter = await waitInventory();
    expect(inventoryAfter.stocks[productId], 10);
  });
}

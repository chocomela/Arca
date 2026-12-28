import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/inventory_controller.dart';
import 'package:arca/features/finances/state/products_controller.dart';
import 'package:arca/features/finances/state/purchases_controller.dart';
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

  Future<PurchasesState> waitPurchases() async {
    for (var i = 0; i < 100; i++) {
      final state = container.read(purchasesControllerProvider);
      if (!state.loading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return container.read(purchasesControllerProvider);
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
    final productId = await repo.createProduct(name: 'A', costCents: 400);
    await repo.addMovement(productId: productId, type: 'in', quantity: 5);
    final proveedor = await repo.createSupplier(name: 'Distribuidora X');
    await repo.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 6, 1),
      lines: [(productId: productId, quantity: 1, unitCostCents: 400)],
    );
    await repo.createPurchase(
      bankId: bankId,
      supplierId: proveedor,
      date: DateTime(2026, 6, 2),
      lines: [(productId: productId, quantity: 1, unitCostCents: 400)],
      isPaid: false,
    );

    var state = await waitPurchases();
    expect(state.error, isNull);
    expect(state.purchases.length, 2);
    expect(state.purchases.first.date, DateTime(2026, 6, 2));

    final ctrl = container.read(purchasesControllerProvider.notifier);
    await ctrl.setFilters(onlyUnpaid: true);
    state = container.read(purchasesControllerProvider);
    expect(state.filters.onlyUnpaid, isTrue);
    expect(state.purchases.length, 1);
    expect(state.purchases.single.isPaid, isFalse);

    await ctrl.setFilters(supplierId: proveedor, onlyUnpaid: false);
    state = container.read(purchasesControllerProvider);
    expect(state.purchases.every((p) => p.supplierId == proveedor), isTrue);

    await ctrl.loadAll(filters: const PurchasesFilters());
    state = container.read(purchasesControllerProvider);
    expect(state.purchases.length, 2);
  });

  test('createPurchase refresca purchases + products + inventory y deletePurchase revierte stock', () async {
    final productId = await repo.createProduct(name: 'A', costCents: 400);
    await repo.addMovement(productId: productId, type: 'in', quantity: 5);
    await waitProducts();
    await waitInventory();
    final initialPurchases = await waitPurchases();
    expect(initialPurchases.purchases, isEmpty);

    final ctrl = container.read(purchasesControllerProvider.notifier);
    final result = await ctrl.createPurchase(
      bankId: bankId,
      date: DateTime(2026, 6, 15),
      lines: [(productId: productId, quantity: 20, unitCostCents: 400)],
    );
    expect(result.purchaseId, greaterThan(0));
    expect(result.transactionId, greaterThan(0));

    var purchasesState = container.read(purchasesControllerProvider);
    expect(purchasesState.loading, isFalse);
    expect(purchasesState.purchases.length, 1);
    expect(purchasesState.purchases.single.id, result.purchaseId);
    expect(purchasesState.purchases.single.totalCents, 8000);

    final productsState = await waitProducts();
    expect(productsState.byId(productId)!.currentStock, 25);
    final inventoryState = await waitInventory();
    expect(inventoryState.stocks[productId], 25);
    expect(
      inventoryState.movements.any((m) => m.referenceType == 'purchase'),
      isTrue,
    );

    await ctrl.deletePurchase(result.purchaseId);
    purchasesState = container.read(purchasesControllerProvider);
    expect(purchasesState.purchases, isEmpty);
    final productsAfter = await waitProducts();
    expect(productsAfter.byId(productId)!.currentStock, 5);
    final inventoryAfter = await waitInventory();
    expect(inventoryAfter.stocks[productId], 5);
  });
}

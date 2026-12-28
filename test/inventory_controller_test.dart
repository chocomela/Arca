import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/inventory_controller.dart';
import 'package:arca/features/finances/state/products_controller.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FinancesRepository repo;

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
      name: 'Tienda',
      pin: '123456',
      profileType: 'business',
    );
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<InventoryState> waitLoaded() async {
    for (var i = 0; i < 100; i++) {
      final state = container.read(inventoryControllerProvider);
      if (!state.loading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return container.read(inventoryControllerProvider);
  }

  test('addMovement refresca movimientos y stocks', () async {
    final p1 = await repo.createProduct(name: 'Arroz');
    final initial = await waitLoaded();
    expect(initial.movements, isEmpty);
    expect(initial.stocks, {p1: 0});

    final ctrl = container.read(inventoryControllerProvider.notifier);
    final inId = await ctrl.addMovement(
      productId: p1,
      type: 'in',
      quantity: 10,
      unitCostCents: 100,
      note: 'Compra',
    );
    var state = container.read(inventoryControllerProvider);
    expect(state.loading, isFalse);
    expect(state.stocks[p1], 10);
    expect(state.stockOf(p1), 10);
    expect(state.movements.length, 1);
    expect(state.movements.single.id, inId);
    expect(state.movements.single.type, 'in');
    expect(state.movements.single.quantity, 10);

    await ctrl.addMovement(productId: p1, type: 'out', quantity: 3);
    state = container.read(inventoryControllerProvider);
    expect(state.stocks[p1], 7);
    expect(state.movements.length, 2);

    // El stock también se refleja en el controlador de productos.
    final productsState = container.read(productsControllerProvider);
    expect(productsState.byId(p1)!.currentStock, 7);
  });

  test('loadAll filtra por producto y fechas', () async {
    final p1 = await repo.createProduct(name: 'Producto 1');
    final p2 = await repo.createProduct(name: 'Producto 2');
    await waitLoaded();

    final ctrl = container.read(inventoryControllerProvider.notifier);
    await ctrl.addMovement(
      productId: p1,
      type: 'in',
      quantity: 4,
      date: DateTime(2026, 1, 10),
    );
    await ctrl.addMovement(
      productId: p2,
      type: 'in',
      quantity: 6,
      date: DateTime(2026, 2, 10),
    );

    var state = container.read(inventoryControllerProvider);
    expect(state.movements.length, 2);
    expect(state.stocks, {p1: 4, p2: 6});

    await ctrl.loadAll(productId: p2);
    state = container.read(inventoryControllerProvider);
    expect(state.loading, isFalse);
    expect(state.movements.length, 1);
    expect(state.movements.single.productId, p2);
    expect(state.movements.single.productName, 'Producto 2');
    expect(state.stocks, {p1: 4, p2: 6});

    await ctrl.loadAll(from: DateTime(2026, 1, 1), to: DateTime(2026, 2, 1));
    state = container.read(inventoryControllerProvider);
    expect(state.movements.map((m) => m.productId), [p1]);

    await ctrl.loadAll(productId: p1, from: DateTime(2026, 2, 1));
    state = container.read(inventoryControllerProvider);
    expect(state.movements, isEmpty);

    await ctrl.loadAll();
    state = container.read(inventoryControllerProvider);
    expect(state.movements.length, 2);

    // Un error de stock deja el estado sin cambios y no refresca datos falsos.
    await expectLater(
      ctrl.addMovement(productId: p1, type: 'out', quantity: 99),
      throwsA(isA<ProfileException>()),
    );
    state = container.read(inventoryControllerProvider);
    expect(state.stocks[p1], 4);
    expect(state.busy, isFalse);
  });
}

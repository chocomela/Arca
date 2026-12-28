import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/state/products_controller.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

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
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<ProductsState> waitLoaded() async {
    for (var i = 0; i < 100; i++) {
      final state = container.read(productsControllerProvider);
      if (!state.loading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return container.read(productsControllerProvider);
  }

  test('loadAll carga productos y create/delete refrescan el estado', () async {
    final initial = await waitLoaded();
    expect(initial.products, isEmpty);
    expect(initial.error, isNull);

    final ctrl = container.read(productsControllerProvider.notifier);
    final id = await ctrl.create(
      name: 'Café molido',
      description: 'Paquete 500g',
      sku: 'CAF-500',
      costCents: 400,
      priceCents: 650,
      minStock: 2,
      unit: 'unit',
    );
    expect(id, greaterThan(0));

    var state = container.read(productsControllerProvider);
    expect(state.loading, isFalse);
    expect(state.products.length, 1);
    expect(state.products.single.id, id);
    expect(state.products.single.name, 'Café molido');
    expect(state.products.single.currentStock, 0);

    final secondId = await ctrl.create(name: 'Azúcar', priceCents: 120);
    state = container.read(productsControllerProvider);
    expect(state.products.length, 2);

    await ctrl.update(id, name: 'Café molido premium', priceCents: 700);
    state = container.read(productsControllerProvider);
    expect(state.byId(id)!.name, 'Café molido premium');
    expect(state.byId(id)!.priceCents, 700);

    await ctrl.setActive(secondId, false);
    state = container.read(productsControllerProvider);
    expect(state.byId(secondId)!.isActive, isFalse);
    expect(state.activeProducts.map((p) => p.id), [id]);

    await ctrl.delete(id);
    state = container.read(productsControllerProvider);
    expect(state.byId(id), isNull);
    expect(state.products.map((p) => p.id), [secondId]);

    // loadAll con includeInactive=false excluye los inactivos.
    await ctrl.loadAll(includeInactive: false);
    state = container.read(productsControllerProvider);
    expect(state.products, isEmpty);

    await ctrl.refresh();
    state = container.read(productsControllerProvider);
    expect(state.products, isEmpty);

    // refresh posterior a loadAll(false) manual con includeInactive true.
    await ctrl.loadAll();
    state = container.read(productsControllerProvider);
    expect(state.products.map((p) => p.id), [secondId]);
  });

  test('recarga al cambiar de perfil', () async {
    final first = await waitLoaded();
    expect(first.products, isEmpty);
    final ctrl = container.read(productsControllerProvider.notifier);
    await ctrl.create(name: 'Producto del primer perfil');

    final profileCtrl = container.read(profileControllerProvider.notifier);
    final firstProfileId = container
        .read(profileControllerProvider)
        .unlockedProfileId!;
    final second = await profileCtrl.createProfile(
      name: 'Segundo perfil',
      pin: '123456',
      profileType: 'business',
    );
    await profileCtrl.unlockWithPin(profileId: second.profileId, pin: '123456');
    final secondState = await waitLoaded();
    expect(secondState.products, isEmpty);

    await profileCtrl.unlockWithPin(profileId: firstProfileId, pin: '123456');
    final backState = await waitLoaded();
    expect(backState.products.length, 1);
    expect(backState.products.single.name, 'Producto del primer perfil');
  });
}

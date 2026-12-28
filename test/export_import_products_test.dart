import 'dart:convert';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Device {
  final AppDatabase db;
  final ProviderContainer container;
  final int profileId;

  _Device({required this.db, required this.container, required this.profileId});

  FinancesRepository get repo => container.read(financesRepositoryProvider)!;

  Future<void> dispose() async {
    container.dispose();
    await db.close();
  }
}

void main() {
  final devices = <_Device>[];

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  tearDown(() async {
    for (final device in devices) {
      await device.dispose();
    }
    devices.clear();
  });

  Future<_Device> createDevice({String name = 'Tienda'}) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(
      name: name,
      pin: '123456',
      profileType: 'business',
    );
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    final device = _Device(
      db: db,
      container: container,
      profileId: created.profileId,
    );
    devices.add(device);
    return device;
  }

  Future<void> linkProfile(_Device source, _Device target) async {
    final row = await (source.db.select(
      source.db.profiles,
    )..where((p) => p.id.equals(source.profileId))).getSingle();
    await (target.db.update(
      target.db.profiles,
    )..where((p) => p.id.equals(target.profileId))).write(
      ProfilesCompanion(
        uuid: Value(row.uuid),
        encryptedRecoveryCode: Value(row.encryptedRecoveryCode),
        salt: Value(row.salt),
        pinHash: Value(row.pinHash),
        encryptedMasterKeyWithPin: Value(row.encryptedMasterKeyWithPin),
        recoverySalt: Value(row.recoverySalt),
        recoveryCodeHash: Value(row.recoveryCodeHash),
        encryptedMasterKeyWithRecovery: Value(
          row.encryptedMasterKeyWithRecovery,
        ),
      ),
    );
    final ctrl = target.container.read(profileControllerProvider.notifier);
    ctrl.lock();
    await ctrl.unlockWithPin(profileId: target.profileId, pin: '123456');
  }

  Future<void> clearSeededData(_Device device) async {
    await device.db.delete(device.db.inventoryMovements).go();
    await device.db.delete(device.db.products).go();
    await device.db.delete(device.db.transactions).go();
    await device.db.delete(device.db.templates).go();
    await device.db.delete(device.db.scheduledItems).go();
    await device.db.delete(device.db.categories).go();
    await device.db.delete(device.db.banks).go();
  }

  int totalRows(Map<String, dynamic> payload) {
    return [
      'banks',
      'categories',
      'scheduledItems',
      'templates',
      'transactions',
      'products',
      'inventoryMovements',
    ].fold<int>(0, (sum, key) => sum + ((payload[key] as List?)?.length ?? 0));
  }

  test('exportAll incluye products e inventoryMovements y el merge inserta/LWW actualiza', () async {
    final a = await createDevice(name: 'Dispositivo A');
    final b = await createDevice(name: 'Dispositivo B');

    final categories = await a.repo.listCategories(direction: 'expense');
    final comida = categories.firstWhere((c) => c.name == 'Costo de ventas');
    final productId = await a.repo.createProduct(
      name: 'Café molido',
      description: 'Paquete de 500 g',
      sku: 'CAF-500',
      barcode: '7590001112223',
      categoryId: comida.id,
      costCents: 400,
      priceCents: 650,
      minStock: 3,
      unit: 'kg',
    );
    await a.repo.addMovement(
      productId: productId,
      type: 'in',
      quantity: 10,
      unitCostCents: 350,
      date: DateTime(2026, 5, 1, 9),
      referenceType: 'purchase',
      referenceId: 987,
      note: 'Compra al proveedor',
    );
    await a.repo.addMovement(
      productId: productId,
      type: 'out',
      quantity: 3,
      date: DateTime(2026, 5, 2, 9),
      referenceType: 'sale',
      referenceId: 654,
    );

    final exportA = await a.repo.exportAll();
    final payloadA = jsonDecode(exportA) as Map<String, dynamic>;
    final productsJson = payloadA['products'] as List;
    final movementsJson = payloadA['inventoryMovements'] as List;
    expect(productsJson.length, 1);
    expect(movementsJson.length, 2);

    final productJson = productsJson.single as Map<String, dynamic>;
    expect(productJson['uuid'], isA<String>());
    expect(productJson['encryptedName'], isA<String>());
    expect(productJson['encryptedDescription'], isA<String>());
    expect(productJson['sku'], 'CAF-500');
    expect(productJson['barcode'], '7590001112223');
    expect(productJson['categoryUuid'], isNotNull);
    expect(productJson['costCents'], 400);
    expect(productJson['priceCents'], 650);
    expect(productJson['minStock'], 3);
    expect(productJson['unit'], 'kg');
    expect(productJson['isActive'], isTrue);
    expect(productJson.containsKey('id'), isFalse);
    expect(productJson.containsKey('profileId'), isFalse);
    expect(productJson.containsKey('categoryId'), isFalse);

    for (final raw in movementsJson) {
      final movement = raw as Map<String, dynamic>;
      expect(movement['uuid'], isA<String>());
      expect(movement['productUuid'], productJson['uuid']);
      expect(movement.containsKey('productId'), isFalse);
      expect(movement.containsKey('referenceId'), isFalse);
      expect(movement['referenceType'], isNotNull);
      expect(movement['updatedAt'], isA<String>());
    }
    final inJson = movementsJson.firstWhere(
      (m) => (m as Map<String, dynamic>)['type'] == 'in',
    ) as Map<String, dynamic>;
    // El referenceId local no debe viajar en el archivo.
    expect(inJson.containsKey('referenceId'), isFalse);
    expect(inJson['unitCostCents'], 350);
    expect(inJson['encryptedNote'], isNotNull);
    expect(inJson['date'], isA<String>());

    // Importación en B (perfil vinculado con la misma master key).
    await linkProfile(a, b);
    await clearSeededData(b);
    final report = await b.repo.importMerge(exportA);
    expect(report.errors, isEmpty);
    expect(report.inserted, totalRows(payloadA));
    expect(report.updated, 0);
    expect(report.skipped, 0);

    final bProducts = (await b.repo.listProducts()).items;
    expect(bProducts.length, 1);
    expect(bProducts.single.name, 'Café molido');
    expect(bProducts.single.description, 'Paquete de 500 g');
    expect(bProducts.single.categoryName, 'Costo de ventas');
    expect(bProducts.single.currentStock, 7);
    expect(bProducts.single.unit, 'kg');

    final bMovements = await b.repo.listMovements();
    expect(bMovements.length, 2);
    expect(bMovements.first.productName, 'Café molido');
    expect(bMovements.map((m) => m.quantity).toSet(), {10, 3});
    expect(bMovements.firstWhere((m) => m.isIn).unitCostCents, 350);
    expect(bMovements.firstWhere((m) => m.isIn).note, 'Compra al proveedor');
    expect(bMovements.any((m) => m.referenceId != null), isFalse);

    // Reimportar el mismo archivo no inserta ni actualiza.
    final second = await b.repo.importMerge(exportA);
    expect(second.errors, isEmpty);
    expect(second.inserted, 0);
    expect(second.updated, 0);
    expect(second.skipped, totalRows(payloadA));

    // Merge LWW: versión más reciente del producto y de un movimiento.
    final future = DateTime.now()
        .toUtc()
        .add(const Duration(days: 1))
        .toIso8601String();
    final payloadUpdate = jsonDecode(exportA) as Map<String, dynamic>;
    final productUpdate =
        (payloadUpdate['products'] as List).single as Map<String, dynamic>;
    productUpdate['priceCents'] = 250;
    productUpdate['updatedAt'] = future;
    final movementUpdate = (payloadUpdate['inventoryMovements'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((m) => m['type'] == 'in');
    movementUpdate['quantity'] = 12;
    movementUpdate['updatedAt'] = future;

    final updateReport = await b.repo.importMerge(jsonEncode(payloadUpdate));
    expect(updateReport.errors, isEmpty);
    expect(updateReport.inserted, 0);
    expect(updateReport.updated, 2);

    final updatedProducts = (await b.repo.listProducts()).items;
    expect(updatedProducts.single.priceCents, 250);
    expect(updatedProducts.single.currentStock, 9);
    final updatedMovements = await b.repo.listMovements();
    expect(updatedMovements.firstWhere((m) => m.isIn).quantity, 12);
  });

  test(
    'compatibilidad: archivo sin products/inventoryMovements se importa vacío',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      await a.repo.addMovement(
        productId: await a.repo.createProduct(name: 'Producto A'),
        type: 'in',
        quantity: 5,
      );
      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      payload.remove('products');
      payload.remove('inventoryMovements');

      final b = await createDevice(name: 'Dispositivo B');
      await linkProfile(a, b);
      await clearSeededData(b);
      final report = await b.repo.importMerge(jsonEncode(payload));
      expect(report.errors, isEmpty);
      expect(report.inserted, totalRows(payload));
      expect((await b.repo.listProducts(includeInactive: true)).items, isEmpty);
      expect(await b.repo.listMovements(), isEmpty);
    },
  );
}

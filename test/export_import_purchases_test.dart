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

  Future<_Device> createDevice({String name = 'Mi Bodega'}) async {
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
    await device.db.delete(device.db.purchaseLines).go();
    await device.db.delete(device.db.purchases).go();
    await device.db.delete(device.db.suppliers).go();
    await device.db.delete(device.db.saleLines).go();
    await device.db.delete(device.db.sales).go();
    await device.db.delete(device.db.customers).go();
    await device.db.delete(device.db.inventoryMovements).go();
    await device.db.delete(device.db.products).go();
    await device.db.delete(device.db.transactions).go();
    await device.db.delete(device.db.templates).go();
    await device.db.delete(device.db.scheduledItems).go();
    await device.db.delete(device.db.categories).go();
    await device.db.delete(device.db.banks).go();
  }

  test(
    'exportAll incluye suppliers/purchases/purchaseLines con referencias UUID',
    () async {
      final a = await createDevice();
      final bank = (await a.repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final supplierId = await a.repo.createSupplier(
        name: 'Distribuidora X',
        phone: '0212-5555555',
        email: 'ventas@dix.com',
      );
      final productId = await a.repo.createProduct(
        name: 'A',
        costCents: 400,
        priceCents: 1000,
      );
      await a.repo.addMovement(productId: productId, type: 'in', quantity: 5);
      await a.repo.createPurchase(
        bankId: bank.id,
        supplierId: supplierId,
        date: DateTime(2026, 6, 15, 10),
        lines: [(productId: productId, quantity: 20, unitCostCents: 400)],
        taxCents: 800,
        notes: 'Compra de prueba',
      );

      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      expect(payload['suppliers'], isA<List>());
      expect(payload['purchases'], isA<List>());
      expect(payload['purchaseLines'], isA<List>());

      final supplierJson =
          (payload['suppliers'] as List).single as Map<String, dynamic>;
      expect(supplierJson['uuid'], isA<String>());
      expect(supplierJson['encryptedName'], isA<String>());
      expect(supplierJson.containsKey('phone'), isFalse);
      expect(supplierJson.containsKey('id'), isFalse);

      final purchaseJson =
          (payload['purchases'] as List).single as Map<String, dynamic>;
      expect(purchaseJson['uuid'], isA<String>());
      expect(purchaseJson['supplierUuid'], supplierJson['uuid']);
      expect(purchaseJson['bankUuid'], isNotNull);
      expect(purchaseJson['subtotalCents'], 8000);
      expect(purchaseJson['taxCents'], 800);
      expect(purchaseJson['totalCents'], 8800);
      expect(purchaseJson['isPaid'], isTrue);
      expect(purchaseJson.containsKey('transactionId'), isFalse);
      expect(purchaseJson.containsKey('supplierId'), isFalse);
      expect(purchaseJson.containsKey('bankId'), isFalse);

      final productRow = await (a.db.select(
        a.db.products,
      )..where((p) => p.id.equals(productId))).getSingle();
      final lineJson =
          (payload['purchaseLines'] as List).single as Map<String, dynamic>;
      expect(lineJson['purchaseUuid'], purchaseJson['uuid']);
      expect(lineJson['productUuid'], productRow.uuid);
      expect(lineJson['quantity'], 20);
      expect(lineJson['unitCostCents'], 400);
      expect(lineJson['lineTotalCents'], 8000);
    },
  );

  test(
    'importMerge inserta purchases y actualiza por LWW reemplazando líneas',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      final b = await createDevice(name: 'Dispositivo B');
      final bank = (await a.repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final supplierId = await a.repo.createSupplier(
        name: 'Distribuidora X',
        phone: '0212-5555555',
      );
      final productId = await a.repo.createProduct(
        name: 'A',
        costCents: 400,
        priceCents: 1000,
      );
      await a.repo.addMovement(productId: productId, type: 'in', quantity: 5);
      final purchaseResult = await a.repo.createPurchase(
        bankId: bank.id,
        supplierId: supplierId,
        date: DateTime(2026, 6, 15, 10),
        lines: [(productId: productId, quantity: 20, unitCostCents: 400)],
        taxCents: 800,
        notes: 'Compra de prueba',
      );

      final exportA = await a.repo.exportAll();
      final payloadA = jsonDecode(exportA) as Map<String, dynamic>;

      await linkProfile(a, b);
      await clearSeededData(b);

      final report = await b.repo.importMerge(exportA);
      expect(report.errors, isEmpty);
      expect(report.inserted, greaterThan(0));

      final bSuppliers = (await b.repo.listSuppliers(includeInactive: true))
          .items;
      expect(bSuppliers.length, 1);
      expect(bSuppliers.single.name, 'Distribuidora X');
      expect(bSuppliers.single.phone, '0212-5555555');

      final bPurchases = (await b.repo.listPurchases()).items;
      expect(bPurchases.length, 1);
      final imported = bPurchases.single;
      expect(imported.supplierName, 'Distribuidora X');
      expect(imported.bankName, 'Efectivo');
      expect(imported.subtotalCents, 8000);
      expect(imported.taxCents, 800);
      expect(imported.totalCents, 8800);
      expect(imported.notes, 'Compra de prueba');
      expect(imported.lines.length, 1);
      expect(imported.lines.single.productName, 'A');
      expect(imported.lines.single.quantity, 20);
      expect(imported.lines.single.unitCostCents, 400);

      // transactionId no viaja: al importar queda null.
      final rawPurchase = await (b.db.select(
        b.db.purchases,
      )..where((p) => p.id.equals(imported.id))).getSingle();
      expect(rawPurchase.transactionId, isNull);
      expect(imported.transactionId, isNull);

      // El stock se reconstruye desde los inventoryMovements importados (5+20).
      final bProduct = ((await b.repo.listProducts()).items).single;
      expect(bProduct.currentStock, 25);

      // Reimportar no duplica.
      final second = await b.repo.importMerge(exportA);
      expect(second.errors, isEmpty);
      expect(second.inserted, 0);
      expect(second.updated, 0);
      expect(((await b.repo.listPurchases()).items).length, 1);

      // LWW: versión más reciente de la compra con líneas distintas.
      final future = DateTime.now()
          .toUtc()
          .add(const Duration(days: 1))
          .toIso8601String();
      final payloadUpdate = Map<String, dynamic>.from(payloadA);
      payloadUpdate['purchases'] = [
        {
          ...(payloadA['purchases'] as List).single as Map<String, dynamic>,
          'subtotalCents': 10000,
          'taxCents': 0,
          'totalCents': 10000,
          'updatedAt': future,
        },
      ];
      payloadUpdate['purchaseLines'] = [
        {
          ...(payloadA['purchaseLines'] as List).single as Map<String, dynamic>,
          'quantity': 25,
          'unitCostCents': 400,
          'lineTotalCents': 10000,
          'updatedAt': future,
        },
      ];

      final updateReport = await b.repo.importMerge(jsonEncode(payloadUpdate));
      expect(updateReport.errors, isEmpty);
      expect(updateReport.inserted, 0);
      expect(updateReport.updated, 2); // 1 purchase + 1 purchaseLine

      final updatedPurchases = (await b.repo.listPurchases()).items;
      expect(updatedPurchases.length, 1);
      expect(updatedPurchases.single.id, imported.id);
      expect(updatedPurchases.single.subtotalCents, 10000);
      expect(updatedPurchases.single.totalCents, 10000);
      expect(updatedPurchases.single.lines.length, 1);
      expect(updatedPurchases.single.lines.single.quantity, 25);
      expect(updatedPurchases.single.lines.single.lineTotalCents, 10000);

      final lineRows = await (b.db.select(b.db.purchaseLines)).get();
      expect(lineRows.length, 1);

      // Eliminar la compra en A y propagar por merge.
      await a.repo.deletePurchase(purchaseResult.purchaseId);
      final deletedPayload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      final future2 = DateTime.now()
          .toUtc()
          .add(const Duration(days: 2))
          .toIso8601String();
      final deletedPurchase =
          (deletedPayload['purchases'] as List).single as Map<String, dynamic>;
      deletedPurchase['updatedAt'] = future2;
      deletedPurchase['deletedAt'] = future2;
      final deleteReport = await b.repo.importMerge(jsonEncode(deletedPayload));
      expect(deleteReport.errors, isEmpty);
      expect((await b.repo.listPurchases()).items, isEmpty);
    },
  );

  test(
    'compatibilidad: archivo sin suppliers/purchases/purchaseLines no rompe',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      final productId = await a.repo.createProduct(name: 'A', costCents: 400);
      await a.repo.addMovement(productId: productId, type: 'in', quantity: 5);
      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      payload.remove('suppliers');
      payload.remove('purchases');
      payload.remove('purchaseLines');

      final b = await createDevice(name: 'Dispositivo B');
      await linkProfile(a, b);
      await clearSeededData(b);

      final report = await b.repo.importMerge(jsonEncode(payload));
      expect(report.errors, isEmpty);
      expect(
        (await b.repo.listSuppliers(includeInactive: true)).items,
        isEmpty,
      );
      expect((await b.repo.listPurchases()).items, isEmpty);
      expect(((await b.repo.listProducts()).items).single.name, 'A');
      expect(((await b.repo.listProducts()).items).single.currentStock, 5);
    },
  );
}

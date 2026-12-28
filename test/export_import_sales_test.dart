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
    'exportAll incluye customers/sales/saleLines con referencias UUID',
    () async {
      final a = await createDevice();
      final banks = await a.repo.listBanks();
      final bank = banks.firstWhere((b) => b.name == 'Efectivo');
      final customerId = await a.repo.createCustomer(
        name: 'Juan',
        phone: '0412-5555555',
        email: 'juan@example.com',
      );
      final productId = await a.repo.createProduct(
        name: 'Harina',
        priceCents: 1000,
      );
      await a.repo.addMovement(productId: productId, type: 'in', quantity: 10);
      final saleResult = await a.repo.createSale(
        bankId: bank.id,
        customerId: customerId,
        date: DateTime(2026, 6, 15, 10),
        lines: [(productId: productId, quantity: 3, unitPriceCents: 1000)],
        taxCents: 300,
        notes: 'Venta de prueba',
      );

      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      expect(payload['customers'], isA<List>());
      expect(payload['sales'], isA<List>());
      expect(payload['saleLines'], isA<List>());

      final customerJson =
          (payload['customers'] as List).single as Map<String, dynamic>;
      expect(customerJson['uuid'], isA<String>());
      expect(customerJson['encryptedName'], isA<String>());
      expect(customerJson.containsKey('phone'), isFalse);
      expect(customerJson.containsKey('id'), isFalse);

      final saleJson =
          (payload['sales'] as List).single as Map<String, dynamic>;
      expect(saleJson['uuid'], isA<String>());
      expect(saleJson['customerUuid'], customerJson['uuid']);
      expect(saleJson['bankUuid'], isNotNull);
      expect(saleJson['subtotalCents'], 3000);
      expect(saleJson['taxCents'], 300);
      expect(saleJson['totalCents'], 3300);
      expect(saleJson['isPaid'], isTrue);
      expect(saleJson.containsKey('transactionId'), isFalse);
      expect(saleJson.containsKey('customerId'), isFalse);
      expect(saleJson.containsKey('bankId'), isFalse);

      final productRow = await (a.db.select(
        a.db.products,
      )..where((p) => p.id.equals(productId))).getSingle();
      final lineJson =
          (payload['saleLines'] as List).single as Map<String, dynamic>;
      expect(lineJson['saleUuid'], saleJson['uuid']);
      expect(lineJson['productUuid'], productRow.uuid);
      expect(lineJson['quantity'], 3);
      expect(lineJson['unitPriceCents'], 1000);
      expect(lineJson['lineTotalCents'], 3000);

      // Snapshot para el test de importación.
      expect(saleResult.saleId, greaterThan(0));
    },
  );

  test('importMerge inserta customers/sales/saleLines y actualiza por LWW reemplazando líneas', () async {
    final a = await createDevice(name: 'Dispositivo A');
    final b = await createDevice(name: 'Dispositivo B');
    final bank = (await a.repo.listBanks()).firstWhere(
      (b) => b.name == 'Efectivo',
    );
    final customerId = await a.repo.createCustomer(
      name: 'Juan',
      phone: '0412-5555555',
    );
    final productId = await a.repo.createProduct(
      name: 'Harina',
      priceCents: 1000,
    );
    await a.repo.addMovement(productId: productId, type: 'in', quantity: 10);
    final saleResult = await a.repo.createSale(
      bankId: bank.id,
      customerId: customerId,
      date: DateTime(2026, 6, 15, 10),
      lines: [(productId: productId, quantity: 3, unitPriceCents: 1000)],
      taxCents: 300,
      notes: 'Venta de prueba',
    );

    final exportA = await a.repo.exportAll();
    final payloadA = jsonDecode(exportA) as Map<String, dynamic>;

    await linkProfile(a, b);
    await clearSeededData(b);

    final report = await b.repo.importMerge(exportA);
    expect(report.errors, isEmpty);
    expect(report.inserted, greaterThan(0));

    final bCustomers = (await b.repo.listCustomers(includeInactive: true))
        .items;
    expect(bCustomers.length, 1);
    expect(bCustomers.single.name, 'Juan');
    expect(bCustomers.single.phone, '0412-5555555');

    final bSales = (await b.repo.listSales()).items;
    expect(bSales.length, 1);
    final imported = bSales.single;
    expect(imported.customerName, 'Juan');
    expect(imported.bankName, 'Efectivo');
    expect(imported.subtotalCents, 3000);
    expect(imported.taxCents, 300);
    expect(imported.totalCents, 3300);
    expect(imported.notes, 'Venta de prueba');
    expect(imported.lines.length, 1);
    expect(imported.lines.single.productName, 'Harina');
    expect(imported.lines.single.quantity, 3);

    // transactionId no viaja: al importar queda null.
    final rawSale = await (b.db.select(
      b.db.sales,
    )..where((s) => s.id.equals(imported.id))).getSingle();
    expect(rawSale.transactionId, isNull);
    expect(imported.transactionId, isNull);

    // El stock se reconstruye desde los inventoryMovements importados.
    final bProduct = ((await b.repo.listProducts()).items).single;
    expect(bProduct.currentStock, 7);

    // Reimportar no duplica.
    final second = await b.repo.importMerge(exportA);
    expect(second.errors, isEmpty);
    expect(second.inserted, 0);
    expect(second.updated, 0);
    expect(((await b.repo.listSales()).items).length, 1);

    // LWW: versión más reciente de la venta con líneas distintas.
    final future = DateTime.now()
        .toUtc()
        .add(const Duration(days: 1))
        .toIso8601String();
    final payloadUpdate = Map<String, dynamic>.from(payloadA);
    payloadUpdate['sales'] = [
      {
        ...(payloadA['sales'] as List).single as Map<String, dynamic>,
        'subtotalCents': 5000,
        'taxCents': 0,
        'totalCents': 5000,
        'updatedAt': future,
      },
    ];
    payloadUpdate['saleLines'] = [
      {
        ...(payloadA['saleLines'] as List).single as Map<String, dynamic>,
        'quantity': 5,
        'unitPriceCents': 1000,
        'lineTotalCents': 5000,
        'updatedAt': future,
      },
    ];

    final updateReport = await b.repo.importMerge(jsonEncode(payloadUpdate));
    expect(updateReport.errors, isEmpty);
    expect(updateReport.inserted, 0);
    expect(updateReport.updated, 2); // 1 sale + 1 saleLine

    final updatedSales = (await b.repo.listSales()).items;
    expect(updatedSales.length, 1);
    expect(updatedSales.single.id, imported.id);
    expect(updatedSales.single.subtotalCents, 5000);
    expect(updatedSales.single.totalCents, 5000);
    expect(updatedSales.single.lines.length, 1);
    expect(updatedSales.single.lines.single.quantity, 5);
    expect(updatedSales.single.lines.single.lineTotalCents, 5000);

    // Sin duplicar líneas: sigue existiendo una sola fila en sale_lines.
    final lineRows = await (b.db.select(b.db.saleLines)).get();
    expect(lineRows.length, 1);

    // Eliminar la venta en A y propagar por merge. El updatedAt de la venta
    // debe ser posterior al update LWW simulado con fecha futura.
    await a.repo.deleteSale(saleResult.saleId);
    final deletedPayload =
        jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
    final future2 = DateTime.now()
        .toUtc()
        .add(const Duration(days: 2))
        .toIso8601String();
    final deletedSale =
        (deletedPayload['sales'] as List).single as Map<String, dynamic>;
    deletedSale['updatedAt'] = future2;
    deletedSale['deletedAt'] = future2;
    final deleteReport = await b.repo.importMerge(jsonEncode(deletedPayload));
    expect(deleteReport.errors, isEmpty);
    expect((await b.repo.listSales()).items, isEmpty);
  });

  test(
    'compatibilidad: archivo sin customers/sales/saleLines no rompe',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      final productId = await a.repo.createProduct(name: 'Harina');
      await a.repo.addMovement(productId: productId, type: 'in', quantity: 5);
      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      payload.remove('customers');
      payload.remove('sales');
      payload.remove('saleLines');

      final b = await createDevice(name: 'Dispositivo B');
      await linkProfile(a, b);
      await clearSeededData(b);

      final report = await b.repo.importMerge(jsonEncode(payload));
      expect(report.errors, isEmpty);
      expect(
        (await b.repo.listCustomers(includeInactive: true)).items,
        isEmpty,
      );
      expect((await b.repo.listSales()).items, isEmpty);
      expect(((await b.repo.listProducts()).items).single.name, 'Harina');
    },
  );
}

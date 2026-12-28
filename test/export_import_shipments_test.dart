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
    await device.db.delete(device.db.shipmentEvents).go();
    await device.db.delete(device.db.shipments).go();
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
    'exportAll incluye shipments/shipmentEvents y excluye envíos borrados',
    () async {
      final a = await createDevice();
      final bank = (await a.repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final productId = await a.repo.createProduct(name: 'A', priceCents: 1000);
      await a.repo.addMovement(productId: productId, type: 'in', quantity: 10);
      final sale = await a.repo.createSale(
        bankId: bank.id,
        date: DateTime(2026, 6, 15),
        lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
      );
      final shipmentId = await a.repo.createShipment(
        saleId: sale.saleId,
        carrier: 'MRW',
        trackingNumber: 'ABC123',
        recipientName: 'Juan Pérez',
        address: 'Av. Principal #5',
        notes: 'Entregar en la tarde',
        costCents: 500,
        isPaid: true,
        estimatedDeliveryDate: DateTime(2026, 6, 20),
      );
      await a.repo.changeShipmentStatus(
        shipmentId,
        newStatus: 'picked_up',
        note: 'Recogido',
      );
      await a.repo.changeShipmentStatus(shipmentId, newStatus: 'in_transit');

      // Envío borrado: no debe exportarse ni sus eventos.
      final deletedId = await a.repo.createShipment(
        carrier: 'Zoom',
        recipientName: 'Borrado',
        address: 'Dir',
        costCents: 100,
      );
      await a.repo.deleteShipment(deletedId);

      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      expect(payload['shipments'], isA<List>());
      expect(payload['shipmentEvents'], isA<List>());
      final shipmentsJson = payload['shipments'] as List;
      final eventsJson = payload['shipmentEvents'] as List;
      expect(shipmentsJson.length, 1);
      expect(eventsJson.length, 3);

      final saleRow = await (a.db.select(
        a.db.sales,
      )..where((s) => s.id.equals(sale.saleId))).getSingle();
      final shipmentJson = shipmentsJson.single as Map<String, dynamic>;
      expect(shipmentJson['uuid'], isA<String>());
      expect(shipmentJson['saleUuid'], saleRow.uuid);
      expect(shipmentJson['carrier'], 'MRW');
      expect(shipmentJson['trackingNumber'], 'ABC123');
      expect(shipmentJson['encryptedRecipientName'], isA<String>());
      expect(shipmentJson['encryptedAddress'], isA<String>());
      expect(shipmentJson['encryptedNotes'], isA<String>());
      expect(shipmentJson['status'], 'in_transit');
      expect(shipmentJson['costCents'], 500);
      expect(shipmentJson['isPaid'], isTrue);
      expect(shipmentJson['shippedDate'], isNotNull);
      expect(shipmentJson['estimatedDeliveryDate'], isNotNull);
      expect(shipmentJson['deliveredDate'], isNull);
      expect(shipmentJson.containsKey('id'), isFalse);
      expect(shipmentJson.containsKey('profileId'), isFalse);
      expect(shipmentJson.containsKey('saleId'), isFalse);

      for (final raw in eventsJson) {
        final event = raw as Map<String, dynamic>;
        expect(event['uuid'], isA<String>());
        expect(event['shipmentUuid'], shipmentJson['uuid']);
        expect(event['status'], isA<String>());
        expect(event['createdAt'], isA<String>());
        expect(event.containsKey('id'), isFalse);
        expect(event.containsKey('shipmentId'), isFalse);
      }
      expect(
        eventsJson.map((e) => (e as Map<String, dynamic>)['status']).toList(),
        ['pending', 'picked_up', 'in_transit'],
      );
    },
  );

  test(
    'importMerge inserta, actualiza por LWW y eventos son append-only',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      final b = await createDevice(name: 'Dispositivo B');
      final bank = (await a.repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final productId = await a.repo.createProduct(name: 'A', priceCents: 1000);
      await a.repo.addMovement(productId: productId, type: 'in', quantity: 10);
      final sale = await a.repo.createSale(
        bankId: bank.id,
        date: DateTime(2026, 6, 15),
        lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
      );
      final shipmentId = await a.repo.createShipment(
        saleId: sale.saleId,
        carrier: 'MRW',
        trackingNumber: 'ABC123',
        recipientName: 'Juan Pérez',
        address: 'Av. Principal #5',
        notes: 'Entregar en la tarde',
        costCents: 500,
        estimatedDeliveryDate: DateTime(2026, 6, 20),
      );
      await a.repo.changeShipmentStatus(
        shipmentId,
        newStatus: 'picked_up',
        note: 'Recogido',
      );

      final exportA = await a.repo.exportAll();
      final payloadA = jsonDecode(exportA) as Map<String, dynamic>;

      await linkProfile(a, b);
      await clearSeededData(b);
      final report = await b.repo.importMerge(exportA);
      expect(report.errors, isEmpty);
      expect(report.inserted, greaterThan(0));

      final bShipments = (await b.repo.listShipments()).items;
      expect(bShipments.length, 1);
      final imported = bShipments.single;
      expect(imported.carrier, 'MRW');
      expect(imported.trackingNumber, 'ABC123');
      expect(imported.recipientName, 'Juan Pérez');
      expect(imported.address, 'Av. Principal #5');
      expect(imported.notes, 'Entregar en la tarde');
      expect(imported.costCents, 500);
      expect(imported.isPaid, isFalse);
      expect(imported.status, 'picked_up');
      expect(imported.estimatedDeliveryDate, DateTime(2026, 6, 20));
      expect(imported.saleShortLabel, startsWith('Venta '));
      expect(imported.events.length, 2);
      expect(imported.events.map((e) => e.status).toList(), [
        'pending',
        'picked_up',
      ]);
      expect(imported.events.last.note, 'Recogido');

      // Reimportar el mismo archivo no duplica envíos ni eventos.
      final second = await b.repo.importMerge(exportA);
      expect(second.errors, isEmpty);
      expect(second.inserted, 0);
      expect(second.updated, 0);
      final reshipments = (await b.repo.listShipments()).items;
      expect(reshipments.length, 1);
      expect(reshipments.single.events.length, 2);

      // LWW: actualizar envío (más reciente) sin reemplazar eventos.
      final future = DateTime.now()
          .toUtc()
          .add(const Duration(days: 1))
          .toIso8601String();
      final payloadUpdate = Map<String, dynamic>.from(payloadA);
      final updatedShipment =
          (payloadA['shipments'] as List).single as Map<String, dynamic>;
      payloadUpdate['shipments'] = [
        {
          ...updatedShipment,
          'carrier': 'Zoom',
          'status': 'in_transit',
          'costCents': 700,
          'isPaid': true,
          'updatedAt': future,
        },
      ];
      final updateReport = await b.repo.importMerge(jsonEncode(payloadUpdate));
      expect(updateReport.errors, isEmpty);
      expect(updateReport.inserted, 0);
      expect(updateReport.updated, 1);

      var updated = ((await b.repo.listShipments()).items).single;
      expect(updated.carrier, 'Zoom');
      expect(updated.status, 'in_transit');
      expect(updated.costCents, 700);
      expect(updated.isPaid, isTrue);
      // Los eventos existentes se conservan sin duplicarse.
      expect(updated.events.length, 2);

      // Evento nuevo con UUID nuevo: se inserta (append-only).
      final newEventUuid = 'evento-nuevo-uuid-1234';
      final payloadWithEvent = Map<String, dynamic>.from(payloadA);
      payloadWithEvent['shipments'] = payloadUpdate['shipments'];
      payloadWithEvent['shipmentEvents'] = [
        ...(payloadA['shipmentEvents'] as List),
        {
          'uuid': newEventUuid,
          'shipmentUuid': updatedShipment['uuid'],
          'status': 'delivered',
          'encryptedNote': null,
          'createdAt': future,
        },
      ];
      final eventReport = await b.repo.importMerge(
        jsonEncode(payloadWithEvent),
      );
      expect(eventReport.errors, isEmpty);
      expect(eventReport.inserted, 1);
      updated = ((await b.repo.listShipments()).items).single;
      expect(updated.events.map((e) => e.status).toList(), [
        'pending',
        'picked_up',
        'delivered',
      ]);

      // Reimportar de nuevo no duplica el evento nuevo.
      final third = await b.repo.importMerge(jsonEncode(payloadWithEvent));
      expect(third.errors, isEmpty);
      expect(third.inserted, 0);
      final finalShipment = ((await b.repo.listShipments()).items).single;
      expect(finalShipment.events.length, 3);
    },
  );

  test(
    'compatibilidad: archivo sin shipments/shipmentEvents no rompe',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      final productId = await a.repo.createProduct(name: 'A', priceCents: 1000);
      await a.repo.addMovement(productId: productId, type: 'in', quantity: 5);
      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      payload.remove('shipments');
      payload.remove('shipmentEvents');

      final b = await createDevice(name: 'Dispositivo B');
      await linkProfile(a, b);
      await clearSeededData(b);
      final report = await b.repo.importMerge(jsonEncode(payload));
      expect(report.errors, isEmpty);
      expect((await b.repo.listShipments()).items, isEmpty);
      expect(((await b.repo.listProducts()).items).single.name, 'A');
    },
  );
}

import 'dart:convert';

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

  Future<int> createSaleForTest() async {
    final productId = await repo.createProduct(name: 'A', priceCents: 1000);
    await repo.addMovement(productId: productId, type: 'in', quantity: 10);
    final result = await repo.createSale(
      bankId: bankId,
      date: DateTime(2026, 6, 15),
      lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
    );
    return result.saleId;
  }

  test('createShipment cifra datos y crea evento inicial pending', () async {
    final id = await repo.createShipment(
      carrier: 'MRW',
      trackingNumber: 'ABC123',
      recipientName: 'Juan Pérez',
      address: 'Av. Principal #5',
      notes: 'Entregar en la tarde',
      costCents: 500,
    );

    final row = await (db.select(
      db.shipments,
    )..where((s) => s.id.equals(id))).getSingle();
    expect(row.uuid, isNotEmpty);
    expect(row.status, 'pending');
    expect(row.costCents, 500);
    expect(row.isPaid, isFalse);
    expect(row.trackingNumber, 'ABC123');
    expect(row.deletedAt, isNull);
    expect(row.encryptedRecipientName, isNotEmpty);
    expect(row.encryptedAddress, isNotEmpty);
    expect(row.encryptedNotes, isNotNull);
    expect(
      utf8.decode(row.encryptedRecipientName, allowMalformed: true),
      isNot(contains('Juan')),
    );
    expect(
      utf8.decode(row.encryptedAddress, allowMalformed: true),
      isNot(contains('Principal')),
    );
    expect(
      utf8.decode(row.encryptedNotes!, allowMalformed: true),
      isNot(contains('tarde')),
    );

    final shipment = await repo.getShipment(id);
    expect(shipment, isNotNull);
    expect(shipment!.carrier, 'MRW');
    expect(shipment.trackingNumber, 'ABC123');
    expect(shipment.recipientName, 'Juan Pérez');
    expect(shipment.address, 'Av. Principal #5');
    expect(shipment.notes, 'Entregar en la tarde');
    expect(shipment.status, 'pending');
    expect(shipment.costCents, 500);
    expect(shipment.isPaid, isFalse);
    expect(shipment.shippedDate, isNull);
    expect(shipment.deliveredDate, isNull);
    expect(shipment.saleId, isNull);
    expect(shipment.saleShortLabel, isNull);

    // Evento inicial 'pending'.
    expect(shipment.events.length, 1);
    expect(shipment.events.single.status, 'pending');
    expect(shipment.events.single.note, isNull);
    final eventRow = await (db.select(
      db.shipmentEvents,
    )..where((e) => e.shipmentId.equals(id))).getSingle();
    expect(eventRow.uuid, isNotEmpty);
    expect(eventRow.status, 'pending');

    // Validaciones.
    await expectLater(
      repo.createShipment(
        carrier: '  ',
        recipientName: 'X',
        address: 'Y',
        costCents: 0,
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.createShipment(
        carrier: 'MRW',
        recipientName: 'X',
        address: 'Y',
        costCents: -1,
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.createShipment(
        carrier: 'MRW',
        recipientName: 'X',
        address: 'Y',
        costCents: 0,
        saleId: 999999,
      ),
      throwsA(isA<ProfileException>()),
    );
  });

  test(
    'changeShipmentStatus agrega eventos, setea shippedDate y deliveredDate',
    () async {
      final id = await repo.createShipment(
        carrier: 'Zoom',
        recipientName: 'Ana',
        address: 'Calle 1',
        costCents: 300,
      );
      expect((await repo.getShipment(id))!.shippedDate, isNull);

      await repo.changeShipmentStatus(
        id,
        newStatus: 'picked_up',
        note: 'Recogido en tienda',
      );
      var shipment = await repo.getShipment(id);
      expect(shipment!.status, 'picked_up');
      expect(shipment.events.length, 2);
      expect(shipment.events.last.status, 'picked_up');
      expect(shipment.events.last.note, 'Recogido en tienda');
      expect(shipment.shippedDate, isNull);

      await repo.changeShipmentStatus(id, newStatus: 'in_transit');
      shipment = await repo.getShipment(id);
      expect(shipment!.status, 'in_transit');
      expect(shipment.shippedDate, isNotNull);
      expect(shipment.events.length, 3);
      expect(shipment.events.last.status, 'in_transit');

      await repo.changeShipmentStatus(
        id,
        newStatus: 'delivered',
        note: 'Entregado al destinatario',
      );
      shipment = await repo.getShipment(id);
      expect(shipment!.status, 'delivered');
      expect(shipment.shippedDate, isNotNull);
      expect(shipment.deliveredDate, isNotNull);
      expect(shipment.events.length, 4);
      expect(shipment.events.last.status, 'delivered');
      expect(shipment.events.last.note, 'Entregado al destinatario');

      await expectLater(
        repo.changeShipmentStatus(id, newStatus: 'invalido'),
        throwsA(isA<ProfileException>()),
      );
      expect((await repo.getShipment(id))!.events.length, 4);
    },
  );

  test('changeShipmentStatus pending->delivered setea ambas fechas', () async {
    final id = await repo.createShipment(
      carrier: 'DHL',
      recipientName: 'Luis',
      address: 'Calle 2',
      costCents: 0,
    );
    await repo.changeShipmentStatus(id, newStatus: 'delivered');
    final shipment = await repo.getShipment(id);
    expect(shipment!.shippedDate, isNotNull);
    expect(shipment.deliveredDate, isNotNull);
  });

  test('updateShipment edita campos sin cambiar status', () async {
    final id = await repo.createShipment(
      carrier: 'MRW',
      trackingNumber: 'T1',
      recipientName: 'Juan',
      address: 'Dir 1',
      notes: 'Nota 1',
      costCents: 100,
    );
    await repo.changeShipmentStatus(id, newStatus: 'picked_up');
    final estimated = DateTime(2026, 7, 1);
    await repo.updateShipment(
      id,
      carrier: 'Zoom',
      trackingNumber: 'T2',
      recipientName: 'Juan Pérez',
      address: 'Dir 2',
      notes: 'Nota 2',
      costCents: 250,
      isPaid: true,
      estimatedDeliveryDate: estimated,
    );
    final shipment = await repo.getShipment(id);
    expect(shipment!.carrier, 'Zoom');
    expect(shipment.trackingNumber, 'T2');
    expect(shipment.recipientName, 'Juan Pérez');
    expect(shipment.address, 'Dir 2');
    expect(shipment.notes, 'Nota 2');
    expect(shipment.costCents, 250);
    expect(shipment.isPaid, isTrue);
    expect(shipment.estimatedDeliveryDate, estimated);
    // El status solo cambia por changeShipmentStatus.
    expect(shipment.status, 'picked_up');
    expect(shipment.events.length, 2);
  });

  test(
    'listShipments filtra por status y busca por tracking/carrier/destinatario',
    () async {
      final pendingId = await repo.createShipment(
        carrier: 'MRW',
        trackingNumber: 'ABC123',
        recipientName: 'Juan Pérez',
        address: 'Dir A',
        costCents: 100,
      );
      final transitId = await repo.createShipment(
        carrier: 'Zoom',
        trackingNumber: 'XYZ999',
        recipientName: 'María Gómez',
        address: 'Dir B',
        costCents: 200,
      );
      await repo.changeShipmentStatus(transitId, newStatus: 'in_transit');
      final deliveredId = await repo.createShipment(
        carrier: 'DHL',
        recipientName: 'Carlos Ruiz',
        address: 'Dir C',
        costCents: 300,
      );
      await repo.changeShipmentStatus(deliveredId, newStatus: 'delivered');

      final all = (await repo.listShipments()).items;
      expect(all.length, 3);
      expect(all.first.id, deliveredId);
      expect(all.last.id, pendingId);

      final pending = (await repo.listShipments(status: 'pending')).items;
      expect(pending.map((s) => s.id), [pendingId]);

      final inTransit = (await repo.listShipments(status: 'in_transit')).items;
      expect(inTransit.map((s) => s.id), [transitId]);

      final byTracking = (await repo.listShipments(search: 'abc123')).items;
      expect(byTracking.map((s) => s.id), [pendingId]);

      final byCarrier = (await repo.listShipments(search: 'zoom')).items;
      expect(byCarrier.map((s) => s.id), [transitId]);

      final byRecipient = (await repo.listShipments(search: 'GÓMEZ')).items;
      expect(byRecipient.map((s) => s.id), [transitId]);

      final noMatch = (await repo.listShipments(search: 'inexistente')).items;
      expect(noMatch, isEmpty);

      await expectLater(
        repo.listShipments(status: 'invalido'),
        throwsA(isA<ProfileException>()),
      );
    },
  );

  test('deleteShipment hace soft-delete y conserva los eventos', () async {
    final id = await repo.createShipment(
      carrier: 'MRW',
      recipientName: 'Juan',
      address: 'Dir',
      costCents: 0,
    );
    await repo.changeShipmentStatus(id, newStatus: 'picked_up');

    await repo.deleteShipment(id);

    expect(await repo.getShipment(id), isNull);
    expect((await repo.listShipments()).items, isEmpty);
    final row = await (db.select(
      db.shipments,
    )..where((s) => s.id.equals(id))).getSingle();
    expect(row.deletedAt, isNotNull);

    final events = await (db.select(
      db.shipmentEvents,
    )..where((e) => e.shipmentId.equals(id))).get();
    expect(events.length, 2);

    await expectLater(
      repo.deleteShipment(id),
      throwsA(isA<ProfileException>()),
    );
  });

  test('shipmentsBySale retorna todos los envíos de la venta', () async {
    final saleId = await createSaleForTest();
    final s1 = await repo.createShipment(
      saleId: saleId,
      carrier: 'MRW',
      trackingNumber: 'A1',
      recipientName: 'Juan',
      address: 'Dir 1',
      costCents: 100,
    );
    final s2 = await repo.createShipment(
      saleId: saleId,
      carrier: 'Zoom',
      recipientName: 'Juan',
      address: 'Dir 2',
      costCents: 200,
    );
    final otherId = await repo.createShipment(
      carrier: 'DHL',
      recipientName: 'Otro',
      address: 'Dir 3',
      costCents: 100,
    );

    final list = await repo.shipmentsBySale(saleId);
    expect(list.map((s) => s.id).toSet(), {s1, s2});
    expect(list.every((s) => s.saleShortLabel != null), isTrue);
    expect(list.first.saleShortLabel, startsWith('Venta '));

    final other = await repo.getShipment(otherId);
    expect(other!.saleId, isNull);
    expect(await repo.shipmentsBySale(999999), isEmpty);
  });
}

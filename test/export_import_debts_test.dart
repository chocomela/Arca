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

  Future<_Device> createDevice({String name = 'Deudor'}) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: name, pin: '123456');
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
    await device.db.delete(device.db.debtPayments).go();
    await device.db.delete(device.db.debts).go();
    await device.db.delete(device.db.savingsContributions).go();
    await device.db.delete(device.db.savingsGoals).go();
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
    'exportAll incluye deudas y pagos con UUIDs, referencias y soft-deletes',
    () async {
      final a = await createDevice();
      final bank = (await a.repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final tx = await a.repo.createTransaction(
        direction: 'income',
        bankId: bank.id,
        amountCents: 30000,
        date: DateTime(2026, 1, 9),
        description: 'Cobro de cuota',
      );
      final txRow = await (a.db.select(
        a.db.transactions,
      )..where((t) => t.id.equals(tx.id))).getSingle();

      final debtId = await a.repo.createDebt(
        counterparty: 'Juan Pérez',
        notes: 'Préstamo personal',
        direction: 'owed_to_me',
        principalCents: 100000,
        date: DateTime(2026, 1, 1),
        dueDate: DateTime(2026, 12, 31),
      );
      await a.repo.addDebtPayment(
        debtId: debtId,
        amountCents: 30000,
        date: DateTime(2026, 1, 10),
        note: 'Cuota 1',
        transactionId: tx.id,
      );
      final deletedPaymentId = await a.repo.addDebtPayment(
        debtId: debtId,
        amountCents: 5000,
        date: DateTime(2026, 1, 11),
        note: 'Error',
      );
      await a.repo.deleteDebtPayment(deletedPaymentId);

      final deletedDebtId = await a.repo.createDebt(
        counterparty: 'Ana Gómez',
        direction: 'i_owe',
        principalCents: 20000,
      );
      await a.repo.addDebtPayment(
        debtId: deletedDebtId,
        amountCents: 10000,
        date: DateTime(2026, 1, 12),
      );
      await a.repo.deleteDebt(deletedDebtId);

      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      final debtsJson = payload['debts'] as List;
      final paymentsJson = payload['debtPayments'] as List;
      expect(debtsJson.length, 2);
      expect(paymentsJson.length, 3);

      final debtRow = await (a.db.select(
        a.db.debts,
      )..where((d) => d.id.equals(debtId))).getSingle();
      final deletedDebtRow = await (a.db.select(
        a.db.debts,
      )..where((d) => d.id.equals(deletedDebtId))).getSingle();

      final debtJson = debtsJson.cast<Map<String, dynamic>>().firstWhere(
        (d) => d['uuid'] == debtRow.uuid,
      );
      expect(debtJson['encryptedCounterparty'], isA<String>());
      expect(debtJson['encryptedNotes'], isA<String>());
      expect(debtJson['direction'], 'owed_to_me');
      expect(debtJson['principalCents'], 100000);
      expect(debtJson['date'], isA<String>());
      expect(debtJson['dueDate'], isA<String>());
      expect(debtJson['isActive'], isTrue);
      expect(debtJson['createdAt'], isA<String>());
      expect(debtJson['updatedAt'], isA<String>());
      expect(debtJson['deletedAt'], isNull);
      expect(debtJson.containsKey('id'), isFalse);
      expect(debtJson.containsKey('profileId'), isFalse);

      final deletedDebtJson = debtsJson.cast<Map<String, dynamic>>().firstWhere(
        (d) => d['uuid'] == deletedDebtRow.uuid,
      );
      expect(deletedDebtJson['deletedAt'], isA<String>());
      expect(deletedDebtJson['dueDate'], isNull);

      final payments = paymentsJson.cast<Map<String, dynamic>>();
      final linked = payments.firstWhere((p) => p['amountCents'] == 30000);
      expect(linked['debtUuid'], debtRow.uuid);
      expect(linked['transactionUuid'], txRow.uuid);
      expect(linked['encryptedNote'], isA<String>());
      expect(linked['date'], isA<String>());
      expect(linked['createdAt'], isA<String>());
      expect(linked['updatedAt'], isA<String>());
      expect(linked['deletedAt'], isNull);
      expect(linked.containsKey('id'), isFalse);
      expect(linked.containsKey('profileId'), isFalse);
      expect(linked.containsKey('debtId'), isFalse);
      expect(linked.containsKey('transactionId'), isFalse);

      final deletedPayment = payments.firstWhere(
        (p) => p['amountCents'] == 5000 && p['deletedAt'] != null,
      );
      expect(deletedPayment['debtUuid'], debtRow.uuid);
      expect(deletedPayment['deletedAt'], isA<String>());

      final deletedDebtPayment = payments.firstWhere(
        (p) => p['debtUuid'] == deletedDebtRow.uuid,
      );
      expect(deletedDebtPayment['amountCents'], 10000);
      expect(deletedDebtPayment['deletedAt'], isNull);
    },
  );

  test(
    'importMerge inserta deudas/pagos, resuelve referencias y aplica LWW',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      final bank = (await a.repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final tx = await a.repo.createTransaction(
        direction: 'income',
        bankId: bank.id,
        amountCents: 20000,
        date: DateTime(2026, 1, 9),
        description: 'Cobro inicial',
      );
      final debtId = await a.repo.createDebt(
        counterparty: 'Juan Pérez',
        notes: 'Préstamo personal',
        direction: 'owed_to_me',
        principalCents: 100000,
        date: DateTime(2026, 1, 1),
        dueDate: DateTime(2026, 12, 31),
      );
      await a.repo.addDebtPayment(
        debtId: debtId,
        amountCents: 30000,
        date: DateTime(2026, 1, 10),
        note: 'Cuota 1',
        transactionId: tx.id,
      );
      final paymentId = await a.repo.addDebtPayment(
        debtId: debtId,
        amountCents: 10000,
        date: DateTime(2026, 1, 11),
        note: 'Cuota 2',
      );
      final exportA = await a.repo.exportAll();

      final b = await createDevice(name: 'Dispositivo B');
      await linkProfile(a, b);
      await clearSeededData(b);
      final report = await b.repo.importMerge(exportA);
      expect(report.errors, isEmpty);
      expect(report.inserted, greaterThan(0));

      var debts = (await b.repo.listDebts(includeInactive: true)).items;
      expect(debts.length, 1);
      var debt = debts.single;
      expect(debt.counterparty, 'Juan Pérez');
      expect(debt.notes, 'Préstamo personal');
      expect(debt.direction, 'owed_to_me');
      expect(debt.principalCents, 100000);
      expect(debt.totalPaidCents, 40000);
      expect(debt.remainingCents, 60000);
      expect(debt.date, DateTime(2026, 1, 1));
      expect(debt.dueDate, DateTime(2026, 12, 31));
      expect(debt.isActive, isTrue);
      var payments = await b.repo.listDebtPayments(debt.id);
      expect(payments.map((p) => p.amountCents), [10000, 30000]);
      expect(payments.map((p) => p.note), ['Cuota 2', 'Cuota 1']);
      final linkedPayment = payments.firstWhere((p) => p.amountCents == 30000);
      expect(linkedPayment.transactionId, isNotNull);
      final importedTx = await (b.db.select(
        b.db.transactions,
      )..where((t) => t.id.equals(linkedPayment.transactionId!))).getSingle();
      expect(importedTx.uuid, isNotEmpty);
      expect(importedTx.profileId, b.profileId);

      // Reimportar el mismo archivo no duplica deudas ni pagos.
      final second = await b.repo.importMerge(exportA);
      expect(second.errors, isEmpty);
      expect(second.inserted, 0);
      expect(second.updated, 0);
      expect(((await b.repo.listDebts(includeInactive: true)).items).length, 1);
      debt = ((await b.repo.listDebts()).items).single;
      expect((await b.repo.listDebtPayments(debt.id)).length, 2);

      // LWW: en A se edita la deuda y se borra un pago con fechas recientes.
      await a.repo.updateDebt(
        debtId,
        counterparty: 'Juan Pérez Jr.',
        clearNotes: true,
        direction: 'i_owe',
        principalCents: 90000,
        clearDueDate: true,
      );
      await a.repo.deleteDebtPayment(paymentId);
      final future = DateTime.now().add(const Duration(minutes: 1));
      await (a.db.update(a.db.debts)..where((d) => d.id.equals(debtId))).write(
        DebtsCompanion(updatedAt: Value(future)),
      );
      await (a.db.update(a.db.debtPayments)
            ..where((p) => p.id.equals(paymentId)))
          .write(DebtPaymentsCompanion(updatedAt: Value(future)));
      final exportA2 = await a.repo.exportAll();

      final updateReport = await b.repo.importMerge(exportA2);
      expect(updateReport.errors, isEmpty);
      expect(updateReport.inserted, 0);
      expect(updateReport.updated, 2);

      debts = (await b.repo.listDebts(includeInactive: true)).items;
      expect(debts.length, 1);
      debt = debts.single;
      expect(debt.counterparty, 'Juan Pérez Jr.');
      expect(debt.notes, isNull);
      expect(debt.direction, 'i_owe');
      expect(debt.principalCents, 90000);
      expect(debt.dueDate, isNull);
      expect(debt.totalPaidCents, 30000);
      payments = await b.repo.listDebtPayments(debt.id);
      expect(payments.map((p) => p.amountCents), [30000]);
      expect(payments.single.note, 'Cuota 1');

      final repeat = await b.repo.importMerge(exportA2);
      expect(repeat.errors, isEmpty);
      expect(repeat.inserted, 0);
      expect(repeat.updated, 0);
    },
  );

  test('compatibilidad: archivo sin debts/debtPayments', () async {
    final a = await createDevice(name: 'Dispositivo A');
    await a.repo.createProduct(name: 'Café', priceCents: 1000);
    final payload =
        jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
    payload.remove('debts');
    payload.remove('debtPayments');

    final b = await createDevice(name: 'Dispositivo B');
    await linkProfile(a, b);
    await clearSeededData(b);
    final report = await b.repo.importMerge(jsonEncode(payload));
    expect(report.errors, isEmpty);
    expect((await b.repo.listDebts(includeInactive: true)).items, isEmpty);
    expect(((await b.repo.listProducts()).items).single.name, 'Café');
  });
}

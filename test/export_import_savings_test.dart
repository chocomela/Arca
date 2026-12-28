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

  Future<_Device> createDevice({String name = 'Ahorrador'}) async {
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
    'exportAll incluye metas y aportes con UUIDs, referencias y soft-deletes',
    () async {
      final a = await createDevice();
      final bank = (await a.repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final bankRow = await (a.db.select(
        a.db.banks,
      )..where((b) => b.id.equals(bank.id))).getSingle();

      final goalId = await a.repo.createSavingsGoal(
        name: 'Viaje',
        notes: 'Pasajes',
        targetCents: 100000,
        bankId: bank.id,
        deadline: DateTime(2026, 12, 31),
      );
      await a.repo.addSavingsContribution(
        goalId: goalId,
        amountCents: 30000,
        date: DateTime(2026, 1, 10),
        note: 'Quincena',
      );
      await a.repo.addSavingsContribution(
        goalId: goalId,
        amountCents: -5000,
        date: DateTime(2026, 1, 11),
        note: 'Emergencia',
      );
      await a.repo.addSavingsContribution(
        goalId: goalId,
        amountCents: 20000,
        date: DateTime(2026, 1, 12),
      );
      final deletedContributionId = await a.repo.addSavingsContribution(
        goalId: goalId,
        amountCents: 1000,
        date: DateTime(2026, 1, 13),
      );
      await a.repo.deleteSavingsContribution(deletedContributionId);

      final deletedGoalId = await a.repo.createSavingsGoal(
        name: 'Emergencia',
        targetCents: 50000,
      );
      await a.repo.addSavingsContribution(
        goalId: deletedGoalId,
        amountCents: 10000,
      );
      await a.repo.deleteSavingsGoal(deletedGoalId);

      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      final goalsJson = payload['savingsGoals'] as List;
      final contributionsJson = payload['savingsContributions'] as List;
      expect(goalsJson.length, 2);
      expect(contributionsJson.length, 5);

      final goalRow = await (a.db.select(
        a.db.savingsGoals,
      )..where((g) => g.id.equals(goalId))).getSingle();
      final deletedGoalRow = await (a.db.select(
        a.db.savingsGoals,
      )..where((g) => g.id.equals(deletedGoalId))).getSingle();

      final goalJson = goalsJson.cast<Map<String, dynamic>>().firstWhere(
        (g) => g['uuid'] == goalRow.uuid,
      );
      expect(goalJson['encryptedName'], isA<String>());
      expect(goalJson['encryptedNotes'], isA<String>());
      expect(goalJson['targetCents'], 100000);
      expect(goalJson['bankUuid'], bankRow.uuid);
      expect(goalJson['deadline'], isNotNull);
      expect(goalJson['isActive'], isTrue);
      expect(goalJson['createdAt'], isA<String>());
      expect(goalJson['updatedAt'], isA<String>());
      expect(goalJson['deletedAt'], isNull);
      expect(goalJson.containsKey('id'), isFalse);
      expect(goalJson.containsKey('profileId'), isFalse);
      expect(goalJson.containsKey('bankId'), isFalse);

      final deletedGoalJson = goalsJson.cast<Map<String, dynamic>>().firstWhere(
        (g) => g['uuid'] == deletedGoalRow.uuid,
      );
      expect(deletedGoalJson['deletedAt'], isA<String>());

      for (final raw in contributionsJson) {
        final contribution = raw as Map<String, dynamic>;
        expect(contribution['uuid'], isA<String>());
        expect(contribution['amountCents'], isA<int>());
        expect(contribution['date'], isA<String>());
        expect(contribution['createdAt'], isA<String>());
        expect(contribution['updatedAt'], isA<String>());
        expect(contribution.containsKey('id'), isFalse);
        expect(contribution.containsKey('profileId'), isFalse);
        expect(contribution.containsKey('goalId'), isFalse);
      }

      final contributions = contributionsJson.cast<Map<String, dynamic>>();
      final withdrawal = contributions.firstWhere(
        (c) => c['amountCents'] == -5000,
      );
      expect(withdrawal['goalUuid'], goalRow.uuid);
      expect(withdrawal['encryptedNote'], isA<String>());

      final deletedContribution = contributions.firstWhere(
        (c) =>
            c['amountCents'] == 1000 &&
            c['goalUuid'] == goalRow.uuid &&
            c['deletedAt'] != null,
      );
      expect(deletedContribution['deletedAt'], isA<String>());

      final deletedGoalContribution = contributions.firstWhere(
        (c) =>
            c['goalUuid'] == deletedGoalRow.uuid && c['amountCents'] == 10000,
      );
      expect(deletedGoalContribution['deletedAt'], isNull);
    },
  );

  test(
    'importMerge inserta metas/aportes, resuelve referencias y aplica LWW',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      final bank = (await a.repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final goalId = await a.repo.createSavingsGoal(
        name: 'Viaje',
        notes: 'Pasajes y hotel',
        targetCents: 100000,
        bankId: bank.id,
        deadline: DateTime(2026, 12, 31),
      );
      await a.repo.addSavingsContribution(
        goalId: goalId,
        amountCents: 50000,
        date: DateTime(2026, 1, 10),
        note: 'Quincena',
      );
      final withdrawalId = await a.repo.addSavingsContribution(
        goalId: goalId,
        amountCents: -10000,
        date: DateTime(2026, 1, 11),
        note: 'Emergencia',
      );
      final exportA = await a.repo.exportAll();

      final b = await createDevice(name: 'Dispositivo B');
      await linkProfile(a, b);
      await clearSeededData(b);
      final report = await b.repo.importMerge(exportA);
      expect(report.errors, isEmpty);
      expect(report.inserted, greaterThan(0));

      var goals = (await b.repo.listSavingsGoals(includeInactive: true)).items;
      expect(goals.length, 1);
      var goal = goals.single;
      expect(goal.name, 'Viaje');
      expect(goal.notes, 'Pasajes y hotel');
      expect(goal.targetCents, 100000);
      expect(goal.currentCents, 40000);
      expect(goal.bankName, 'Efectivo');
      expect(goal.deadline, DateTime(2026, 12, 31));
      expect(goal.isActive, isTrue);
      var contributions = await b.repo.listSavingsContributions(goal.id);
      expect(contributions.map((c) => c.amountCents), [-10000, 50000]);
      expect(contributions.map((c) => c.note), ['Emergencia', 'Quincena']);

      // Reimportar el mismo archivo no duplica metas ni aportes.
      final second = await b.repo.importMerge(exportA);
      expect(second.errors, isEmpty);
      expect(second.inserted, 0);
      expect(second.updated, 0);
      expect(
        ((await b.repo.listSavingsGoals(includeInactive: true)).items).length,
        1,
      );
      contributions = await b.repo.listSavingsContributions(
        ((await b.repo.listSavingsGoals()).items).single.id,
      );
      expect(contributions.length, 2);

      // LWW: en A se renombra/edita la meta y se borra un aporte con fechas
      // más recientes; B debe actualizar ambos.
      await a.repo.updateSavingsGoal(
        goalId,
        name: 'Viaje largo',
        clearNotes: true,
        targetCents: 90000,
        clearBankId: true,
        clearDeadline: true,
      );
      await a.repo.deleteSavingsContribution(withdrawalId);
      final future = DateTime.now().add(const Duration(minutes: 1));
      await (a.db.update(a.db.savingsGoals)..where((g) => g.id.equals(goalId)))
          .write(SavingsGoalsCompanion(updatedAt: Value(future)));
      await (a.db.update(a.db.savingsContributions)
            ..where((c) => c.id.equals(withdrawalId)))
          .write(SavingsContributionsCompanion(updatedAt: Value(future)));
      final exportA2 = await a.repo.exportAll();

      final updateReport = await b.repo.importMerge(exportA2);
      expect(updateReport.errors, isEmpty);
      expect(updateReport.inserted, 0);
      expect(updateReport.updated, 2);

      goals = (await b.repo.listSavingsGoals(includeInactive: true)).items;
      expect(goals.length, 1);
      goal = goals.single;
      expect(goal.name, 'Viaje largo');
      expect(goal.notes, isNull);
      expect(goal.targetCents, 90000);
      expect(goal.bankId, isNull);
      expect(goal.bankName, isNull);
      expect(goal.deadline, isNull);
      expect(goal.currentCents, 50000);
      contributions = await b.repo.listSavingsContributions(goal.id);
      expect(contributions.map((c) => c.amountCents), [50000]);
      expect(contributions.single.note, 'Quincena');

      final repeat = await b.repo.importMerge(exportA2);
      expect(repeat.errors, isEmpty);
      expect(repeat.inserted, 0);
      expect(repeat.updated, 0);
    },
  );

  test(
    'compatibilidad: archivo sin savingsGoals/savingsContributions',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      await a.repo.createProduct(name: 'Café', priceCents: 1000);
      final payload =
          jsonDecode(await a.repo.exportAll()) as Map<String, dynamic>;
      payload.remove('savingsGoals');
      payload.remove('savingsContributions');

      final b = await createDevice(name: 'Dispositivo B');
      await linkProfile(a, b);
      await clearSeededData(b);
      final report = await b.repo.importMerge(jsonEncode(payload));
      expect(report.errors, isEmpty);
      expect(
        (await b.repo.listSavingsGoals(includeInactive: true)).items,
        isEmpty,
      );
      expect(((await b.repo.listProducts()).items).single.name, 'Café');
    },
  );
}

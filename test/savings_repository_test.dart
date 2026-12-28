import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FinancesRepository repo;
  late int profileId;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> setupRepo() async {
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'Ahorrador', pin: '123456');
    profileId = created.profileId;
    await ctrl.unlockWithPin(profileId: profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
  }

  test('schema v14 crea tablas e índices de metas de ahorro', () async {
    await setupRepo();
    expect(db.schemaVersion, 18);
    final tables = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name IN ('savings_goals', 'savings_contributions')",
        )
        .get();
    expect(tables.map((r) => r.read<String>('name')), {
      'savings_goals',
      'savings_contributions',
    });
    final indexes = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name IN ('idx_goals_uuid', 'idx_contrib_uuid', "
          "'idx_goals_profile', 'idx_goals_profile_active', "
          "'idx_contrib_goal_date', 'idx_contrib_goal_deleted')",
        )
        .get();
    expect(indexes.map((r) => r.read<String>('name')), {
      'idx_goals_uuid',
      'idx_contrib_uuid',
      'idx_goals_profile',
      'idx_goals_profile_active',
      'idx_contrib_goal_date',
      'idx_contrib_goal_deleted',
    });
  });

  test(
    'crear meta cifra nombre/notas, calcula aportes/retiros y progreso',
    () async {
      await setupRepo();
      final bank = (await repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final deadline = DateTime(2027, 1, 15);
      final goalId = await repo.createSavingsGoal(
        name: 'Viaje a la playa',
        notes: 'Pasaje y hospedaje',
        targetCents: 100000,
        bankId: bank.id,
        deadline: deadline,
      );

      final rawGoal = await (db.select(
        db.savingsGoals,
      )..where((g) => g.id.equals(goalId))).getSingle();
      expect(rawGoal.uuid, isNotEmpty);
      expect(rawGoal.profileId, profileId);
      expect(
        utf8.decode(rawGoal.encryptedName, allowMalformed: true),
        isNot(contains('Viaje')),
      );
      expect(
        utf8.decode(rawGoal.encryptedNotes!, allowMalformed: true),
        isNot(contains('Pasaje')),
      );

      var goal = await repo.getSavingsGoal(goalId);
      expect(goal, isNotNull);
      expect(goal!.name, 'Viaje a la playa');
      expect(goal.notes, 'Pasaje y hospedaje');
      expect(goal.targetCents, 100000);
      expect(goal.currentCents, 0);
      expect(goal.bankId, bank.id);
      expect(goal.bankName, 'Efectivo');
      expect(goal.deadline, deadline);
      expect(goal.isActive, isTrue);
      expect(goal.remainingCents, 100000);
      expect(goal.progress, 0);
      expect(goal.isCompleted, isFalse);
      expect(goal.daysRemaining, isNotNull);

      await repo.addSavingsContribution(
        goalId: goalId,
        amountCents: 60000,
        date: DateTime(2026, 1, 10),
        note: 'Quincena',
      );
      await repo.addSavingsContribution(
        goalId: goalId,
        amountCents: -10000,
        date: DateTime(2026, 1, 11),
        note: 'Emergencia',
      );
      final contributionId = await repo.addSavingsContribution(
        goalId: goalId,
        amountCents: 50000,
        date: DateTime(2026, 1, 12),
      );

      goal = await repo.getSavingsGoal(goalId);
      expect(goal!.currentCents, 100000);
      expect(goal.remainingCents, 0);
      expect(goal.progress, 1.0);
      expect(goal.isCompleted, isTrue);

      final contributions = await repo.listSavingsContributions(goalId);
      expect(contributions.map((c) => c.amountCents), [50000, -10000, 60000]);
      expect(contributions[0].note, isNull);
      expect(contributions[1].note, 'Emergencia');
      expect(contributions[2].note, 'Quincena');
      expect(
        utf8.decode(
          (await (db.select(
                    db.savingsContributions,
                  )..where((c) => c.id.equals(contributionId))).getSingle())
                  .encryptedNote ??
              const [],
          allowMalformed: true,
        ),
        isEmpty,
      );

      await repo.addSavingsContribution(goalId: goalId, amountCents: 20000);
      goal = await repo.getSavingsGoal(goalId);
      expect(goal!.currentCents, 120000);
      expect(goal.remainingCents, -20000);
      expect(goal.progress, 1.0);

      await repo.deleteSavingsContribution(contributionId);
      final deletedContribution = await (db.select(
        db.savingsContributions,
      )..where((c) => c.id.equals(contributionId))).getSingle();
      expect(deletedContribution.deletedAt, isNotNull);
      expect((await repo.listSavingsContributions(goalId)).length, 3);
      goal = await repo.getSavingsGoal(goalId);
      expect(goal!.currentCents, 70000);
      expect(goal.isCompleted, isFalse);
    },
  );

  test(
    'actualizar, desactivar y borrar meta con soft-delete y validaciones',
    () async {
      await setupRepo();
      final goalId = await repo.createSavingsGoal(
        name: 'Fondo',
        notes: 'Notas',
        targetCents: 50000,
        deadline: DateTime(2026, 12, 31),
      );

      await repo.updateSavingsGoal(
        goalId,
        name: 'Fondo de emergencia',
        clearNotes: true,
        targetCents: 80000,
        clearDeadline: true,
      );
      var goal = await repo.getSavingsGoal(goalId);
      expect(goal!.name, 'Fondo de emergencia');
      expect(goal.notes, isNull);
      expect(goal.targetCents, 80000);
      expect(goal.deadline, isNull);

      await repo.setSavingsGoalActive(goalId, false);
      expect((await repo.listSavingsGoals()).items, isEmpty);
      final all = (await repo.listSavingsGoals(includeInactive: true)).items;
      expect(all.single.isActive, isFalse);

      await repo.deleteSavingsGoal(goalId);
      expect(
        (await repo.listSavingsGoals(includeInactive: true)).items,
        isEmpty,
      );
      final raw = await (db.select(
        db.savingsGoals,
      )..where((g) => g.id.equals(goalId))).getSingle();
      expect(raw.deletedAt, isNotNull);

      await expectLater(
        repo.createSavingsGoal(name: '  ', targetCents: 100),
        throwsA(isA<ProfileException>()),
      );
      await expectLater(
        repo.createSavingsGoal(name: 'Cero', targetCents: 0),
        throwsA(isA<ProfileException>()),
      );
      await expectLater(
        repo.createSavingsGoal(
          name: 'Banco malo',
          targetCents: 100,
          bankId: 999999,
        ),
        throwsA(isA<ProfileException>()),
      );
      final secondId = await repo.createSavingsGoal(
        name: 'Otra',
        targetCents: 100,
      );
      await expectLater(
        repo.addSavingsContribution(goalId: secondId, amountCents: 0),
        throwsA(isA<ProfileException>()),
      );
      await expectLater(
        repo.addSavingsContribution(goalId: 999999, amountCents: 100),
        throwsA(isA<ProfileException>()),
      );
      await expectLater(
        repo.deleteSavingsContribution(999999),
        throwsA(isA<ProfileException>()),
      );
    },
  );

  test('migración v12 -> v13 crea tablas e índices y conserva datos', () async {
    final prevWarn = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = prevWarn,
    );

    final tempDir = Directory.systemTemp.createTempSync('arca_savings_v13_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final file = File('${tempDir.path}${Platform.pathSeparator}v12.sqlite');

    // Crea una base v13 y luego elimina las tablas de ahorro y baja la
    // versión a 12 para simular una base existente de la fase anterior.
    final previous = AppDatabase.forTesting(NativeDatabase(file));
    final dummy = Uint8List.fromList([1, 2, 3, 4]);
    final profileId = await previous.insertProfile(
      ProfilesCompanion.insert(
        name: 'Migrado',
        salt: dummy,
        pinHash: dummy,
        encryptedMasterKeyWithPin: dummy,
        recoverySalt: dummy,
        recoveryCodeHash: dummy,
        encryptedMasterKeyWithRecovery: dummy,
      ),
    );
    await previous.customStatement('DROP TABLE savings_contributions');
    await previous.customStatement('DROP TABLE savings_goals');
    await previous.customStatement('DROP INDEX IF EXISTS idx_goals_uuid');
    await previous.customStatement('DROP INDEX IF EXISTS idx_contrib_uuid');
    await previous.customStatement('DROP INDEX IF EXISTS idx_goals_profile');
    await previous.customStatement(
      'DROP INDEX IF EXISTS idx_goals_profile_active',
    );
    await previous.customStatement(
      'DROP INDEX IF EXISTS idx_contrib_goal_date',
    );
    await previous.customStatement(
      'DROP INDEX IF EXISTS idx_contrib_goal_deleted',
    );
    await previous.customStatement('PRAGMA user_version = 12');
    await previous.close();

    final migrated = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(migrated.close);
    final version = await migrated
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 18);

    final profile = await (migrated.select(
      migrated.profiles,
    )..where((p) => p.id.equals(profileId))).getSingleOrNull();
    expect(profile?.name, 'Migrado');

    final tables = await migrated
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name IN ('savings_goals', 'savings_contributions')",
        )
        .get();
    expect(tables.map((r) => r.read<String>('name')), {
      'savings_goals',
      'savings_contributions',
    });

    final indexes = await migrated
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name IN ('idx_goals_uuid', 'idx_contrib_uuid', "
          "'idx_goals_profile', 'idx_goals_profile_active', "
          "'idx_contrib_goal_date', 'idx_contrib_goal_deleted')",
        )
        .get();
    expect(indexes.map((r) => r.read<String>('name')), {
      'idx_goals_uuid',
      'idx_contrib_uuid',
      'idx_goals_profile',
      'idx_goals_profile_active',
      'idx_contrib_goal_date',
      'idx_contrib_goal_deleted',
    });

    final goalId = await migrated
        .into(migrated.savingsGoals)
        .insert(
          SavingsGoalsCompanion.insert(
            profileId: profileId,
            uuid: 'goal-migrado-uuid',
            encryptedName: dummy,
            targetCents: 1000,
          ),
        );
    final contributionId = await migrated
        .into(migrated.savingsContributions)
        .insert(
          SavingsContributionsCompanion.insert(
            profileId: profileId,
            uuid: 'contrib-migrada-uuid',
            goalId: goalId,
            amountCents: 500,
            date: DateTime(2026, 1, 1),
          ),
        );
    expect(contributionId, greaterThan(0));
  });
}

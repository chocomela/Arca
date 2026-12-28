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
    final created = await ctrl.createProfile(name: 'Deudor', pin: '123456');
    profileId = created.profileId;
    await ctrl.unlockWithPin(profileId: profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
  }

  test('schema v14 crea tablas e índices de deudas y pagos', () async {
    await setupRepo();
    expect(db.schemaVersion, 18);
    final tables = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name IN ('debts', 'debt_payments')",
        )
        .get();
    expect(tables.map((r) => r.read<String>('name')), {
      'debts',
      'debt_payments',
    });
    final indexes = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name IN ('idx_debts_uuid', 'idx_debt_payments_uuid', "
          "'idx_debts_profile', 'idx_debts_profile_dir', "
          "'idx_debt_payments_debt_date', "
          "'idx_debt_payments_profile_deleted')",
        )
        .get();
    expect(indexes.map((r) => r.read<String>('name')), {
      'idx_debts_uuid',
      'idx_debt_payments_uuid',
      'idx_debts_profile',
      'idx_debts_profile_dir',
      'idx_debt_payments_debt_date',
      'idx_debt_payments_profile_deleted',
    });
  });

  test('crear deuda cifra contraparte/notas, calcula pagos, progreso y soft-delete', () async {
    await setupRepo();
    final now = DateTime.now();
    final pastDue = now.subtract(const Duration(days: 10));
    final futureDue = now.add(const Duration(days: 10));

    final oweId = await repo.createDebt(
      counterparty: 'Juan Pérez',
      notes: 'Préstamo personal',
      direction: 'i_owe',
      principalCents: 100000,
      date: DateTime(2026, 1, 1),
      dueDate: pastDue,
    );
    final owedId = await repo.createDebt(
      counterparty: 'Ana Gómez',
      direction: 'owed_to_me',
      principalCents: 50000,
      date: DateTime(2026, 1, 2),
      dueDate: futureDue,
    );

    final rawDebt = await (db.select(
      db.debts,
    )..where((d) => d.id.equals(oweId))).getSingle();
    expect(rawDebt.uuid, isNotEmpty);
    expect(rawDebt.profileId, profileId);
    expect(rawDebt.direction, 'i_owe');
    expect(rawDebt.principalCents, 100000);
    expect(rawDebt.deletedAt, isNull);
    expect(
      utf8.decode(rawDebt.encryptedCounterparty, allowMalformed: true),
      isNot(contains('Juan')),
    );
    expect(
      utf8.decode(rawDebt.encryptedNotes!, allowMalformed: true),
      isNot(contains('Préstamo')),
    );

    var owe = await repo.getDebt(oweId);
    expect(owe, isNotNull);
    expect(owe!.counterparty, 'Juan Pérez');
    expect(owe.notes, 'Préstamo personal');
    expect(owe.direction, 'i_owe');
    expect(owe.principalCents, 100000);
    expect(owe.totalPaidCents, 0);
    expect(owe.remainingCents, 100000);
    expect(owe.progress, 0);
    expect(owe.isFullyPaid, isFalse);
    expect(owe.isOverdue, isTrue);
    expect(owe.daysRemaining, isNotNull);
    expect(owe.daysRemaining!, lessThan(0));

    var owed = await repo.getDebt(owedId);
    expect(owed!.counterparty, 'Ana Gómez');
    expect(owed.notes, isNull);
    expect(owed.direction, 'owed_to_me');
    expect(owed.isOverdue, isFalse);
    expect(owed.daysRemaining, isNotNull);
    expect(owed.daysRemaining!, greaterThanOrEqualTo(9));

    var all = (await repo.listDebts()).items;
    expect(all.map((d) => d.counterparty).toSet(), {'Juan Pérez', 'Ana Gómez'});
    expect(((await repo.listDebts(direction: 'i_owe')).items).single.id, oweId);
    expect(
      ((await repo.listDebts(direction: 'owed_to_me')).items).single.id,
      owedId,
    );

    await repo.addDebtPayment(
      debtId: oweId,
      amountCents: 30000,
      date: DateTime(2026, 1, 10),
      note: 'Cuota 1',
    );
    await repo.addDebtPayment(
      debtId: oweId,
      amountCents: 20000,
      date: DateTime(2026, 1, 11),
    );
    await repo.addDebtPayment(
      debtId: oweId,
      amountCents: 25000,
      date: DateTime(2026, 1, 12),
      note: 'Abono extra',
    );
    final lastPaymentId = await repo.addDebtPayment(
      debtId: oweId,
      amountCents: 30000,
      date: DateTime(2026, 1, 12),
      note: 'Cancelación',
    );

    final rawPayment = await (db.select(
      db.debtPayments,
    )..where((p) => p.id.equals(lastPaymentId))).getSingle();
    expect(rawPayment.uuid, isNotEmpty);
    expect(rawPayment.transactionId, isNull);
    expect(
      utf8.decode(rawPayment.encryptedNote!, allowMalformed: true),
      isNot(contains('Cancelación')),
    );

    owe = await repo.getDebt(oweId);
    expect(owe!.totalPaidCents, 105000);
    expect(owe.remainingCents, -5000);
    expect(owe.progress, 1.0);
    expect(owe.isFullyPaid, isTrue);
    expect(owe.isOverdue, isFalse);

    var payments = await repo.listDebtPayments(oweId);
    expect(payments.map((p) => p.amountCents), [30000, 25000, 20000, 30000]);
    expect(payments.map((p) => p.note), [
      'Cancelación',
      'Abono extra',
      null,
      'Cuota 1',
    ]);

    await repo.deleteDebtPayment(lastPaymentId);
    final deletedPayment = await (db.select(
      db.debtPayments,
    )..where((p) => p.id.equals(lastPaymentId))).getSingle();
    expect(deletedPayment.deletedAt, isNotNull);
    payments = await repo.listDebtPayments(oweId);
    expect(payments.length, 3);
    owe = await repo.getDebt(oweId);
    expect(owe!.totalPaidCents, 75000);
    expect(owe.remainingCents, 25000);
    expect(owe.progress, 0.75);
    expect(owe.isFullyPaid, isFalse);
    expect(owe.isOverdue, isTrue);

    await repo.deleteDebt(oweId);
    expect(await repo.getDebt(oweId), isNull);
    all = (await repo.listDebts(includeInactive: true)).items;
    expect(all.map((d) => d.id), [owedId]);
    final rawDeleted = await (db.select(
      db.debts,
    )..where((d) => d.id.equals(oweId))).getSingle();
    expect(rawDeleted.deletedAt, isNotNull);
    // Los pagos no se eliminan en cascada al borrar la deuda.
    await expectLater(
      repo.listDebtPayments(oweId),
      throwsA(isA<ProfileException>()),
    );
  });

  test('actualizar, desactivar y borrar deuda con validaciones', () async {
    await setupRepo();
    final debtId = await repo.createDebt(
      counterparty: 'Banco',
      notes: 'Inicial',
      direction: 'i_owe',
      principalCents: 20000,
      date: DateTime(2026, 1, 5),
      dueDate: DateTime(2027, 1, 5),
    );

    await repo.updateDebt(
      debtId,
      counterparty: 'Banco XYZ',
      notes: 'Nota actualizada',
      direction: 'owed_to_me',
      principalCents: 30000,
      date: DateTime(2026, 2, 1),
      clearDueDate: true,
    );
    var debt = await repo.getDebt(debtId);
    expect(debt!.counterparty, 'Banco XYZ');
    expect(debt.notes, 'Nota actualizada');
    expect(debt.direction, 'owed_to_me');
    expect(debt.principalCents, 30000);
    expect(debt.date, DateTime(2026, 2, 1));
    expect(debt.dueDate, isNull);

    final newDue = DateTime(2027, 3, 15);
    await repo.updateDebt(debtId, clearNotes: true, dueDate: newDue);
    debt = await repo.getDebt(debtId);
    expect(debt!.notes, isNull);
    expect(debt.dueDate, newDue);

    await repo.setDebtActive(debtId, false);
    expect((await repo.listDebts()).items, isEmpty);
    final all = (await repo.listDebts(includeInactive: true)).items;
    expect(all.single.isActive, isFalse);
    await repo.setDebtActive(debtId, true);
    expect(((await repo.listDebts()).items).single.isActive, isTrue);

    final bank = (await repo.listBanks()).firstWhere(
      (b) => b.name == 'Efectivo',
    );
    final tx = await repo.createTransaction(
      direction: 'income',
      bankId: bank.id,
      amountCents: 15000,
      date: DateTime(2026, 2, 2),
      description: 'Cobro parcial',
    );
    await repo.addDebtPayment(
      debtId: debtId,
      amountCents: 15000,
      date: DateTime(2026, 2, 2),
      transactionId: tx.id,
    );
    final payments = await repo.listDebtPayments(debtId);
    expect(payments.single.transactionId, tx.id);

    await repo.deleteDebt(debtId);
    expect(await repo.getDebt(debtId), isNull);
    expect((await repo.listDebts(includeInactive: true)).items, isEmpty);

    await expectLater(
      repo.createDebt(
        counterparty: '   ',
        direction: 'i_owe',
        principalCents: 100,
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.createDebt(
        counterparty: 'Cero',
        direction: 'i_owe',
        principalCents: 0,
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.createDebt(
        counterparty: 'Negativo',
        direction: 'i_owe',
        principalCents: -100,
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.createDebt(
        counterparty: 'Dirección',
        direction: 'otra',
        principalCents: 100,
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.listDebts(direction: 'otra'),
      throwsA(isA<ProfileException>()),
    );

    final tempId = await repo.createDebt(
      counterparty: 'Temporal',
      direction: 'owed_to_me',
      principalCents: 5000,
    );
    final temp = await repo.getDebt(tempId);
    expect(temp!.date, isNotNull);
    expect(temp.dueDate, isNull);

    await expectLater(
      repo.updateDebt(999999, counterparty: 'Nadie'),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.updateDebt(tempId, counterparty: '  '),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.updateDebt(tempId, direction: 'otra'),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.updateDebt(tempId, principalCents: 0),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.setDebtActive(999999, false),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.deleteDebt(999999),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.listDebtPayments(999999),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.addDebtPayment(debtId: 999999, amountCents: 100),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.addDebtPayment(debtId: tempId, amountCents: 0),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.addDebtPayment(debtId: tempId, amountCents: -50),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.addDebtPayment(
        debtId: tempId,
        amountCents: 100,
        transactionId: 999999,
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.deleteDebtPayment(999999),
      throwsA(isA<ProfileException>()),
    );

    // Un movimiento soft-deleted no puede vincularse a un pago nuevo.
    await repo.deleteTransaction(tx.id);
    await expectLater(
      repo.addDebtPayment(
        debtId: tempId,
        amountCents: 100,
        transactionId: tx.id,
      ),
      throwsA(isA<ProfileException>()),
    );
  });

  test('migración v13 -> v14 crea tablas e índices y conserva datos', () async {
    final prevWarn = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = prevWarn,
    );

    final tempDir = Directory.systemTemp.createTempSync('arca_debts_v14_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final file = File('${tempDir.path}${Platform.pathSeparator}v13.sqlite');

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
    final goalId = await previous
        .into(previous.savingsGoals)
        .insert(
          SavingsGoalsCompanion.insert(
            profileId: profileId,
            uuid: 'goal-migrada',
            encryptedName: dummy,
            targetCents: 1000,
          ),
        );
    expect(goalId, greaterThan(0));

    await previous.customStatement('DROP TABLE debt_payments');
    await previous.customStatement('DROP TABLE debts');
    for (final index in [
      'idx_debts_uuid',
      'idx_debt_payments_uuid',
      'idx_debts_profile',
      'idx_debts_profile_dir',
      'idx_debt_payments_debt_date',
      'idx_debt_payments_profile_deleted',
    ]) {
      await previous.customStatement('DROP INDEX IF EXISTS $index');
    }
    await previous.customStatement('PRAGMA user_version = 13');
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
    final goal = await (migrated.select(
      migrated.savingsGoals,
    )..where((g) => g.id.equals(goalId))).getSingleOrNull();
    expect(goal?.uuid, 'goal-migrada');

    final tables = await migrated
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name IN ('debts', 'debt_payments')",
        )
        .get();
    expect(tables.map((r) => r.read<String>('name')), {
      'debts',
      'debt_payments',
    });

    final indexes = await migrated
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name IN ('idx_debts_uuid', 'idx_debt_payments_uuid', "
          "'idx_debts_profile', 'idx_debts_profile_dir', "
          "'idx_debt_payments_debt_date', "
          "'idx_debt_payments_profile_deleted')",
        )
        .get();
    expect(indexes.map((r) => r.read<String>('name')), {
      'idx_debts_uuid',
      'idx_debt_payments_uuid',
      'idx_debts_profile',
      'idx_debts_profile_dir',
      'idx_debt_payments_debt_date',
      'idx_debt_payments_profile_deleted',
    });

    final debtId = await migrated
        .into(migrated.debts)
        .insert(
          DebtsCompanion.insert(
            profileId: profileId,
            uuid: 'debt-migrada-uuid',
            encryptedCounterparty: dummy,
            direction: 'i_owe',
            principalCents: 1000,
            date: DateTime(2026, 1, 1),
          ),
        );
    final paymentId = await migrated
        .into(migrated.debtPayments)
        .insert(
          DebtPaymentsCompanion.insert(
            profileId: profileId,
            uuid: 'payment-migrado-uuid',
            debtId: debtId,
            amountCents: 500,
            date: DateTime(2026, 1, 2),
          ),
        );
    expect(paymentId, greaterThan(0));
  });
}

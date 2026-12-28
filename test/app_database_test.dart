import 'package:arca/core/database/app_database.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> createDummyProfile({
    String name = 'Tester',
    int? antBudgetCents,
  }) {
    final dummy = Uint8List.fromList([1, 2, 3, 4]);
    return db.insertProfile(
      ProfilesCompanion.insert(
        name: name,
        salt: dummy,
        pinHash: dummy,
        encryptedMasterKeyWithPin: dummy,
        recoverySalt: dummy,
        recoveryCodeHash: dummy,
        encryptedMasterKeyWithRecovery: dummy,
        monthlyAntBudgetCents: Value(antBudgetCents),
      ),
    );
  }

  test(
    'ingresos pendientes, registro y bloqueo de duplicado por período',
    () async {
      final profileId = await createDummyProfile();
      final bankId = await db
          .into(db.banks)
          .insert(
            BanksCompanion.insert(
              profileId: profileId,
              encryptedName: Uint8List.fromList([1]),
              currency: const Value('USD'),
            ),
          );
      final itemId = await db
          .into(db.scheduledItems)
          .insert(
            ScheduledItemsCompanion.insert(
              profileId: profileId,
              kind: 'income',
              bankId: Value(bankId),
              encryptedName: Uint8List.fromList([2]),
              amountCents: 100000,
              dayOfMonth: const Value(15),
            ),
          );

      final pendingBefore = await db.pendingIncomes(profileId, '2026-12');
      expect(pendingBefore.map((e) => e.id), [itemId]);

      await db.markIncomeReceived(
        item: pendingBefore.single,
        receivedDate: DateTime(2026, 12, 15),
        periodKey: '2026-12',
      );

      final pendingAfter = await db.pendingIncomes(profileId, '2026-12');
      expect(pendingAfter, isEmpty);

      await expectLater(
        db.markIncomeReceived(
          item: pendingBefore.single,
          receivedDate: DateTime(2026, 12, 16),
          periodKey: '2026-12',
        ),
        throwsStateError,
      );
    },
  );

  test(
    'cuotas pendientes y edición de cuota huérfana tras borrar compra',
    () async {
      final profileId = await createDummyProfile();
      final purchaseId = await db
          .into(db.scheduledItems)
          .insert(
            ScheduledItemsCompanion.insert(
              profileId: profileId,
              kind: 'installment',
              encryptedName: Uint8List.fromList([3]),
              amountCents: 5000,
              totalInstallments: const Value(3),
            ),
          );
      final purchase = await (db.select(
        db.scheduledItems,
      )..where((t) => t.id.equals(purchaseId))).getSingle();

      await db.payInstallment(
        purchase: purchase,
        number: 2,
        date: DateTime(2026, 12, 10),
      );

      expect(await db.pendingInstallments(purchase), 2);
      expect(await db.pendingInstallmentNumbers(purchase), [1, 3]);

      // Eliminar la compra deja la cuota huérfana (scheduled_item_id = NULL).
      await (db.delete(
        db.scheduledItems,
      )..where((t) => t.id.equals(purchaseId))).go();

      final tx = (await db.history(profileId)).single;
      expect(tx.scheduledItemId, isNull);
      expect(tx.installmentNumber, 2);

      // BUG-07 corregido: debe permitir editar el monto de la cuota huérfana.
      await (db.update(db.transactions)..where((t) => t.id.equals(tx.id)))
          .write(const TransactionsCompanion(amountCents: Value(5500)));
      final updated = (await db.history(profileId)).single;
      expect(updated.amountCents, 5500);
    },
  );

  test('proyección, saldos y gastos por categoría separan monedas', () async {
    final profileId = await createDummyProfile(antBudgetCents: 2000);
    final usdBank = await db
        .into(db.banks)
        .insert(
          BanksCompanion.insert(
            profileId: profileId,
            encryptedName: Uint8List.fromList([1]),
            currency: const Value('USD'),
            initialBalanceCents: const Value(10000),
          ),
        );
    final eurBank = await db
        .into(db.banks)
        .insert(
          BanksCompanion.insert(
            profileId: profileId,
            encryptedName: Uint8List.fromList([2]),
            currency: const Value('EUR'),
            initialBalanceCents: const Value(5000),
          ),
        );

    await db
        .into(db.scheduledItems)
        .insert(
          ScheduledItemsCompanion.insert(
            profileId: profileId,
            kind: 'income',
            bankId: Value(usdBank),
            encryptedName: Uint8List.fromList([3]),
            amountCents: 8000,
            dayOfMonth: const Value(1),
          ),
        );
    await db
        .into(db.scheduledItems)
        .insert(
          ScheduledItemsCompanion.insert(
            profileId: profileId,
            kind: 'fixed_expense',
            bankId: Value(eurBank),
            encryptedName: Uint8List.fromList([4]),
            amountCents: 2000,
            dayOfMonth: const Value(5),
          ),
        );

    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            profileId: profileId,
            bankId: Value(usdBank),
            direction: 'expense',
            isAntExpense: const Value(true),
            amountCents: 500,
            date: DateTime(2026, 12, 5),
          ),
        );
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            profileId: profileId,
            bankId: Value(eurBank),
            direction: 'expense',
            isAntExpense: const Value(true),
            amountCents: 300,
            date: DateTime(2026, 12, 6),
          ),
        );

    final projected = await db.projectedRemainingByCurrency(profileId);
    expect(projected, [
      (currency: 'EUR', remainingCents: -2000),
      (currency: 'USD', remainingCents: 8000),
    ]);

    final balances = await db.balancesByBank(profileId);
    expect(balances, [
      (bankId: usdBank, balance: 9500),
      (bankId: eurBank, balance: 4700),
    ]);

    final expenses = await db.expenseByCategory(
      profileId,
      DateTime(2026, 12, 1),
      DateTime(2027, 1, 1),
    );
    expect(expenses, [
      (categoryId: null, currency: 'EUR', total: 300),
      (categoryId: null, currency: 'USD', total: 500),
    ]);

    final antByCurrency = await db.antProgressByCurrency(
      profileId,
      DateTime(2026, 12, 1),
    );
    expect(antByCurrency.length, 2);
    await expectLater(
      db.antProgress(profileId, DateTime(2026, 12, 1)),
      throwsStateError,
    );
  });

  test(
    'migración v4 -> v5 agrega columnas, tabla templates e índices',
    () async {
      final prevWarn = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = prevWarn,
      );

      final executor = NativeDatabase.memory(
        setup: (rawDb) {
          // Simula una base de datos en versión 4 antes de la migración a v5.
          rawDb.execute('PRAGMA user_version = 4;');
          rawDb.execute('''
          CREATE TABLE profiles (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            encrypted_recovery_code BLOB NULL,
            salt BLOB NOT NULL,
            pin_hash BLOB NOT NULL,
            encrypted_master_key_with_pin BLOB NOT NULL,
            recovery_salt BLOB NOT NULL,
            recovery_code_hash BLOB NOT NULL,
            encrypted_master_key_with_recovery BLOB NOT NULL,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
            last_used_at INTEGER NULL,
            is_active INTEGER NOT NULL DEFAULT 0,
            monthly_ant_budget_cents INTEGER NULL
          );
          CREATE TABLE banks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            encrypted_name BLOB NOT NULL,
            currency TEXT NOT NULL DEFAULT 'USD',
            initial_balance_cents INTEGER NOT NULL DEFAULT 0,
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
          );
          CREATE TABLE categories (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            encrypted_name BLOB NOT NULL,
            direction TEXT NOT NULL,
            color_hex TEXT NULL,
            icon_name TEXT NULL
          );
          CREATE TABLE scheduled_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            kind TEXT NOT NULL,
            bank_id INTEGER NULL REFERENCES banks(id) ON DELETE SET NULL,
            category_id INTEGER NULL REFERENCES categories(id) ON DELETE SET NULL,
            encrypted_name BLOB NOT NULL,
            amount_cents INTEGER NOT NULL,
            day_of_month INTEGER NULL,
            is_active INTEGER NOT NULL DEFAULT 1,
            total_installments INTEGER NULL,
            start_date INTEGER NULL,
            card_last4 TEXT NULL,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
          );
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            bank_id INTEGER NULL REFERENCES banks(id) ON DELETE SET NULL,
            category_id INTEGER NULL REFERENCES categories(id) ON DELETE SET NULL,
            scheduled_item_id INTEGER NULL REFERENCES scheduled_items(id) ON DELETE SET NULL,
            direction TEXT NOT NULL,
            is_ant_expense INTEGER NOT NULL DEFAULT 0,
            amount_cents INTEGER NOT NULL,
            date INTEGER NOT NULL,
            period_key TEXT NULL,
            installment_number INTEGER NULL,
            encrypted_description BLOB NULL,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
          );
        ''');
        },
      );

      final migratedDb = AppDatabase.forTesting(executor);
      addTearDown(migratedDb.close);

      final profileId = await createDummyProfileOn(migratedDb);
      final catId = await migratedDb
          .into(migratedDb.categories)
          .insert(
            CategoriesCompanion.insert(
              profileId: profileId,
              encryptedName: Uint8List.fromList([1]),
              direction: 'expense',
              monthlyBudgetCents: const Value(5000),
            ),
          );
      final childId = await migratedDb
          .into(migratedDb.categories)
          .insert(
            CategoriesCompanion.insert(
              profileId: profileId,
              parentId: Value(catId),
              encryptedName: Uint8List.fromList([2]),
              direction: 'expense',
            ),
          );
      final tplId = await migratedDb
          .into(migratedDb.templates)
          .insert(
            TemplatesCompanion.insert(
              profileId: profileId,
              categoryId: Value(childId),
              direction: 'expense',
              encryptedName: Uint8List.fromList([3]),
            ),
          );
      expect(tplId, greaterThan(0));
    },
  );
}

Future<int> createDummyProfileOn(AppDatabase targetDb) {
  final dummy = Uint8List.fromList([1, 2, 3, 4]);
  return targetDb.insertProfile(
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
}

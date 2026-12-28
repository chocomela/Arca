import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/scheduled_controller.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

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

  Future<FinancesRepository> createAndUnlockRepo() async {
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'Tester', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    return container.read(financesRepositoryProvider)!;
  }

  test(
    'CRUD de programados, nombre cifrado, filtro por kind y activo',
    () async {
      final repo = await createAndUnlockRepo();
      final bank = (await repo.listBanks()).single;

      final id = await repo.createScheduledItem(
        kind: 'income',
        bankId: bank.id,
        name: 'Sueldo',
        amountCents: 50000,
        dayOfMonth: 1,
      );

      final items = await repo.listScheduledItems();
      expect(items, hasLength(1));
      expect(items.single.name, 'Sueldo');
      expect(items.single.kind, 'income');
      expect(items.single.amountCents, 50000);
      expect(items.single.dayOfMonth, 1);
      expect(items.single.bankId, bank.id);
      expect(items.single.isActive, isTrue);
      expect(await repo.listScheduledItems(kind: 'fixed_expense'), isEmpty);

      final before = await repo.getScheduledItem(id);
      expect(before?.name, 'Sueldo');

      await repo.updateScheduledItem(
        id,
        name: 'Sueldo nuevo',
        amountCents: 65000,
        dayOfMonth: 5,
      );
      final after = await repo.getScheduledItem(id);
      expect(after?.name, 'Sueldo nuevo');
      expect(after?.amountCents, 65000);
      expect(after?.dayOfMonth, 5);

      await repo.setScheduledItemActive(id, false);
      expect((await repo.getScheduledItem(id))?.isActive, isFalse);
      expect(await repo.pendingIncomes('2026-12'), isEmpty);

      await repo.setScheduledItemActive(id, true);
      await repo.deleteScheduledItem(id);
      expect(await repo.getScheduledItem(id), isNull);
      expect(await repo.listScheduledItems(), isEmpty);
    },
  );

  test(
    'ingreso y gasto fijo pendientes: marcar crea tx y bloquea duplicado',
    () async {
      final repo = await createAndUnlockRepo();
      final bank = (await repo.listBanks()).single;

      final incomeId = await repo.createScheduledItem(
        kind: 'income',
        bankId: bank.id,
        name: 'Sueldo',
        amountCents: 50000,
        dayOfMonth: 1,
      );
      final expenseId = await repo.createScheduledItem(
        kind: 'fixed_expense',
        bankId: bank.id,
        name: 'Internet',
        amountCents: 3000,
        dayOfMonth: 15,
      );

      final pendingIncomes = await repo.pendingIncomes('2026-12');
      expect(pendingIncomes.map((p) => p.name), ['Sueldo']);
      final pendingExpenses = await repo.pendingFixedExpenses('2026-12');
      expect(pendingExpenses.map((p) => p.name), ['Internet']);

      final now = DateTime(2026, 12, 1, 10);
      final tx = await repo.markScheduledDone(
        scheduledItemId: incomeId,
        date: now,
        periodKey: '2026-12',
      );
      expect(tx.direction, 'income');
      expect(tx.amountCents, 50000);
      expect(tx.scheduledItemId, incomeId);
      expect(tx.periodKey, '2026-12');
      expect(tx.description, 'Sueldo');
      expect(await repo.pendingIncomes('2026-12'), isEmpty);

      await expectLater(
        repo.markScheduledDone(
          scheduledItemId: incomeId,
          date: now,
          periodKey: '2026-12',
        ),
        throwsA(isA<ProfileException>()),
      );

      // Otro período sí se puede registrar.
      await repo.markScheduledDone(
        scheduledItemId: incomeId,
        date: DateTime(2027, 1, 1),
        periodKey: '2027-01',
      );

      final expenseTx = await repo.markScheduledDone(
        scheduledItemId: expenseId,
        date: DateTime(2026, 12, 15),
        periodKey: '2026-12',
        descriptionOverride: 'Internet fibra',
      );
      expect(expenseTx.direction, 'expense');
      expect(expenseTx.amountCents, 3000);
      expect(expenseTx.description, 'Internet fibra');
      expect(await repo.pendingFixedExpenses('2026-12'), isEmpty);

      await expectLater(
        repo.markScheduledDone(
          scheduledItemId: expenseId,
          date: DateTime(2026, 12, 15),
          periodKey: '2026-12',
        ),
        throwsA(isA<ProfileException>()),
      );
    },
  );

  test('cuotas: progreso, pagar cuota, duplicado y monto restante', () async {
    final repo = await createAndUnlockRepo();
    final bank = (await repo.listBanks()).single;
    final start = DateTime(2026, 12, 15);

    final id = await repo.createScheduledItem(
      kind: 'installment',
      bankId: bank.id,
      name: 'Nevera',
      amountCents: 5000,
      totalInstallments: 12,
      startDate: start,
      cardLast4: '1234',
    );

    var progress = await repo.installmentsPending();
    expect(progress, hasLength(1));
    expect(progress.single.name, 'Nevera');
    expect(progress.single.paidCount, 0);
    expect(progress.single.totalCount, 12);
    expect(progress.single.nextInstallmentNumber, 1);
    expect(progress.single.remainingCents, 60000);
    expect(progress.single.cardLast4, '1234');

    await expectLater(
      repo.markScheduledDone(
        scheduledItemId: id,
        date: DateTime(2026, 12, 15),
        periodKey: '2026-12',
      ),
      throwsA(isA<ProfileException>()),
    );

    final tx = await repo.payInstallment(
      scheduledItemId: id,
      installmentNumber: 1,
      date: DateTime(2026, 12, 15),
    );
    expect(tx.direction, 'expense');
    expect(tx.installmentNumber, 1);
    expect(tx.amountCents, 5000);

    progress = await repo.installmentsPending();
    expect(progress.single.paidCount, 1);
    expect(progress.single.nextInstallmentNumber, 2);
    expect(progress.single.remainingCents, 55000);

    await expectLater(
      repo.payInstallment(
        scheduledItemId: id,
        installmentNumber: 1,
        date: DateTime(2026, 12, 15),
      ),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.payInstallment(
        scheduledItemId: id,
        installmentNumber: 13,
        date: DateTime(2026, 12, 15),
      ),
      throwsA(isA<ProfileException>()),
    );

    // Desactivar la quita de cuotas activas sin borrarla.
    await repo.setScheduledItemActive(id, false);
    expect(await repo.installmentsPending(), isEmpty);
    await repo.setScheduledItemActive(id, true);
    expect(await repo.installmentsPending(), hasLength(1));
  });

  test(
    'omitir período crea tx de monto 0 con nota omitido y quita pendiente',
    () async {
      final repo = await createAndUnlockRepo();
      final bank = (await repo.listBanks()).single;

      final id = await repo.createScheduledItem(
        kind: 'fixed_expense',
        bankId: bank.id,
        name: 'Internet',
        amountCents: 3000,
        dayOfMonth: 15,
      );

      final skip = await repo.skipScheduledPeriod(
        scheduledItemId: id,
        periodKey: '2026-12',
        date: DateTime(2026, 12, 16),
      );
      expect(skip.amountCents, 0);
      expect(skip.note, 'omitido');
      expect(skip.description, 'Internet');
      expect(skip.periodKey, '2026-12');
      expect(skip.scheduledItemId, id);
      expect(await repo.pendingFixedExpenses('2026-12'), isEmpty);

      await expectLater(
        repo.markScheduledDone(
          scheduledItemId: id,
          date: DateTime(2026, 12, 16),
          periodKey: '2026-12',
        ),
        throwsA(isA<ProfileException>()),
      );
      await expectLater(
        repo.skipScheduledPeriod(scheduledItemId: id, periodKey: '2026-12'),
        throwsA(isA<ProfileException>()),
      );
    },
  );

  test(
    'overdueIds detecta pendientes con día anterior al día actual',
    () async {
      final repo = await createAndUnlockRepo();
      final bank = (await repo.listBanks()).single;

      final overdueId = await repo.createScheduledItem(
        kind: 'fixed_expense',
        bankId: bank.id,
        name: 'Internet',
        amountCents: 3000,
        dayOfMonth: 15,
      );
      final futureId = await repo.createScheduledItem(
        kind: 'fixed_expense',
        bankId: bank.id,
        name: 'Luz',
        amountCents: 4000,
        dayOfMonth: 25,
      );

      final overdue = await repo.overdueIds(DateTime(2026, 12, 20));
      expect(overdue, contains(overdueId));
      expect(overdue, isNot(contains(futureId)));

      // El mismo día no se considera vencido.
      final sameDay = await repo.overdueIds(DateTime(2026, 12, 15));
      expect(sameDay, isNot(contains(overdueId)));

      // Al registrarlo deja de estar vencido.
      await repo.markScheduledDone(
        scheduledItemId: overdueId,
        date: DateTime(2026, 12, 20),
        periodKey: '2026-12',
      );
      final afterPaid = await repo.overdueIds(DateTime(2026, 12, 20));
      expect(afterPaid, isNot(contains(overdueId)));
    },
  );

  test('controller expone estado, CRUD y refresca tras mutaciones', () async {
    final repo = await createAndUnlockRepo();
    final bank = (await repo.listBanks()).single;
    final ctrl = container.read(scheduledControllerProvider.notifier);
    await ctrl.refresh();

    final id = await ctrl.createScheduledItem(
      kind: 'income',
      bankId: bank.id,
      name: 'Sueldo',
      amountCents: 50000,
      dayOfMonth: 1,
    );

    var state = container.read(scheduledControllerProvider);
    expect(state.items.map((i) => i.name), ['Sueldo']);
    expect(state.pendingIncomes.map((p) => p.name), ['Sueldo']);

    final periodKey = state.periodKey;
    final tx = await ctrl.markDone(
      scheduledItemId: id,
      date: DateTime.now(),
      periodKey: periodKey,
    );
    expect(tx.amountCents, 50000);
    state = container.read(scheduledControllerProvider);
    expect(state.pendingIncomes, isEmpty);

    await ctrl.updateScheduledItem(id, name: 'Sueldo 2');
    state = container.read(scheduledControllerProvider);
    expect(state.items.single.name, 'Sueldo 2');

    await ctrl.setScheduledItemActive(id, false);
    expect(
      container.read(scheduledControllerProvider).items.single.isActive,
      isFalse,
    );

    await ctrl.deleteScheduledItem(id);
    expect(container.read(scheduledControllerProvider).items, isEmpty);
  });
}

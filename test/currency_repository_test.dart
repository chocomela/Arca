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
    'perfil inicia en VES y setPreferredCurrency persiste la moneda',
    () async {
      final repo = await createAndUnlockRepo();
      final profileId = repo.session.profileId!;

      final initial = await db.getProfileById(profileId);
      expect(initial!.preferredCurrency, 'VES');

      await repo.setPreferredCurrency('usd');
      final updated = await db.getProfileById(profileId);
      expect(updated!.preferredCurrency, 'USD');

      await container
          .read(profileControllerProvider.notifier)
          .refreshProfiles();
      expect(
        container
            .read(profileControllerProvider)
            .activeProfile
            ?.preferredCurrency,
        'USD',
      );

      await expectLater(
        repo.setPreferredCurrency('GBP'),
        throwsA(isA<ProfileException>()),
      );
    },
  );

  test('reconcileBank registra un ajuste auditable sin reescribir el saldo inicial', () async {
    final repo = await createAndUnlockRepo();
    final bank = (await repo.listBanks()).single;
    expect(bank.currentBalanceCents, 0);
    expect(bank.lastReconciliationDate, isNull);
    expect(bank.lastReconciliationBalanceCents, isNull);

    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      amountCents: 2500,
      date: DateTime(2026, 12, 4),
    );
    expect((await repo.listBanks()).single.currentBalanceCents, -2500);

    // QA-1 B5: la diferencia (+500) se registra como movimiento de ajuste,
    // no reescribiendo initial_balance_cents.
    final reconciled = await repo.reconcileBank(
      bankId: bank.id,
      realBalanceCents: -2000,
      date: DateTime(2026, 12, 15),
    );
    expect(reconciled.adjustmentCents, 500);
    expect(reconciled.transactionId, isNotNull);

    final listed = (await repo.listBanks()).single;
    expect(listed.initialBalanceCents, 0);
    expect(listed.currentBalanceCents, -2000);
    expect(listed.lastReconciliationDate, DateTime(2026, 12, 15));
    expect(listed.lastReconciliationBalanceCents, -2000);

    final adjustmentTx = (await repo.listTransactions()).firstWhere(
      (t) => t.id == reconciled.transactionId,
    );
    expect(adjustmentTx.direction, 'income');
    expect(adjustmentTx.amountCents, 500);
    expect(adjustmentTx.isAntExpense, isFalse);
    expect(adjustmentTx.periodKey, isNull);
    expect(adjustmentTx.scheduledItemId, isNull);
    expect(adjustmentTx.description, 'Ajuste de reconciliación');
    final categories = await repo.listCategories();
    expect(
      categories.firstWhere((c) => c.id == adjustmentTx.categoryId).name,
      'Ajuste de reconciliación',
    );

    // Reconciliar sin diferencia no crea transacción de ajuste.
    final noDiff = await repo.reconcileBank(
      bankId: bank.id,
      realBalanceCents: -2000,
      date: DateTime(2026, 12, 16),
    );
    expect(noDiff.adjustmentCents, 0);
    expect(noDiff.transactionId, isNull);

    // Deshacer el ajuste elimina el movimiento y revierte la reconciliación.
    await repo.undoReconciliation(
      bankId: bank.id,
      transactionId: reconciled.transactionId,
      previousReconciliationDate: null,
      previousReconciliationBalanceCents: null,
    );
    final afterUndo = (await repo.listBanks()).single;
    expect(afterUndo.currentBalanceCents, -2500);
    expect(afterUndo.lastReconciliationDate, isNull);
    expect(afterUndo.lastReconciliationBalanceCents, isNull);
    expect(
      (await repo.listTransactions()).any(
        (t) => t.id == reconciled.transactionId,
      ),
      isFalse,
    );

    // Los movimientos posteriores siguen afectando el saldo calculado.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      amountCents: 500,
      date: DateTime(2026, 12, 17),
    );
    expect((await repo.listBanks()).single.currentBalanceCents, -3000);

    await expectLater(
      repo.reconcileBank(bankId: 9999, realBalanceCents: 0),
      throwsA(isA<ProfileException>()),
    );
  });
}

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/charts_controller.dart';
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
    'loadAll carga todos los reportes sin error y loading pasa a false',
    () async {
      final repo = await createAndUnlockRepo();
      final bank = (await repo.listBanks()).single;
      final cats = await repo.listCategories(direction: 'expense');
      final comida = cats.firstWhere((c) => c.name == 'Comida');
      final sueldo = (await repo.listCategories(direction: 'income'))
          .firstWhere((c) => c.name == 'Sueldo');

      await repo.createTransaction(
        direction: 'income',
        bankId: bank.id,
        categoryId: sueldo.id,
        amountCents: 300000,
        date: DateTime(2026, 12, 1),
      );
      await repo.createTransaction(
        direction: 'expense',
        bankId: bank.id,
        categoryId: comida.id,
        amountCents: 12000,
        date: DateTime(2026, 12, 3),
      );
      await repo.createTransaction(
        direction: 'expense',
        bankId: bank.id,
        categoryId: comida.id,
        amountCents: 2000,
        date: DateTime(2026, 12, 4),
        isAntExpense: true,
      );

      final loadingHistory = <bool>[];
      final sub = container.listen<ChartsState>(
        chartsControllerProvider,
        (previous, next) => loadingHistory.add(next.loading),
        fireImmediately: true,
      );
      addTearDown(sub.close);

      await container
          .read(chartsControllerProvider.notifier)
          .loadAll(month: DateTime(2026, 12));

      final state = container.read(chartsControllerProvider);
      expect(state.loading, isFalse);
      expect(state.errorMessage, isNull);
      expect(state.currentMonth, DateTime(2026, 12));
      expect(
        state.expensesByCategory.fold<int>(
          0,
          (sum, row) => sum + row.totalCents,
        ),
        14000,
      );
      expect(
        state.antExpensesByCategory.fold<int>(
          0,
          (sum, row) => sum + row.totalCents,
        ),
        2000,
      );
      expect(state.incomeExpenseByMonth, hasLength(6));
      expect(
        state.incomeExpenseByMonth.any(
          (m) => m.monthKey == '2026-12' && m.incomeCents == 300000,
        ),
        isTrue,
      );
      expect(
        state.fixedVsVariable.variableCents + state.fixedVsVariable.fixedCents,
        greaterThan(0),
      );
      expect(state.monthComparison.currentCents, 14000);
      expect(state.projection.spentSoFarCents, 14000);

      // La carga pasó por loading=true y terminó en false.
      expect(loadingHistory, contains(true));
      expect(state.loading, isFalse);

      // refresh() también deja loading en false sin error.
      await container.read(chartsControllerProvider.notifier).refresh();
      final refreshed = container.read(chartsControllerProvider);
      expect(refreshed.loading, isFalse);
      expect(refreshed.errorMessage, isNull);
    },
  );
}

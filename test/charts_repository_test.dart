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

  test('expensesByCategory agrupa, ordena por total descendente y excluye ingresos y otros meses', () async {
    final repo = await createAndUnlockRepo();
    final bank = (await repo.listBanks()).single;
    final cats = await repo.listCategories(direction: 'expense');
    final comida = cats.firstWhere((c) => c.name == 'Comida');
    final transporte = cats.firstWhere((c) => c.name == 'Transporte');
    final sueldo = (await repo.listCategories(direction: 'income'))
        .firstWhere((c) => c.name == 'Sueldo');

    // Comida: 100 + 50 = 150; Transporte: 200; Sin categoría: 30.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 10000,
      date: DateTime(2026, 12, 3),
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 5000,
      date: DateTime(2026, 12, 20),
      isAntExpense: true,
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: transporte.id,
      amountCents: 20000,
      date: DateTime(2026, 12, 5),
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      amountCents: 3000,
      date: DateTime(2026, 12, 6),
    );
    // Ingreso y gasto de otro mes: no deben aparecer.
    await repo.createTransaction(
      direction: 'income',
      bankId: bank.id,
      categoryId: sueldo.id,
      amountCents: 99999,
      date: DateTime(2026, 12, 7),
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 7777,
      date: DateTime(2026, 11, 30),
    );

    final rows = await repo.expensesByCategory(
      DateTime(2026, 12, 1),
      DateTime(2027, 1, 1),
    );

    expect(rows, hasLength(3));
    expect(rows[0].categoryId, transporte.id);
    expect(rows[0].categoryName, 'Transporte');
    expect(rows[0].totalCents, 20000);
    expect(rows[1].categoryId, comida.id);
    expect(rows[1].categoryName, 'Comida');
    expect(rows[1].totalCents, 15000);
    expect(rows[2].categoryId, isNull);
    expect(rows[2].categoryName, 'Sin categoría');
    expect(rows[2].totalCents, 3000);

    final antRows = await repo.antExpensesByCategory(
      DateTime(2026, 12, 1),
      DateTime(2027, 1, 1),
    );
    expect(antRows, hasLength(1));
    expect(antRows.single.categoryId, comida.id);
    expect(antRows.single.totalCents, 5000);
  });

  test('incomeExpenseByMonth devuelve 6 meses ascendentes con ceros en meses vacíos', () async {
    final repo = await createAndUnlockRepo();
    final bank = (await repo.listBanks()).single;
    final comida = (await repo.listCategories(direction: 'expense'))
        .firstWhere((c) => c.name == 'Comida');
    final sueldo = (await repo.listCategories(direction: 'income'))
        .firstWhere((c) => c.name == 'Sueldo');

    await repo.createTransaction(
      direction: 'income',
      bankId: bank.id,
      categoryId: sueldo.id,
      amountCents: 500000,
      date: DateTime(2026, 12, 1),
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 12000,
      date: DateTime(2026, 12, 4),
    );
    await repo.createTransaction(
      direction: 'income',
      bankId: bank.id,
      categoryId: sueldo.id,
      amountCents: 300000,
      date: DateTime(2026, 10, 15),
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 4000,
      date: DateTime(2026, 10, 16),
    );
    // Fuera del rango de 6 meses: julio 2026 no se incluye si hoy es dic 2026.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 9999,
      date: DateTime(2026, 6, 15),
    );

    final months = await repo.incomeExpenseByMonth(now: DateTime(2026, 12, 15));

    expect(months.map((m) => m.monthKey).toList(), [
      '2026-07',
      '2026-08',
      '2026-09',
      '2026-10',
      '2026-11',
      '2026-12',
    ]);
    expect(months[0].incomeCents, 0);
    expect(months[0].expenseCents, 0);
    expect(months[1].incomeCents, 0);
    expect(months[1].expenseCents, 0);
    expect(months[2].incomeCents, 0);
    expect(months[2].expenseCents, 0);
    expect(months[3].incomeCents, 300000);
    expect(months[3].expenseCents, 4000);
    expect(months[4].incomeCents, 0);
    expect(months[4].expenseCents, 0);
    expect(months[5].incomeCents, 500000);
    expect(months[5].expenseCents, 12000);
  });

  test('fixedVsVariableByMonth clasifica fijos, variables y hormiga sin doble conteo', () async {
    final repo = await createAndUnlockRepo();
    final bank = (await repo.listBanks()).single;
    final cats = await repo.listCategories(direction: 'expense');
    final comida = cats.firstWhere((c) => c.name == 'Comida');
    final servicios = cats.firstWhere((c) => c.name == 'Servicios');
    final hormigas = cats.firstWhere((c) => c.name == 'Hormigas');

    final alquilerId = await repo.createScheduledItem(
      kind: 'fixed_expense',
      bankId: bank.id,
      categoryId: servicios.id,
      name: 'Alquiler',
      amountCents: 50000,
      dayOfMonth: 1,
    );
    final internetId = await repo.createScheduledItem(
      kind: 'fixed_expense',
      bankId: bank.id,
      categoryId: servicios.id,
      name: 'Internet',
      amountCents: 2000,
      dayOfMonth: 5,
    );

    // Fijo normal: 500.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: servicios.id,
      amountCents: 50000,
      date: DateTime(2026, 12, 1),
      scheduledItemId: alquilerId,
      periodKey: '2026-12',
    );
    // Fijo marcado como hormiga: cuenta como fijo, no como hormiga.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: servicios.id,
      amountCents: 2000,
      date: DateTime(2026, 12, 5),
      isAntExpense: true,
      scheduledItemId: internetId,
      periodKey: '2026-12',
    );
    // Hormiga normal: 30.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: hormigas.id,
      amountCents: 3000,
      date: DateTime(2026, 12, 6),
      isAntExpense: true,
    );
    // Variable: 100.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 10000,
      date: DateTime(2026, 12, 8),
    );
    // Ingreso: no debe contar.
    final sueldo = (await repo.listCategories(direction: 'income'))
        .firstWhere((c) => c.name == 'Sueldo');
    await repo.createTransaction(
      direction: 'income',
      bankId: bank.id,
      categoryId: sueldo.id,
      amountCents: 90000,
      date: DateTime(2026, 12, 9),
    );
    // Gasto de otro mes: no debe contar.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 4000,
      date: DateTime(2026, 11, 20),
    );

    final result = await repo.fixedVsVariableByMonth(DateTime(2026, 12));

    expect(result.fixedCents, 52000);
    expect(result.variableCents, 10000);
    expect(result.antCents, 3000);
  });

  test('monthComparison devuelve percentChange null si el mes pasado fue cero y calcula variación real', () async {
    final repo = await createAndUnlockRepo();
    final bank = (await repo.listBanks()).single;
    final comida = (await repo.listCategories(direction: 'expense'))
        .firstWhere((c) => c.name == 'Comida');

    final emptyComparison = await repo.monthComparison(DateTime(2026, 12));
    expect(emptyComparison.currentCents, 0);
    expect(emptyComparison.previousCents, 0);
    expect(emptyComparison.percentChange, isNull);

    // Noviembre: 200; Diciembre: 250 -> +25%.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 20000,
      date: DateTime(2026, 11, 10),
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 15000,
      date: DateTime(2026, 12, 3),
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 10000,
      date: DateTime(2026, 12, 9),
      isAntExpense: true,
    );

    final comparison = await repo.monthComparison(DateTime(2026, 12));
    expect(comparison.currentCents, 25000);
    expect(comparison.previousCents, 20000);
    expect(comparison.percentChange, isNotNull);
    expect(comparison.percentChange!, closeTo(25.0, 0.0001));
  });

  test('projectionEndOfMonth usa el día actual y devuelve ceros para un mes futuro', () async {
    final repo = await createAndUnlockRepo();
    final bank = (await repo.listBanks()).single;
    final comida = (await repo.listCategories(direction: 'expense'))
        .firstWhere((c) => c.name == 'Comida');

    // Diciembre 2026 con hoy = 15 dic: hasta hoy 400; el gasto del día 16 no
    // entra en "gastado hasta hoy".
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 30000,
      date: DateTime(2026, 12, 5),
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 10000,
      date: DateTime(2026, 12, 15),
      isAntExpense: true,
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 5000,
      date: DateTime(2026, 12, 16),
    );

    final current = await repo.projectionEndOfMonth(
      DateTime(2026, 12),
      now: DateTime(2026, 12, 15),
    );
    expect(current.daysElapsed, 15);
    expect(current.daysInMonth, 31);
    expect(current.spentSoFarCents, 40000);
    expect(current.projectedCents, (40000 / 15 * 31).round());

    final future = await repo.projectionEndOfMonth(
      DateTime(2027, 1),
      now: DateTime(2026, 12, 15),
    );
    expect(future.daysElapsed, 0);
    expect(future.daysInMonth, 31);
    expect(future.spentSoFarCents, 0);
    expect(future.projectedCents, 0);

    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 4000,
      date: DateTime(2026, 11, 20),
    );

    final previous = await repo.projectionEndOfMonth(
      DateTime(2026, 11),
      now: DateTime(2026, 12, 15),
    );
    expect(previous.daysElapsed, 30);
    expect(previous.daysInMonth, 30);
    expect(previous.spentSoFarCents, 4000);
    expect(previous.projectedCents, 4000);
  });
}

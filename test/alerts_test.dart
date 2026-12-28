import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/formatters/money_formatter.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUpAll(() async {
    await initializeDateFormatting('es_VE', null);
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

  test('spend_increase solo aparece si creció >20% y tras el día 10', () async {
    final repo = await createAndUnlockRepo();
    final profileId = repo.session.profileId!;
    final bank = (await repo.listBanks()).single;
    final comida = (await repo.listCategories(direction: 'expense'))
        .firstWhere((c) => c.name == 'Comida');

    // Mes anterior: 100.00; mes actual: 120.00 (exactamente +20%, no alerta).
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 10000,
      date: DateTime(2026, 11, 10),
      description: 'Noviembre',
    );
    final firstDec = await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 12000,
      date: DateTime(2026, 12, 10),
      description: 'Diciembre 1',
    );

    final at20 = await repo.computeSmartAlerts(
      profileId,
      DateTime(2026, 12),
      now: DateTime(2026, 12, 15),
    );
    expect(at20.where((a) => a.type == 'spend_increase'), isEmpty);

    // Subir a 125.00 (+25%) supera el umbral.
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 500,
      date: DateTime(2026, 12, 11),
      description: 'Diciembre 2',
    );

    final beforeDay10 = await repo.computeSmartAlerts(
      profileId,
      DateTime(2026, 12),
      now: DateTime(2026, 12, 9),
    );
    expect(beforeDay10.where((a) => a.type == 'spend_increase'), isEmpty);

    final alerts = await repo.computeSmartAlerts(
      profileId,
      DateTime(2026, 12),
      now: DateTime(2026, 12, 15),
    );
    final spend = alerts.singleWhere((a) => a.type == 'spend_increase');
    expect(spend.alertKey, 'spend_increase:2026-12:${comida.id}');
    expect(spend.categoryId, comida.id);
    expect(spend.message, 'Gastas +25% en Comida vs mes pasado');

    // Descartarla la registra en alert_log y no reaparece en el mismo mes.
    await repo.markAlertShown(profileId, spend.alertKey);
    final rows = await db.select(db.alertLog).get();
    expect(rows, hasLength(1));
    expect(rows.single.profileId, profileId);
    expect(rows.single.alertKey, spend.alertKey);

    final afterDismiss = await repo.computeSmartAlerts(
      profileId,
      DateTime(2026, 12),
      now: DateTime(2026, 12, 16),
    );
    expect(afterDismiss.where((a) => a.alertKey == spend.alertKey), isEmpty);
    // Marcar de nuevo no duplica la fila.
    await repo.markAlertShown(profileId, spend.alertKey);
    expect(await db.select(db.alertLog).get(), hasLength(1));

    // El primer gasto de diciembre no afecta (evita variable sin usar).
    expect(firstDec.amountCents, 12000);
  });

  test('budget_exceeded y ant_budget_exceeded con mensajes en español', () async {
    final repo = await createAndUnlockRepo();
    final profileId = repo.session.profileId!;
    final bank = (await repo.listBanks()).single;
    final comida = (await repo.listCategories(direction: 'expense'))
        .firstWhere((c) => c.name == 'Comida');

    // Gasto total en Comida: 130 + 20 + 40 = 190; presupuesto 160 -> exceso 30.
    await repo.setCategoryBudget(
      categoryId: comida.id,
      monthlyBudgetCents: 16000,
    );
    await db
        .update(db.profiles)
        .write(ProfilesCompanion(monthlyAntBudgetCents: const Value(5000)));

    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 13000,
      date: DateTime(2026, 12, 3),
      description: 'Supermercado',
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 2000,
      date: DateTime(2026, 12, 4),
      description: 'Café',
      isAntExpense: true,
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 4000,
      date: DateTime(2026, 12, 5),
      description: 'Chicle',
      isAntExpense: true,
    );

    final alerts = await repo.computeSmartAlerts(
      profileId,
      DateTime(2026, 12),
      now: DateTime(2026, 12, 15),
    );
    final budget = alerts.singleWhere((a) => a.type == 'budget_exceeded');
    expect(budget.alertKey, 'budget_exceeded:2026-12:${comida.id}');
    expect(budget.message, contains('Superaste el presupuesto de Comida en'));
    expect(
      budget.message,
      contains(MoneyFormatter.formatCents(3000, currency: bank.currency)),
    );

    final ant = alerts.singleWhere((a) => a.type == 'ant_budget_exceeded');
    expect(ant.alertKey, 'ant_budget_exceeded:2026-12');
    expect(ant.message, contains('Gastos hormiga pasaron el tope en'));
    expect(
      ant.message,
      contains(MoneyFormatter.formatCents(1000, currency: bank.currency)),
    );

    // Si el gasto hormiga baja del tope, no hay alerta.
    await db
        .update(db.profiles)
        .write(ProfilesCompanion(monthlyAntBudgetCents: const Value(100000)));
    final withoutAnt = await repo.computeSmartAlerts(
      profileId,
      DateTime(2026, 12),
      now: DateTime(2026, 12, 15),
    );
    expect(withoutAnt.where((a) => a.type == 'ant_budget_exceeded'), isEmpty);

    // Restaurar el tope hormiga y descartar solo la de presupuesto:
    // la de gastos hormiga sigue visible.
    await db
        .update(db.profiles)
        .write(ProfilesCompanion(monthlyAntBudgetCents: const Value(5000)));
    await repo.markAlertShown(profileId, budget.alertKey);
    final afterDismiss = await repo.computeSmartAlerts(
      profileId,
      DateTime(2026, 12),
      now: DateTime(2026, 12, 15),
    );
    expect(afterDismiss.where((a) => a.type == 'budget_exceeded'), isEmpty);
    expect(
      afterDismiss.where((a) => a.type == 'ant_budget_exceeded'),
      isNotEmpty,
    );
  });

  test('toggle smartAlertsEnabled por perfil se guarda y refresca', () async {
    final repo = await createAndUnlockRepo();
    final profileId = repo.session.profileId!;

    expect(
      container
          .read(profileControllerProvider)
          .activeProfile
          ?.smartAlertsEnabled,
      isTrue,
    );

    await repo.setSmartAlertsEnabled(false);
    await container.read(profileControllerProvider.notifier).refreshProfiles();
    final updated = container.read(profileControllerProvider).activeProfile!;
    expect(updated.id, profileId);
    expect(updated.smartAlertsEnabled, isFalse);

    await repo.setSmartAlertsEnabled(true);
    await container.read(profileControllerProvider.notifier).refreshProfiles();
    expect(
      container
          .read(profileControllerProvider)
          .activeProfile
          ?.smartAlertsEnabled,
      isTrue,
    );
  });
}

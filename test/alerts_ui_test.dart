import 'package:arca/core/database/app_database.dart';
import 'package:arca/l10n/generated/app_localizations.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/formatters/money_formatter.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/alerts_controller.dart';
import 'package:arca/features/finances/ui/screens/root_shell.dart';
import 'package:arca/features/finances/ui/widgets/alert_banner.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_VE', null);
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  Future<ProviderContainer> mountUnlockedApp(
    WidgetTester tester, {
    required Future<void> Function(ProviderContainer container) beforeMount,
  }) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );

    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'Personal', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    await beforeMount(container);

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      container.dispose();
      await db.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: const [Locale('es', 'VE')],
          locale: const Locale('es', 'VE'),
          theme: ThemeData(useMaterial3: true),
          home: const RootShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets(
    'banner muestra presupuesto excedido, descarta y registra alert_log',
    (WidgetTester tester) async {
      late String expectedKey;
      late String expectedMessage;

      final container = await mountUnlockedApp(
        tester,
        beforeMount: (container) async {
          final repo = container.read(financesRepositoryProvider)!;
          final bank = (await repo.listBanks()).single;
          final comida = (await repo.listCategories(direction: 'expense'))
              .firstWhere((c) => c.name == 'Comida');
          await repo.setCategoryBudget(
            categoryId: comida.id,
            monthlyBudgetCents: 10000,
          );
          final now = DateTime.now();
          await repo.createTransaction(
            direction: 'expense',
            bankId: bank.id,
            categoryId: comida.id,
            amountCents: 20000,
            date: now,
            description: 'Compra grande',
          );
          expectedKey =
              'budget_exceeded:${now.year.toString().padLeft(4, '0')}-'
              '${now.month.toString().padLeft(2, '0')}:${comida.id}';
          expectedMessage =
              'Superaste el presupuesto de Comida en '
              '${MoneyFormatter.formatCents(10000, currency: bank.currency)}';
        },
      );

      expect(find.byType(AlertBanner), findsOneWidget);
      expect(find.text(expectedMessage), findsOneWidget);

      await tester.tap(find.byTooltip('Descartar alerta'));
      await tester.pumpAndSettle();

      expect(find.text(expectedMessage), findsNothing);
      expect(find.byTooltip('Descartar alerta'), findsNothing);

      final db = container.read(databaseProvider);
      final rows = await db.select(db.alertLog).get();
      expect(rows, hasLength(1));
      expect(rows.single.alertKey, expectedKey);

      // Al refrescar las alertas del mes, la descartada no reaparece.
      await container.read(alertsProvider.notifier).refresh();
      await tester.pumpAndSettle();
      expect(find.text(expectedMessage), findsNothing);
    },
  );

  testWidgets('banner se oculta si smartAlertsEnabled es false', (
    WidgetTester tester,
  ) async {
    await mountUnlockedApp(
      tester,
      beforeMount: (container) async {
        final repo = container.read(financesRepositoryProvider)!;
        final bank = (await repo.listBanks()).single;
        final comida = (await repo.listCategories(direction: 'expense'))
            .firstWhere((c) => c.name == 'Comida');
        await repo.setCategoryBudget(
          categoryId: comida.id,
          monthlyBudgetCents: 10000,
        );
        await repo.createTransaction(
          direction: 'expense',
          bankId: bank.id,
          categoryId: comida.id,
          amountCents: 20000,
          date: DateTime.now(),
          description: 'Compra grande',
        );
        await repo.setSmartAlertsEnabled(false);
        await container
            .read(profileControllerProvider.notifier)
            .refreshProfiles();
      },
    );

    expect(find.byType(AlertBanner), findsOneWidget);
    expect(find.byTooltip('Descartar alerta'), findsNothing);
    expect(find.textContaining('Superaste el presupuesto'), findsNothing);
  });
}

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/ui/screens/charts_screen.dart';
import 'package:arca/features/finances/ui/screens/home_screen.dart';
import 'package:arca/features/finances/ui/widgets/accessible_chart.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:arca/l10n/generated/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

List<String> collectA11yViolations(WidgetTester tester) {
  final violations = <String>[];
  void visit(Element element) {
    final w = element.widget;
    if (w is IconButton) {
      if (w.tooltip == null || w.tooltip!.trim().isEmpty) {
        violations.add('IconButton sin tooltip');
      }
      final icon = w.icon;
      if (icon is Icon && icon.semanticLabel == null) {
        violations.add('Icon de IconButton sin semanticLabel');
      }
    } else if (w is FloatingActionButton) {
      if (w.tooltip == null || w.tooltip!.trim().isEmpty) {
        violations.add('FloatingActionButton sin tooltip');
      }
    } else if (w is InkWell || w is GestureDetector) {
      var labeled = false;
      var handledByFramework = false;
      element.visitAncestorElements((ancestor) {
        final aw = ancestor.widget;
        if (aw is Dismissible ||
            aw is ListTile ||
            aw is ButtonStyleButton ||
            aw is IconButton ||
            aw is FloatingActionButton ||
            aw is Chip ||
            aw is InkResponse) {
          handledByFramework = true;
          return false;
        }
        if (aw is Semantics &&
            aw.properties.button == true &&
            (aw.properties.label?.trim().isNotEmpty ?? false)) {
          labeled = true;
          return false;
        }
        return true;
      });
      if (!handledByFramework && !labeled) {
        violations.add('${w.runtimeType} sin Semantics etiquetado');
      }
    }
    element.visitChildren(visit);
  }

  final root = tester.element(find.byType(MaterialApp));
  visit(root);
  return violations;
}

Future<ProviderContainer> _mountScreen(
  WidgetTester tester,
  Widget home, {
  String profileType = 'personal',
  Size? surfaceSize,
  Future<void> Function(ProviderContainer container)? seed,
}) async {
  if (surfaceSize != null) {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final container = ProviderContainer(
    overrides: [databaseProvider.overrideWithValue(db)],
  );
  final ctrl = container.read(profileControllerProvider.notifier);
  final created = await ctrl.createProfile(
    name: 'A11y',
    pin: '123456',
    profileType: profileType,
  );
  await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
  if (seed != null) {
    await seed(container);
  }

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
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _seedHomeData(ProviderContainer container) async {
  final repo = container.read(financesRepositoryProvider)!;
  final bank = await repo.createBank(
    name: 'Banesco',
    currency: 'USD',
    initialBalanceCents: 500000,
  );
  final categories = await repo.listCategories(direction: 'expense');
  final comida = categories.firstWhere((c) => c.name == 'Comida');
  final now = DateTime.now();
  await repo.createTransaction(
    direction: 'expense',
    bankId: bank.id,
    categoryId: comida.id,
    amountCents: 2500,
    date: now,
    description: 'Almuerzo',
  );
  await repo.createTransaction(
    direction: 'income',
    bankId: bank.id,
    amountCents: 100000,
    date: now,
    description: 'Salario',
  );
  await repo.createSavingsGoal(
    name: 'Viaje',
    targetCents: 100000,
    bankId: bank.id,
  );
  await repo.createDebt(
    counterparty: 'Juan',
    direction: 'owed_to_me',
    principalCents: 5000,
  );
  await repo.createScheduledItem(
    kind: 'fixed_expense',
    bankId: bank.id,
    categoryId: comida.id,
    name: 'Internet',
    amountCents: 3000,
    dayOfMonth: 5,
  );
}

Future<void> _seedChartsData(ProviderContainer container) async {
  final repo = container.read(financesRepositoryProvider)!;
  final bank = await repo.createBank(
    name: 'Banesco',
    currency: 'USD',
    initialBalanceCents: 500000,
  );
  final categories = await repo.listCategories(direction: 'expense');
  final comida = categories.firstWhere((c) => c.name == 'Comida');
  final now = DateTime.now();
  final prev = DateTime(now.year, now.month - 1, 15);
  await repo.createTransaction(
    direction: 'expense',
    bankId: bank.id,
    categoryId: comida.id,
    amountCents: 12500,
    date: now,
    description: 'Mercado',
  );
  await repo.createTransaction(
    direction: 'expense',
    bankId: bank.id,
    categoryId: comida.id,
    amountCents: 1500,
    date: now,
    description: 'Café',
    isAntExpense: true,
  );
  await repo.createTransaction(
    direction: 'income',
    bankId: bank.id,
    amountCents: 100000,
    date: now,
    description: 'Salario',
  );
  await repo.createTransaction(
    direction: 'expense',
    bankId: bank.id,
    categoryId: comida.id,
    amountCents: 8000,
    date: prev,
    description: 'Mercado anterior',
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_VE', null);
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  testWidgets(
    'HomeScreen: IconButtons, FAB y acciones tienen tooltip/Semantics',
    (WidgetTester tester) async {
      await _mountScreen(tester, const HomeScreen(), seed: _seedHomeData);

      final iconButtons = tester.widgetList<IconButton>(
        find.byType(IconButton),
      );
      expect(iconButtons, isNotEmpty);
      for (final button in iconButtons) {
        expect(button.tooltip, isNotNull);
        expect(button.tooltip!.trim(), isNotEmpty);
      }

      final fabs = tester.widgetList<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fabs, isNotEmpty);
      for (final fab in fabs) {
        expect(fab.tooltip, isNotNull);
        expect(fab.tooltip!.trim(), isNotEmpty);
      }

      expect(collectA11yViolations(tester), isEmpty);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label ?? '').contains('Dinero restante'),
        ),
        findsWidgets,
      );
    },
  );

  testWidgets(
    'ChartsScreen: los 5 gráficos exponen Semantics y Ver datos abre tabla',
    (WidgetTester tester) async {
      await _mountScreen(
        tester,
        const ChartsScreen(),
        surfaceSize: const Size(800, 3000),
        seed: _seedChartsData,
      );

      expect(find.byType(AccessibleChart), findsNWidgets(5));
      final chartSemantics = find.byWidgetPredicate(
        (w) =>
            w is Semantics && (w.properties.label ?? '').startsWith('Gráfico:'),
      );
      expect(chartSemantics, findsNWidgets(5));
      final labels = tester
          .widgetList<Semantics>(chartSemantics)
          .map((s) => s.properties.label ?? '')
          .toList();
      expect(
        labels.every((label) => label.length > 'Gráfico: '.length),
        isTrue,
      );
      expect(
        labels.any((label) => label.contains('Gastos por categoría')),
        isTrue,
      );

      expect(find.text('Ver datos'), findsNWidgets(5));
      await tester.tap(find.text('Ver datos').first);
      await tester.pumpAndSettle();

      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.byType(ListView)),
        findsOneWidget,
      );
      expect(find.text('Cerrar diálogo'), findsOneWidget);
      await tester.tap(find.text('Cerrar diálogo'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      expect(collectA11yViolations(tester), isEmpty);
    },
  );
}

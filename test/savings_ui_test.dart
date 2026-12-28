import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:arca/main.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'test_locale.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_VE', null);
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  testWidgets(
    'flujo metas de ahorro: home, lista, formulario, aportes, retiro, borrado y ajustes',
    (WidgetTester tester) async {
      useSpanishLocale(tester);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await db.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const FinanzasApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Crear perfil personal.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre del perfil'),
        'Ahorrador',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'PIN (6 dígitos)'),
        '123456',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar PIN'),
        '123456',
      );
      await tester.ensureVisible(find.text('Crear perfil'));
      await tester.tap(find.text('Crear perfil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      // 2. Home muestra la card de metas vacía y navega a la pantalla.
      await tester.scrollUntilVisible(
        find.text('Metas de ahorro'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Crea metas para alcanzar tus objetivos'),
        findsOneWidget,
      );
      await tester.tap(find.text('Metas de ahorro'));
      await tester.pumpAndSettle();

      expect(find.text('Aún no tienes metas de ahorro'), findsOneWidget);
      expect(find.text('Nueva meta'), findsOneWidget);

      // 3. Crear una meta desde el formulario.
      await tester.tap(find.text('Nueva meta'));
      await tester.pumpAndSettle();
      expect(find.text('Nueva meta de ahorro'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre de la meta'),
        'Viaje',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Monto objetivo'),
        '1000',
      );
      await tester.ensureVisible(find.text('Guardar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Viaje'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('Ahorro total'), findsOneWidget);

      // 4. Volver a Home: la card muestra la meta activa.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Metas de ahorro'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('1 meta activa'), findsOneWidget);
      await tester.ensureVisible(find.text('Viaje'));
      await tester.pumpAndSettle();
      expect(find.text('Viaje'), findsOneWidget);

      // 5. Abrir metas desde la card de Home, entrar al detalle y registrar un
      // aporte.
      await tester.tap(find.text('Viaje'));
      await tester.pumpAndSettle();
      expect(find.text('Nueva meta'), findsOneWidget);
      await tester.tap(find.text('Viaje'));
      await tester.pumpAndSettle();
      expect(find.text('Avance de la meta'), findsOneWidget);
      expect(find.text('Aportar'), findsOneWidget);
      expect(find.text('Retirar'), findsOneWidget);
      expect(find.text('Sin aportes registrados'), findsOneWidget);

      await tester.tap(find.text('Aportar'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo aporte'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Monto del aporte'),
        '500',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nota (opcional)'),
        'Primer aporte',
      );
      await tester.ensureVisible(find.text('Registrar aporte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar aporte'));
      await tester.pumpAndSettle();

      expect(find.text('Aporte registrado.'), findsOneWidget);
      expect(find.text('Primer aporte'), findsOneWidget);
      expect(find.textContaining('50%'), findsWidgets);

      // 6. Registrar un retiro y luego eliminarlo.
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
          .clearSnackBars();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Retirar'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo retiro'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Monto a retirar'),
        '100',
      );
      await tester.ensureVisible(find.text('Registrar retiro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar retiro'));
      await tester.pumpAndSettle();

      expect(find.text('Retiro registrado.'), findsOneWidget);
      expect(find.textContaining('40%'), findsWidgets);
      expect(find.text('Retiro'), findsOneWidget);

      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
          .clearSnackBars();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Eliminar movimiento').first);
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar este retiro de la meta?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();

      expect(find.text('Movimiento eliminado.'), findsOneWidget);
      expect(find.textContaining('50%'), findsWidgets);
      expect(find.text('Retiro'), findsNothing);
      expect(find.text('Primer aporte'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).last),
      );
      final repo = container.read(financesRepositoryProvider)!;
      var goals = (await repo.listSavingsGoals()).items;
      expect(goals.single.currentCents, 50000);
      expect((await repo.listSavingsContributions(goals.single.id)).length, 1);

      // 7. Volver a la lista y a Home: refleja el 50%.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Viaje'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Metas de ahorro'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Viaje'));
      await tester.pumpAndSettle();
      expect(find.text('50%'), findsWidgets);

      // 8. Acceso desde Ajustes -> Ahorro -> Metas de ahorro.
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      final settingsScroll = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Metas de ahorro'),
        300,
        scrollable: settingsScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Metas de ahorro'), findsOneWidget);
      expect(
        find.text('Ahorra para tus objetivos y sigue tu avance'),
        findsOneWidget,
      );
      await tester.tap(find.text('Metas de ahorro'));
      await tester.pumpAndSettle();
      expect(find.text('Viaje'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
    },
  );
}

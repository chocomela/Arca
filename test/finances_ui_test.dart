import 'package:arca/core/database/app_database.dart';
import 'package:arca/l10n/generated/app_localizations.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/ui/screens/root_shell.dart';
import 'package:arca/features/finances/ui/widgets/amount_field.dart';
import 'package:arca/features/finances/ui/widgets/template_chips.dart';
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

  Future<ProviderContainer> mountUnlockedApp(WidgetTester tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );

    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'Personal', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');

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
    'FAB + calculadora 12*3 -> 36.00 + Home restante + guardar como plantilla + prellenar',
    (WidgetTester tester) async {
      await mountUnlockedApp(tester);

      // 1. Agregar ingreso de 100.00 para tener saldo positivo.
      await tester.tap(find.text('Nuevo gasto'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ingreso'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AmountField),
          matching: find.byType(TextFormField),
        ),
        '100',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Descripción'),
        'Bono quincena',
      );
      await tester.ensureVisible(find.text('Guardar movimiento'));
      await tester.tap(find.text('Guardar movimiento'));
      await tester.pumpAndSettle();

      expect(find.textContaining('100,00'), findsWidgets);

      // 2. Abrir FAB, escribir "12*3" -> "36.00" al presionar "=", guardar como plantilla.
      await tester.tap(find.text('Nuevo gasto'));
      await tester.pumpAndSettle();

      final amountInput = find.descendant(
        of: find.byType(AmountField),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(amountInput, '12*3');
      await tester.pump();
      await tester.tap(find.widgetWithText(ActionChip, '='));
      await tester.pump();

      expect(
        tester.widget<TextFormField>(amountInput).controller?.text,
        '36.00',
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Descripción'),
        'Almuerzo diario',
      );
      await tester.ensureVisible(find.text('Guardar como plantilla'));
      await tester.tap(find.text('Guardar como plantilla'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Guardar movimiento'));
      await tester.tap(find.text('Guardar movimiento'));
      await tester.pumpAndSettle();

      // Home restante: 100 - 36 = 64,00.
      expect(find.textContaining('64,00'), findsWidgets);

      // 3. Reabrir FAB y comprobar chip de plantilla que prellena el sheet.
      await tester.tap(find.text('Nuevo gasto'));
      await tester.pumpAndSettle();

      expect(find.byType(TemplateChips), findsOneWidget);
      final tplChip = find.descendant(
        of: find.byType(TemplateChips),
        matching: find.textContaining('Almuerzo diario'),
      );
      expect(tplChip, findsOneWidget);
      await tester.tap(tplChip);
      await tester.pump();

      expect(
        tester.widget<TextFormField>(amountInput).controller?.text,
        '36.00',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.widgetWithText(TextFormField, 'Descripción'),
            )
            .controller
            ?.text,
        'Almuerzo diario',
      );
    },
  );

  testWidgets(
    'Historial: búsqueda cifrada, long-press duplicar, multi-select bulk delete y Undo 5s',
    (WidgetTester tester) async {
      await mountUnlockedApp(tester);

      // Crear 2 movimientos desde el sheet.
      for (final item in [('15', 'Café expreso'), ('25', 'Taxi centro')]) {
        await tester.tap(find.text('Nuevo gasto'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(AmountField),
            matching: find.byType(TextFormField),
          ),
          item.$1,
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Descripción'),
          item.$2,
        );
        await tester.ensureVisible(find.text('Guardar movimiento'));
        await tester.tap(find.text('Guardar movimiento'));
        await tester.pumpAndSettle();
      }

      // Undo desde Home: deslizar el último movimiento para borrar y pulsar Deshacer.
      await tester.ensureVisible(find.text('Taxi centro'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Taxi centro'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Deshacer'), findsOneWidget);
      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(find.text('Taxi centro'), findsOneWidget);

      // Ir a Movimientos.
      await tester.tap(find.text('Movimientos'));
      await tester.pumpAndSettle();

      expect(find.text('Café expreso'), findsOneWidget);
      expect(find.text('Taxi centro'), findsOneWidget);

      // Búsqueda con debounce sobre descripciones cifradas.
      await tester.enterText(find.byType(SearchBar), 'café');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Café expreso'), findsOneWidget);
      expect(find.text('Taxi centro'), findsNothing);

      await tester.tap(find.byTooltip('Limpiar búsqueda'));
      await tester.pumpAndSettle();
      expect(find.text('Taxi centro'), findsOneWidget);

      // Long-press -> Duplicar.
      await tester.longPress(find.text('Café expreso'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicar'));
      await tester.pumpAndSettle();

      expect(find.text('Café expreso'), findsNWidgets(2));

      // Multi-select + bulk delete (borra las 2 copias de Café expreso).
      await tester.tap(find.byTooltip('Selección múltiple'));
      await tester.pumpAndSettle();

      final cafeTiles = find.text('Café expreso');
      await tester.tap(cafeTiles.at(0));
      await tester.pump();
      await tester.tap(cafeTiles.at(1));
      await tester.pump();

      expect(find.text('2 seleccionados'), findsOneWidget);
      await tester.tap(find.byTooltip('Eliminar seleccionados'));
      await tester.pumpAndSettle();

      expect(find.text('Café expreso'), findsNothing);
      expect(find.text('Taxi centro'), findsOneWidget);
      expect(find.text('Deshacer'), findsOneWidget);
    },
  );

  testWidgets(
    'Subcategorías ("Comida" > "Restaurantes"), filtro por subcategoría y presupuesto en Home',
    (WidgetTester tester) async {
      await mountUnlockedApp(tester);

      // Ir a Ajustes.
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();

      // Crear subcategoría "Restaurantes" dentro de "Comida".
      final comidaTile = find.widgetWithText(ListTile, 'Comida').first;
      await tester.ensureVisible(comidaTile);
      final addSubBtn = find.descendant(
        of: comidaTile,
        matching: find.byTooltip('Agregar subcategoría'),
      );
      await tester.ensureVisible(addSubBtn);
      await tester.pumpAndSettle();
      await tester.tap(addSubBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre'),
        'Restaurantes',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Restaurantes'), findsWidgets);

      // Desplazar hasta la sección "Presupuestos mensuales" y definir presupuesto inline para "Comida".
      await tester.scrollUntilVisible(
        find.text('Presupuestos mensuales'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final budgetComidaTile = find.widgetWithText(ListTile, 'Comida').last;
      await tester.ensureVisible(budgetComidaTile);
      await tester.tap(budgetComidaTile);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Presupuesto: Comida'),
        '100',
      );
      await tester.tap(find.byTooltip('Guardar presupuesto'));
      await tester.pumpAndSettle();

      // Volver a Inicio, crear gasto en "Restaurantes" de 25.00.
      await tester.tap(find.text('Inicio'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Nuevo gasto'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AmountField),
          matching: find.byType(TextFormField),
        ),
        '25',
      );
      await tester.tap(
        find.widgetWithText(DropdownButtonFormField<int?>, 'Sin categoría'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Comida > Restaurantes').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Descripción'),
        'Cena sushi',
      );
      await tester.ensureVisible(find.text('Guardar movimiento'));
      await tester.tap(find.text('Guardar movimiento'));
      await tester.pumpAndSettle();

      // Home muestra barra de progreso para "Comida" (25 / 100 = 25%).
      expect(find.text('Presupuestos por categoría'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsWidgets);
      expect(find.textContaining('25%'), findsOneWidget);

      // Filtrar en Movimientos por subcategoría "Restaurantes".
      await tester.tap(find.text('Movimientos'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Categoría'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restaurantes').last);
      await tester.pumpAndSettle();

      expect(find.text('Cena sushi'), findsOneWidget);
    },
  );
}

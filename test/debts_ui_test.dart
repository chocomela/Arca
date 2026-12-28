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
    'flujo deudas: home, lista, formulario, detalle, pago, borrado y ajustes',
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
        'Deudor',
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

      // 2. Home muestra la card de deudas vacía y navega a la pantalla.
      await tester.scrollUntilVisible(
        find.text('Deudas y préstamos'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Registra lo que te deben o lo que debes'),
        findsOneWidget,
      );
      await tester.tap(find.text('Deudas y préstamos'));
      await tester.pumpAndSettle();

      expect(find.text('Aún no tienes deudas registradas'), findsOneWidget);
      expect(find.text('Nueva deuda'), findsOneWidget);
      expect(find.text('Resumen de deudas'), findsOneWidget);

      // 3. Crear una deuda desde el formulario.
      await tester.tap(find.text('Nueva deuda'));
      await tester.pumpAndSettle();
      expect(find.text('Nueva deuda'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraparte'),
        'Juan Pérez',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Monto principal'),
        '1000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Notas (opcional)'),
        'Préstamo personal',
      );
      await tester.scrollUntilVisible(
        find.text('Guardar'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Juan Pérez'), findsOneWidget);
      expect(find.text('Debo'), findsWidgets);
      expect(find.text('0%'), findsOneWidget);
      expect(find.textContaining('1 deuda activa'), findsOneWidget);

      // 4. Volver a Home: la card muestra la deuda activa.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Deudas y préstamos'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('1 deuda activa'), findsOneWidget);

      // 5. Abrir deudas desde Home, entrar al detalle y registrar un pago.
      await tester.tap(find.text('Deudas y préstamos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Juan Pérez'));
      await tester.pumpAndSettle();
      expect(find.text('Avance de la deuda'), findsOneWidget);
      expect(find.text('Registrar pago'), findsOneWidget);
      expect(find.text('Sin pagos registrados'), findsOneWidget);
      expect(find.textContaining('Préstamo personal'), findsOneWidget);

      await tester.tap(find.text('Registrar pago'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo pago'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Monto del pago'),
        '500',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nota (opcional)'),
        'Cuota 1',
      );
      await tester.ensureVisible(find.text('Guardar pago'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar pago'));
      await tester.pumpAndSettle();

      expect(find.text('Pago registrado.'), findsOneWidget);
      expect(find.text('Cuota 1'), findsOneWidget);
      expect(find.textContaining('50%'), findsWidgets);
      expect(find.textContaining('Falta'), findsWidgets);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).last),
      );
      final repo = container.read(financesRepositoryProvider)!;
      var debts = (await repo.listDebts()).items;
      expect(debts.single.totalPaidCents, 50000);
      expect((await repo.listDebtPayments(debts.single.id)).length, 1);

      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // 6. Eliminar el pago.
      await tester.tap(find.byTooltip('Eliminar pago'));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar este pago de la deuda?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();

      expect(find.text('Pago eliminado.'), findsOneWidget);
      expect(find.text('Cuota 1'), findsNothing);
      expect(find.text('Sin pagos registrados'), findsOneWidget);
      debts = (await repo.listDebts()).items;
      expect(debts.single.totalPaidCents, 0);

      // 7. Editar la deuda y cambiar la dirección a "Me deben".
      await tester.tap(find.byTooltip('Editar deuda'));
      await tester.pumpAndSettle();
      expect(find.text('Editar deuda'), findsOneWidget);
      await tester.tap(find.text('Me deben'));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Guardar'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Me deben'), findsWidgets);
      expect(((await repo.listDebts()).items).single.direction, 'owed_to_me');

      // 8. Borrar la deuda desde el detalle.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrar deuda'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('¿Borrar la deuda con "Juan Pérez"?'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
      await tester.pumpAndSettle();

      expect(find.text('Aún no tienes deudas registradas'), findsOneWidget);
      expect((await repo.listDebts(includeInactive: true)).items, isEmpty);

      // 9. Volver a Home y verificar el acceso desde Ajustes.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Deudas y préstamos'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Registra lo que te deben o lo que debes'),
        findsOneWidget,
      );

      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      final settingsScroll = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Deudas y préstamos'),
        300,
        scrollable: settingsScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Deudas'), findsOneWidget);
      expect(
        find.text('Controla lo que te deben y lo que debes'),
        findsOneWidget,
      );
      await tester.tap(find.text('Deudas y préstamos'));
      await tester.pumpAndSettle();
      expect(find.text('Aún no tienes deudas registradas'), findsOneWidget);
    },
  );
}

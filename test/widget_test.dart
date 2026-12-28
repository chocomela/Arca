import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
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
    'flujo completo Fase 4A: crear primer perfil, recovery, Home, bloquear y desbloquear',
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

      // 1. Sin perfiles -> CreateFirstProfileScreen
      expect(find.text('Bienvenido a Arca'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre del perfil'),
        'Personal',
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

      // 2. Muestra código de recuperación; Continuar deshabilitado hasta marcar checkbox
      expect(find.text('Guarda tu código de recuperación'), findsOneWidget);
      expect(find.text('Copiar'), findsOneWidget);
      final continueButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Continuar'),
      );
      expect(continueButton.onPressed, isNull);

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      // 3. Home / RootShell con 4 tabs
      expect(find.text('Inicio'), findsWidgets);
      expect(find.text('Movimientos'), findsOneWidget);
      expect(find.text('Gráficas'), findsOneWidget);
      expect(find.text('Ajustes'), findsOneWidget);
      expect(find.text('Personal'), findsOneWidget);
      expect(find.text('Dinero restante'), findsOneWidget);

      // Tab Gráficas muestra la pantalla de gráficas con placeholders vacíos
      await tester.tap(find.text('Gráficas'));
      await tester.pumpAndSettle();
      expect(find.text('Gráficas'), findsNWidgets(2));
      expect(find.text('Este mes'), findsOneWidget);
      expect(find.text('Sin gastos este mes'), findsWidgets);
      expect(find.text('Próximamente'), findsNothing);

      // 4. Bloquear desde Ajustes regresa a ProfilePickerScreen con el perfil listado
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Bloquear perfil'));
      await tester.pumpAndSettle();

      expect(find.text('Selecciona un perfil'), findsOneWidget);
      expect(find.text('Personal'), findsOneWidget);

      // 5. Tocar perfil abre UnlockDialog y desbloquea con PIN
      await tester.tap(find.text('Personal'));
      await tester.pumpAndSettle();

      expect(find.text('Desbloquear "Personal"'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'PIN (4 o 6 dígitos)'),
        '123456',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Desbloquear'));
      await tester.pumpAndSettle();

      expect(find.text('Personal'), findsOneWidget);
      expect(find.text('Dinero restante'), findsOneWidget);
    },
  );
}

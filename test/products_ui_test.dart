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

  testWidgets('flujo empresa: tabs, almacén, producto, detalle y movimiento', (
    WidgetTester tester,
  ) async {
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

    expect(find.text('Tipo de perfil'), findsOneWidget);
    await tester.tap(find.text('Empresa'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre del perfil'),
      'Empresa',
    );
    expect(find.text('Nombre comercial'), findsOneWidget);
    expect(find.text('RIF/NIT'), findsOneWidget);
    expect(
      find.text('Podrás gestionar productos, stock, ventas y compras'),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre comercial'),
      'Mi Tienda',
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

    expect(find.text('Almacén'), findsOneWidget);
    expect(find.text('Productos'), findsOneWidget);
    expect(find.text('0 productos activos'), findsOneWidget);
    expect(find.text('0 con bajo stock'), findsOneWidget);

    await tester.tap(find.text('Almacén'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo producto'), findsOneWidget);
    await tester.tap(find.text('Nuevo producto'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Café',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Stock mínimo'),
      '2',
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Café'), findsOneWidget);
    expect(find.text('Stock: 0 u'), findsOneWidget);

    await tester.tap(find.text('Café'));
    await tester.pumpAndSettle();
    expect(find.text('Stock actual: 0 u'), findsOneWidget);
    expect(find.text('Bajo stock'), findsOneWidget);

    await tester.tap(find.text('Entrada'));
    await tester.pumpAndSettle();
    expect(find.text('Movimiento de stock'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Cantidad'), '5');
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('Stock actual: 5 u'), findsOneWidget);
    expect(find.text('Bajo stock'), findsNothing);
    expect(find.text('Deshacer'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Pestaña Movimientos muestra el movimiento registrado.
    await tester.tap(find.widgetWithText(Tab, 'Movimientos'));
    await tester.pumpAndSettle();
    expect(find.text('Filtrar por producto'), findsOneWidget);
    expect(find.textContaining('Entrada'), findsOneWidget);

    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();
    expect(find.text('1 productos activos'), findsOneWidget);
    expect(find.text('0 con bajo stock'), findsOneWidget);

    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    expect(find.text('Tipo: Empresa'), findsOneWidget);
    expect(find.text('Datos del negocio'), findsOneWidget);
    expect(find.text('Mi Tienda'), findsOneWidget);
  });
}

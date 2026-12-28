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

  testWidgets('flujo business: proveedores, compra, stock, home y borrado', (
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

    // Perfil business "Mi Bodega".
    await tester.tap(find.text('Empresa'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre del perfil'),
      'Mi Bodega',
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

    expect(find.text('Negocio'), findsOneWidget);
    expect(find.textContaining('Ventas: 0'), findsOneWidget);
    expect(find.textContaining('Compras: 0'), findsOneWidget);

    // Producto A: costCents=4, priceCents=10, stock inicial 5.
    await tester.tap(find.text('Almacén'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo producto'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre'), 'A');
    await tester.drag(find.byType(ListView).last, const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Costo'), '4');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio de venta'),
      '10',
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -550));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);

    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrada'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Cantidad'), '5');
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('Stock actual: 5 u'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Settings → Proveedores → crear Distribuidora X.
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Proveedores'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proveedores'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo proveedor'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Distribuidora X',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Distribuidora X'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Settings → Compras → nueva compra.
    await tester.ensureVisible(find.text('Compras'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compras'));
    await tester.pumpAndSettle();
    expect(find.text('Compras'), findsWidgets);
    await tester.tap(find.text('Nueva compra'));
    await tester.pumpAndSettle();

    // Proveedor: Distribuidora X.
    await tester.tap(find.text('Sin proveedor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Distribuidora X').last);
    await tester.pumpAndSettle();

    // Banco autoseleccionado (Efectivo) si solo hay uno.
    expect(find.text('Efectivo'), findsWidgets);
    if (find.text('Selecciona un banco').evaluate().isNotEmpty) {
      await tester.tap(find.text('Selecciona un banco'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Efectivo').last);
      await tester.pumpAndSettle();
    }

    // Producto A, cantidad 20; costo autocompletado 4.00.
    await tester.tap(find.text('Producto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Cantidad'),
      '20',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('después: 5+20'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Compra creada'), findsOneWidget);
    expect(find.text('Distribuidora X'), findsWidgets);
    expect(find.textContaining('80,00'), findsOneWidget);

    // Esperar SnackBar y volver a Inicio: card Negocio actualizada.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ventas: 0'), findsOneWidget);
    expect(find.textContaining('Compras: 1'), findsOneWidget);
    expect(find.textContaining('80,00'), findsWidgets);

    // Almacén: stock de A subió a 25.
    await tester.tap(find.text('Almacén'));
    await tester.pumpAndSettle();
    expect(find.text('Stock: 25 u'), findsOneWidget);

    // Borrar compra desde Compras: stock vuelve a 5.
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Compras'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compras'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Distribuidora X').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
    await tester.pumpAndSettle();
    expect(find.text('Aún no hay compras'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Almacén'));
    await tester.pumpAndSettle();
    expect(find.text('Stock: 5 u'), findsOneWidget);
  });
}

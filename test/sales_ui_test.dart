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
    'flujo business: negocio, clientes, venta, stock, pendiente y borrado',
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

      // Crear perfil business "Mi Bodega".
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

      // Crear producto A con precio 10 y stock 10 vía Almacén.
      await tester.tap(find.text('Almacén'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo producto'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Nombre'), 'A');
      await tester.drag(find.byType(ListView).last, const Offset(0, -450));
      await tester.pumpAndSettle();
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
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Cantidad'),
        '10',
      );
      await tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -500),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(find.text('Stock actual: 10 u'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // Settings → Clientes → crear Juan.
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Clientes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clientes'));
      await tester.pumpAndSettle();
      expect(find.text('Clientes'), findsWidgets);
      await tester.tap(find.text('Nuevo cliente'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre'),
        'Juan',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Juan'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // Settings → Ventas → nueva venta.
      await tester.ensureVisible(find.text('Ventas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ventas'));
      await tester.pumpAndSettle();
      expect(find.text('Ventas'), findsWidgets);
      await tester.tap(find.text('Nueva venta'));
      await tester.pumpAndSettle();

      // Cliente: Juan.
      await tester.tap(find.text('Sin cliente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Juan').last);
      await tester.pumpAndSettle();

      // Banco: Efectivo (autoseleccionado si solo hay uno).
      expect(find.text('Efectivo'), findsWidgets);

      // Producto A, cantidad 3, precio autocompletado 10.00.
      if (find.text('Selecciona un banco').evaluate().isNotEmpty) {
        await tester.tap(find.text('Selecciona un banco'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Efectivo').last);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Producto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('A').last);
      await tester.pumpAndSettle();
      final qtyField = find.widgetWithText(TextFormField, 'Cantidad');
      await tester.enterText(qtyField, '3');
      await tester.pumpAndSettle();

      // Guardar (scroll hasta el final).
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Venta creada'), findsOneWidget);
      expect(find.text('Juan'), findsWidgets);
      expect(find.textContaining('3 items'), findsOneWidget);
      expect(find.textContaining('30,00'), findsOneWidget);

      // Esperar a que desaparezca el SnackBar con Undo.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // Volver a Settings y luego Inicio: card Negocio actualizada.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inicio'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ventas: 1'), findsOneWidget);
      expect(find.textContaining('30,00'), findsWidgets);
      expect(find.textContaining('Compras: 0'), findsOneWidget);

      // Almacén: stock de A bajó a 7.
      await tester.tap(find.text('Almacén'));
      await tester.pumpAndSettle();
      expect(find.text('Stock: 7 u'), findsOneWidget);

      // Venta con stock insuficiente muestra error del repositorio.
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ventas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ventas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nueva venta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Producto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('A').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Cantidad'),
        '100',
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(
        find.text('Stock insuficiente para A: hay 7, pides 100'),
        findsWidgets,
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // Marcar pendiente desde long-press y ver badge.
      await tester.longPress(find.text('Juan').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcar pendiente'));
      await tester.pumpAndSettle();
      expect(find.text('Pendiente'), findsOneWidget);

      // Borrar venta y verificar que desaparece.
      await tester.longPress(find.text('Juan').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
      await tester.pumpAndSettle();
      expect(find.text('Aún no hay ventas'), findsOneWidget);
    },
  );
}

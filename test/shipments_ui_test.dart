import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/products_controller.dart';
import 'package:arca/features/finances/state/sales_controller.dart';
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
    'flujo envíos y reportes: crear, estados, venta asociada, home y reportes',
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

      // Perfil business.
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

      // Datos base vía repositorio (producto, cliente y venta).
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      final repo = container.read(financesRepositoryProvider)!;
      final bank = (await repo.listBanks()).firstWhere(
        (b) => b.name == 'Efectivo',
      );
      final productId = await repo.createProduct(
        name: 'A',
        costCents: 400,
        priceCents: 1000,
      );
      await repo.addMovement(productId: productId, type: 'in', quantity: 10);
      final customerId = await repo.createCustomer(name: 'Juan');
      await repo.createSale(
        bankId: bank.id,
        customerId: customerId,
        date: DateTime.now(),
        lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
      );
      await container.read(productsControllerProvider.notifier).refresh();
      await container.read(salesControllerProvider.notifier).refresh();
      await tester.pumpAndSettle();

      // Settings → Envíos → Nuevo envío.
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Envíos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envíos'));
      await tester.pumpAndSettle();
      expect(find.text('Envíos'), findsWidgets);
      await tester.tap(find.text('Nuevo envío'));
      await tester.pumpAndSettle();

      // Seleccionar venta asociada: autocompleta destinatario.
      await tester.tap(find.text('Sin venta asociada'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Juan').last);
      await tester.pumpAndSettle();
      final recipientField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Nombre del destinatario'),
      );
      expect(recipientField.controller?.text, 'Juan');

      await tester.tap(find.text('MRW'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Número de seguimiento'),
        'ABC123',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Dirección'),
        'Av. Principal #5',
      );
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Costo del envío'),
        '5',
      );
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Envío creado'), findsOneWidget);
      expect(find.textContaining('MRW · ABC123'), findsOneWidget);
      expect(find.text('Pendiente'), findsWidgets);

      // Esperar SnackBar y volver a Home para ver envíos pendientes.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
          .clearSnackBars();
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inicio'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Envíos pendientes: 1'), findsOneWidget);

      // Ir al detalle del envío y recorrer estados.
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Envíos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envíos'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('MRW · ABC123'));
      await tester.pumpAndSettle();

      expect(find.text('Detalle de envío'), findsOneWidget);
      expect(find.text('Recoger'), findsOneWidget);

      await tester.tap(find.text('Recoger'));
      await tester.pumpAndSettle();
      expect(find.text('Agregar nota (opcional)'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nota'),
        'Recogido en tienda',
      );
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(find.text('Recogido'), findsWidgets);

      await tester.tap(find.text('En tránsito'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(find.text('En tránsito'), findsWidgets);

      final shipment = ((await repo.listShipments()).items).single;
      expect(shipment.shippedDate, isNotNull);

      await tester.tap(find.widgetWithText(FilledButton, 'Entregado'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(find.text('Entregado'), findsWidgets);

      final delivered = ((await repo.listShipments()).items).single;
      expect(delivered.deliveredDate, isNotNull);
      expect(delivered.events.map((e) => e.status).toList(), [
        'pending',
        'picked_up',
        'in_transit',
        'delivered',
      ]);

      // Bajar para ver el historial y la nota del evento.
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(find.text('Historial'), findsOneWidget);
      expect(find.text('Recogido en tienda'), findsOneWidget);

      // Volver a Settings → Ventas → detalle de la venta muestra Envíos.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ventas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ventas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Juan'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(find.text('Envíos'), findsOneWidget);
      expect(find.text('Crear envío para esta venta'), findsOneWidget);
      expect(find.textContaining('MRW'), findsWidgets);

      // Volver y abrir Reportes de negocio.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reportes de negocio'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reportes de negocio'));
      await tester.pumpAndSettle();

      expect(find.text('Reportes de negocio'), findsOneWidget);
      expect(find.text('Utilidad mensual'), findsOneWidget);
      expect(find.text('Basado en compras y ventas del mes'), findsOneWidget);
      expect(find.text('Top productos por ingreso'), findsOneWidget);

      // Scroll para ver las demás secciones.
      final scrollable = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Margen por producto'),
        300,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Margen por producto'), findsOneWidget);
      expect(find.textContaining('60.0%'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Clientes top'),
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Clientes top'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Productos sin movimiento'),
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Productos sin movimiento'), findsOneWidget);
    },
  );
}

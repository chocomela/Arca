import 'package:arca/core/database/app_database.dart';
import 'package:arca/l10n/generated/app_localizations.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/ui/screens/root_shell.dart';
import 'package:arca/features/finances/ui/widgets/amount_field.dart';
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

  Future<void> openScheduledFromSettings(WidgetTester tester) async {
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Programados'));
    await tester.pumpAndSettle();
  }

  Finder amountInput() => find.descendant(
    of: find.byType(AmountField),
    matching: find.byType(TextFormField),
  );

  testWidgets(
    'crear gasto fijo, confirmar pendiente, Undo y re-marcar; ingreso Sueldo',
    (WidgetTester tester) async {
      final container = await mountUnlockedApp(tester);
      final repo = container.read(financesRepositoryProvider)!;

      await openScheduledFromSettings(tester);
      expect(find.text('Fijos'), findsOneWidget);
      expect(find.text('Ingresos'), findsOneWidget);
      expect(find.text('Cuotas'), findsOneWidget);

      // Crear gasto fijo "Internet" de 30 el día 15.
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('scheduled_name_field')),
        'Internet',
      );
      await tester.enterText(amountInput(), '30');
      await tester.enterText(
        find.byKey(const ValueKey('scheduled_day_field')),
        '15',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Internet'), findsOneWidget);
      final internet = (await repo.listScheduledItems()).single;

      // Ir a Inicio: aparece como pendiente.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inicio'));
      await tester.pumpAndSettle();

      expect(find.text('Pendientes del mes'), findsOneWidget);
      expect(find.text('Cuotas activas'), findsOneWidget);
      final pendingTile = find.byKey(
        ValueKey('pending_scheduled_${internet.id}'),
      );
      expect(pendingTile, findsOneWidget);

      // Tocar pendiente -> confirmar crea tx y desaparece.
      await tester.tap(pendingTile);
      await tester.pumpAndSettle();
      expect(find.text('Confirmar'), findsOneWidget);
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();

      expect(pendingTile, findsNothing);
      expect(find.text('Sin pendientes este mes'), findsOneWidget);
      final txs = await repo.listTransactions();
      expect(txs, hasLength(1));
      expect(txs.single.amountCents, 3000);
      expect(txs.single.scheduledItemId, internet.id);

      // Deshacer vuelve a mostrar el pendiente.
      expect(find.text('Deshacer'), findsOneWidget);
      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(pendingTile, findsOneWidget);

      // Re-marcar y comprobar que no se puede duplicar (solo hay 1 tx).
      await tester.tap(pendingTile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(pendingTile, findsNothing);
      expect(await repo.listTransactions(), hasLength(1));

      // Crear ingreso "Sueldo" de 500 el día 1 desde la pestaña Ingresos.
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Programados'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ingresos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('scheduled_name_field')),
        'Sueldo',
      );
      await tester.enterText(amountInput(), '500');
      await tester.enterText(
        find.byKey(const ValueKey('scheduled_day_field')),
        '1',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Sueldo'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inicio'));
      await tester.pumpAndSettle();

      final sueldo = (await repo.listScheduledItems(kind: 'income')).single;
      final sueldoTile = find.byKey(ValueKey('pending_scheduled_${sueldo.id}'));
      expect(sueldoTile, findsOneWidget);
    },
  );

  testWidgets('cuota Nevera 0/12 -> pagar cuota -> 1/12 y badge vencido', (
    WidgetTester tester,
  ) async {
    final container = await mountUnlockedApp(tester);
    final repo = container.read(financesRepositoryProvider)!;
    final bank = (await repo.listBanks()).single;
    final now = DateTime.now();

    // Si hoy no es día 1, agregar un fijo con día anterior para ver "vencido".
    if (now.day > 1) {
      await repo.createScheduledItem(
        kind: 'fixed_expense',
        bankId: bank.id,
        name: 'Alquiler',
        amountCents: 10000,
        dayOfMonth: now.day - 1,
      );
    }

    await openScheduledFromSettings(tester);
    await tester.tap(find.text('Cuotas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('scheduled_name_field')),
      'Nevera',
    );
    await tester.enterText(amountInput(), '50');
    await tester.enterText(
      find.byKey(const ValueKey('scheduled_total_field')),
      '12',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Nevera'), findsOneWidget);
    expect(find.textContaining('0/12 cuotas'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();
    // Dejar expirar el SnackBar de "Programado creado." antes de pulsar.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    if (now.day > 1) {
      expect(find.text('vencido'), findsOneWidget);
    }
    expect(find.text('Cuotas activas'), findsOneWidget);
    expect(find.text('Nevera'), findsOneWidget);
    expect(find.text('0/12'), findsOneWidget);
    expect(find.text('Pagar cuota 1'), findsOneWidget);
    expect(find.textContaining('Faltan'), findsOneWidget);

    await tester.tap(find.text('Pagar cuota 1'));
    await tester.pumpAndSettle();
    expect(find.text('Pagar cuota 1'), findsWidgets);
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();

    expect(find.text('1/12'), findsOneWidget);
    expect(find.text('Pagar cuota 2'), findsOneWidget);
    expect(find.text('0/12'), findsNothing);

    final txs = await repo.listTransactions();
    expect(txs.where((t) => t.installmentNumber == 1), hasLength(1));
  });

  testWidgets('long-press en Programados: editar, desactivar y eliminar', (
    WidgetTester tester,
  ) async {
    final container = await mountUnlockedApp(tester);
    final repo = container.read(financesRepositoryProvider)!;
    final bank = (await repo.listBanks()).single;
    await repo.createScheduledItem(
      kind: 'fixed_expense',
      bankId: bank.id,
      name: 'Internet',
      amountCents: 3000,
      dayOfMonth: 15,
    );

    await openScheduledFromSettings(tester);
    await tester.pumpAndSettle();
    final item = (await repo.listScheduledItems()).single;
    expect(find.text('Internet'), findsOneWidget);

    // Editar nombre, monto y día.
    await tester.longPress(find.text('Internet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('scheduled_name_field')),
      'Internet fibra',
    );
    await tester.enterText(amountInput(), '45');
    await tester.enterText(
      find.byKey(const ValueKey('scheduled_day_field')),
      '20',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Internet fibra'), findsOneWidget);
    final edited = await repo.getScheduledItem(item.id);
    expect(edited?.name, 'Internet fibra');
    expect(edited?.amountCents, 4500);
    expect(edited?.dayOfMonth, 20);

    // Desactivar desde long-press.
    await tester.longPress(find.text('Internet fibra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desactivar'));
    await tester.pumpAndSettle();
    expect(find.text('Inactivo'), findsOneWidget);
    expect((await repo.getScheduledItem(item.id))?.isActive, isFalse);

    // Eliminar desde long-press + confirmación.
    await tester.longPress(find.text('Internet fibra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();

    expect(find.text('Internet fibra'), findsNothing);
    expect(await repo.getScheduledItem(item.id), isNull);
  });
}

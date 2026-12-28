import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/ui/screens/root_shell.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:arca/l10n/generated/app_localizations.dart';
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

  testWidgets('Home, Movimientos y Ajustes no desbordan con textScaler 1.5', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );

    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(
      name: 'Perfil de prueba',
      pin: '123456',
    );
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    final repo = container.read(financesRepositoryProvider)!;

    final bank = await repo.createBank(
      name: 'Banco Nacional de Ahorro y Crédito',
      currency: 'USD',
      initialBalanceCents: 500000,
    );
    final categories = await repo.listCategories(direction: 'expense');
    final comida = categories.firstWhere((c) => c.name == 'Comida');
    final now = DateTime.now();
    for (var i = 0; i < 4; i++) {
      await repo.createTransaction(
        direction: 'expense',
        bankId: bank.id,
        categoryId: comida.id,
        amountCents: 123456 + i * 100,
        date: now,
        description:
            'Compra muy larga en el supermercado del centro comercial $i',
        note:
            'Nota larga para comprobar que el texto se ajusta sin desbordar $i',
      );
    }
    await repo.createSavingsGoal(
      name: 'Ahorro para un viaje largo alrededor del mundo',
      targetCents: 1000000,
      bankId: bank.id,
    );
    await repo.createScheduledItem(
      kind: 'fixed_expense',
      bankId: bank.id,
      categoryId: comida.id,
      name: 'Servicio de internet de fibra óptica con nombre muy largo',
      amountCents: 3000,
      dayOfMonth: 5,
    );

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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: const RootShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Home con textScaler 1.5');

    await tester.tap(find.text('Movimientos'));
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Movimientos con textScaler 1.5',
    );

    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Ajustes con textScaler 1.5',
    );
  });
}

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/ui/screens/home_screen.dart';
import 'package:arca/features/finances/ui/screens/products_screen.dart';
import 'package:arca/features/finances/ui/screens/sale_form_screen.dart';
import 'package:arca/features/finances/ui/screens/settings_screen.dart';
import 'package:arca/features/finances/ui/screens/transactions_screen.dart';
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

  Future<void> seedData(ProviderContainer container, String profileType) async {
    final repo = container.read(financesRepositoryProvider)!;
    final banks = await repo.listBanks();
    final bank = banks.isNotEmpty
        ? banks.first
        : await repo.createBank(
            name: 'Banco Nacional de Ahorro',
            currency: 'USD',
            initialBalanceCents: 500000,
          );
    final categories = await repo.listCategories(direction: 'expense');
    final comida = categories.firstWhere(
      (c) => c.name == 'Comida',
      orElse: () => categories.first,
    );
    final now = DateTime.now();
    for (var i = 0; i < 3; i++) {
      await repo.createTransaction(
        direction: 'expense',
        bankId: bank.id,
        categoryId: comida.id,
        amountCents: 123456 + i * 100,
        date: now,
        description: 'Compra larga en el supermercado del centro $i',
        note: 'Nota larga para probar el ajuste de texto $i',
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
    if (profileType == 'business') {
      for (var i = 0; i < 3; i++) {
        final id = await repo.createProduct(
          name: 'Producto con nombre muy largo para la tienda $i',
          sku: 'SKU-000$i',
          costCents: 1000,
          priceCents: 2500,
          minStock: 1,
        );
        await repo.addMovement(
          productId: id,
          type: 'in',
          quantity: 10,
          unitCostCents: 1000,
        );
      }
      await repo.createCustomer(name: 'Cliente con nombre muy largo');
      await repo.createSupplier(name: 'Proveedor con nombre muy largo');
      await repo.createTemplate(
        name: 'Plantilla con nombre muy largo',
        direction: 'expense',
        bankId: bank.id,
        categoryId: comida.id,
        amountCents: 5000,
      );
    }
  }

  Future<void> checkScreen(
    WidgetTester tester,
    Widget screen, {
    String profileType = 'personal',
  }) async {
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
      name: 'A11y smoke',
      pin: '123456',
      profileType: profileType,
    );
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    await seedData(container, profileType);

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      container.dispose();
      await db.close();
    });

    final overflowErrors = <String>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final message = details.exceptionAsString();
      if (message.contains('overflowed')) {
        overflowErrors.add(message);
      } else {
        previousOnError?.call(details);
      }
    };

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
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
    FlutterError.onError = previousOnError;
    expect(
      overflowErrors,
      isEmpty,
      reason: 'Overflow con textScaler 2.0 en ${screen.runtimeType}',
    );
  }

  testWidgets('HomeScreen sin overflow con textScaler 2.0', (
    WidgetTester tester,
  ) async {
    await checkScreen(tester, const HomeScreen());
  });

  testWidgets('TransactionsScreen sin overflow con textScaler 2.0', (
    WidgetTester tester,
  ) async {
    await checkScreen(tester, const TransactionsScreen());
  });

  testWidgets('ProductsScreen sin overflow con textScaler 2.0', (
    WidgetTester tester,
  ) async {
    await checkScreen(tester, const ProductsScreen(), profileType: 'business');
  });

  testWidgets('SaleFormScreen sin overflow con textScaler 2.0', (
    WidgetTester tester,
  ) async {
    await checkScreen(tester, const SaleFormScreen(), profileType: 'business');
  });

  testWidgets('SettingsScreen sin overflow con textScaler 2.0', (
    WidgetTester tester,
  ) async {
    await checkScreen(tester, const SettingsScreen());
  });
}

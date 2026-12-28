import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:arca/l10n/l10n.dart';
import 'package:arca/main.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_VE', null);
    await initializeDateFormatting('en_US', null);
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  Future<void> pumpApp(WidgetTester tester, List<Locale> locales) async {
    tester.platformDispatcher.localeTestValue = locales.first;
    tester.platformDispatcher.localesTestValue = locales;
    addTearDown(() {
      tester.platformDispatcher.clearLocaleTestValue();
      tester.platformDispatcher.clearLocalesTestValue();
      L10n.update(null);
    });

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
  }

  testWidgets('inglés es el idioma por defecto para locales no soportados', (
    WidgetTester tester,
  ) async {
    expect(AppLocalizations.supportedLocales, contains(const Locale('en')));
    expect(AppLocalizations.supportedLocales, contains(const Locale('es')));

    await pumpApp(tester, const [Locale('en', 'US')]);
    expect(find.text('Welcome to Arca'), findsOneWidget);
    expect(find.text('Bienvenido a Arca'), findsNothing);
  });

  testWidgets('un locale no soportado cae a inglés', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, const [Locale('fr', 'FR')]);
    expect(find.text('Welcome to Arca'), findsOneWidget);
    expect(find.text('Bienvenido a Arca'), findsNothing);
  });

  testWidgets('español se usa cuando el dispositivo está en español', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, const [Locale('es', 'VE')]);
    expect(find.text('Bienvenido a Arca'), findsOneWidget);
    expect(find.text('Welcome to Arca'), findsNothing);
  });
}

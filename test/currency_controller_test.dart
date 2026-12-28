import 'dart:convert';

import 'package:arca/core/currency/currency.dart';
import 'package:arca/core/currency/exchange_rate_service.dart';
import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/state/currency_controller.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> unlockWithService(ExchangeRateService service) async {
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        exchangeRateServiceProvider.overrideWithValue(service),
      ],
    );
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'Tester', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
  }

  test(
    'refreshRates actualiza estado, convierte y guarda moneda preferida',
    () async {
      final client = MockClient((request) async {
        if (request.url.toString() == ExchangeRateService.dolarApiUsdUrl) {
          return http.Response(
            jsonEncode({
              'fuente': 'oficial',
              'promedio': 36.5,
              'moneda': 'VES',
            }),
            200,
          );
        }
        return http.Response('', 404);
      });
      final service = ExchangeRateService(db: db, client: client);
      await unlockWithService(service);

      final ok = await container
          .read(currencyControllerProvider.notifier)
          .refreshRates();
      expect(ok, isTrue);

      final state = container.read(currencyControllerProvider);
      expect(state.errorMessage, isNull);
      expect(state.refreshing, isFalse);
      expect(state.rateFor('USD'), 1.0);
      expect(state.rateFor('VES'), 36.5);
      expect(state.rateFor('EUR'), isNull);

      // Con VES como moneda preferida por defecto, 100 Bs -> 100 Bs.
      expect(state.convertToPreferred(10000, from: 'VES'), 10000);
      expect(state.convertToPreferred(1000, from: 'USD'), 36500);

      await container
          .read(currencyControllerProvider.notifier)
          .setPreferredCurrency(Currency.usd);
      final usdState = container.read(currencyControllerProvider);
      expect(usdState.preferredCurrency, Currency.usd);
      expect(usdState.convertToPreferred(10000, from: 'VES'), 274);
      expect(
        container
            .read(profileControllerProvider)
            .activeProfile
            ?.preferredCurrency,
        'USD',
      );
    },
  );

  test('refreshRates fallido conserva tasas previas y expone error', () async {
    final failing = ExchangeRateService(
      db: db,
      client: MockClient((_) async => http.Response('', 500)),
    );
    await unlockWithService(failing);

    final ok = await container
        .read(currencyControllerProvider.notifier)
        .refreshRates();
    expect(ok, isFalse);
    final state = container.read(currencyControllerProvider);
    expect(state.errorMessage, contains('BCV'));
    expect(state.rateFor('USD'), 1.0);

    await container
        .read(currencyControllerProvider.notifier)
        .saveManualRate(currency: 'VES', rateToBase: 38.0);
    final manual = container.read(currencyControllerProvider);
    expect(manual.rateFor('VES'), 38.0);
    expect(manual.errorMessage, isNull);
  });
}

import 'dart:convert';

import 'package:arca/core/currency/currency.dart';
import 'package:arca/core/currency/exchange_rate_service.dart';
import 'package:arca/core/database/app_database.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('Currency.fromCode reconoce códigos y cae a USD por defecto', () {
    expect(Currency.fromCode('USD'), Currency.usd);
    expect(Currency.fromCode('VES'), Currency.ves);
    expect(Currency.fromCode('EUR'), Currency.eur);
    expect(Currency.fromCode('DESCONOCIDA'), Currency.usd);
    expect(Currency.ves.symbol, 'Bs');
    expect(Currency.eur.displayName, 'Euro');
  });

  test('convertCents convierte usando tasas por 1 USD', () {
    final rates = {'VES': 36.5, 'EUR': 0.9};

    // 10 USD -> 365 VES.
    expect(
      convertCents(cents: 1000, from: 'USD', to: 'VES', ratesPerUsd: rates),
      36500,
    );
    // 365 VES -> 10 USD.
    expect(
      convertCents(cents: 36500, from: 'VES', to: 'USD', ratesPerUsd: rates),
      1000,
    );
    // 10 USD -> 9 EUR.
    expect(
      convertCents(cents: 1000, from: 'USD', to: 'EUR', ratesPerUsd: rates),
      900,
    );
    // Misma moneda no requiere tasa.
    expect(
      convertCents(cents: 1234, from: 'VES', to: 'VES', ratesPerUsd: const {}),
      1234,
    );
    expect(canConvert(from: 'USD', to: 'VES', ratesPerUsd: rates), isTrue);
    expect(canConvert(from: 'USD', to: 'EUR', ratesPerUsd: const {}), isFalse);
    // QA-1 B7: sin tasa devuelve null en lugar de asumir 1.0 o lanzar.
    expect(
      convertCents(cents: 1000, from: 'USD', to: 'VES', ratesPerUsd: const {}),
      isNull,
    );
    expect(
      convertCents(
        cents: 1000,
        from: 'VES',
        to: 'EUR',
        ratesPerUsd: const {'VES': 36.5},
      ),
      isNull,
    );
  });

  test('refreshRates obtiene BCV y EUR desde DolarAPI y los guarda', () async {
    final client = MockClient((request) async {
      if (request.url.toString() == ExchangeRateService.dolarApiUsdUrl) {
        return http.Response(
          jsonEncode({
            'fuente': 'oficial',
            'nombre': 'Dólar',
            'compra': 36.0,
            'venta': 37.0,
            'promedio': 36.5,
            'moneda': 'VES',
          }),
          200,
        );
      }
      if (request.url.toString() == ExchangeRateService.dolarApiEurUrl) {
        return http.Response(
          jsonEncode({
            'fuente': 'oficial',
            'nombre': 'Euro',
            'compra': 41.0,
            'venta': 43.0,
            'promedio': 42.0,
            'moneda': 'VES',
          }),
          200,
        );
      }
      return http.Response('no encontrado', 404);
    });
    final service = ExchangeRateService(db: db, client: client);

    final rates = await service.refreshRates();
    expect(rates['USD'], 1.0);
    expect(rates['VES'], 36.5);
    expect(rates['EUR'], closeTo(36.5 / 42.0, 0.0001));

    // USD no se almacena en exchange_rates.
    final rows = await db.select(db.exchangeRates).get();
    expect(rows, hasLength(2));
    expect(rows.where((r) => r.currency == 'USD'), isEmpty);
    expect(rows.every((r) => r.source == 'dolarapi'), isTrue);

    final latest = await service.latestRates();
    expect(latest['VES']!.rateToBase, 36.5);
    expect(await service.rateFor('USD'), 1.0);
    expect(await service.rateFor('VES'), 36.5);
    // QA-1 B7: moneda sin tasa cacheada devuelve null (no 1.0).
    expect(await service.rateFor('EUR2'), isNull);
    expect(await service.hasRate('USD'), isTrue);
    expect(await service.hasRate('VES'), isTrue);
    expect(await service.hasRate('EUR2'), isFalse);
  });

  test('refreshRates usa PyDolarVE como respaldo si falla DolarAPI', () async {
    final client = MockClient((request) async {
      if (request.url.toString() == ExchangeRateService.pyDolarVeBcvUrl) {
        return http.Response(
          jsonEncode({
            'monitor': {'title': 'BCV'},
            'current': {'monitor': 'bcv', 'value': 36.75},
          }),
          200,
        );
      }
      return http.Response('error', 500);
    });
    final service = ExchangeRateService(db: db, client: client);

    final rates = await service.refreshRates();
    expect(rates['VES'], 36.75);
    final rows = await db.select(db.exchangeRates).get();
    expect(rows, hasLength(1));
    expect(rows.single.source, 'pydolarve');
  });

  test('refreshRates lanza ProfileException si no hay red', () async {
    final client = MockClient((request) async => http.Response('error', 500));
    final service = ExchangeRateService(db: db, client: client);

    await expectLater(
      service.refreshRates(),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'userMessage',
          contains('BCV'),
        ),
      ),
    );
  });

  test('saveManualRate guarda tasa manual y valida entradas', () async {
    final service = ExchangeRateService(
      db: db,
      client: MockClient((_) async => http.Response('', 500)),
    );

    await service.saveManualRate(currency: 'ves', rateToBase: 40.0);
    final latest = await service.latestRates();
    expect(latest['VES']!.rateToBase, 40.0);
    expect(latest['VES']!.source, 'manual');

    // Una tasa posterior reemplaza a la anterior como última vigente.
    await service.saveManualRate(currency: 'VES', rateToBase: 41.5);
    final updated = await service.latestRateRow('VES');
    expect(updated!.rateToBase, 41.5);

    await expectLater(
      service.saveManualRate(currency: 'USD', rateToBase: 2),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      service.saveManualRate(currency: 'VES', rateToBase: 0),
      throwsA(isA<ProfileException>()),
    );
  });
}

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../features/profiles/profile_controller.dart';
import '../database/app_database.dart';

/// Provider global del servicio de tasas de cambio (QA-2 B12: definido aquí
/// para que `currency_controller.dart` no dependa directamente de `databaseProvider`).
final exchangeRateServiceProvider = Provider<ExchangeRateService>((ref) {
  final db = ref.watch(databaseProvider);
  final service = ExchangeRateService(db: db);
  ref.onDispose(service.dispose);
  return service;
});

/// Servicio de tasas de cambio con caché local en `exchange_rates`.
///
/// Convención: `rateToBase` expresa cuántas unidades de la moneda equivalen
/// a 1 USD. Por ejemplo, si 1 USD = 36,50 VES entonces `rateToBase = 36.5`.
/// USD siempre tiene tasa 1.0 y nunca se guarda en la base de datos.
class ExchangeRateService {
  static const String baseCurrency = 'USD';
  static const String dolarApiUsdUrl =
      'https://ve.dolarapi.com/v1/dolares/oficial';
  static const String dolarApiEurUrl =
      'https://ve.dolarapi.com/v1/euros/oficial';
  static const String pyDolarVeBcvUrl =
      'https://pydolarve.org/api/v1/dollar?monitor=bcv';

  final AppDatabase db;
  final Duration timeout;
  final http.Client _client;
  final bool _ownsClient;

  ExchangeRateService({
    required this.db,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null;

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Tasa vigente para [currency]; USD siempre devuelve 1.0.
  ///
  /// Devuelve `null` si no hay tasa cacheada/configurada para la moneda
  /// (QA-1 B7: nunca asumir una tasa implícita 1.0).
  Future<double?> rateFor(String currency) async {
    final code = currency.trim().toUpperCase();
    if (code == baseCurrency) return 1.0;
    final row = await latestRateRow(code);
    final rate = row?.rateToBase;
    if (rate == null || !rate.isFinite || rate <= 0) return null;
    return rate;
  }

  /// Indica si [currency] tiene una tasa válida disponible en caché (USD = true).
  Future<bool> hasRate(String currency) async =>
      (await rateFor(currency)) != null;

  /// Última tasa almacenada para [currency] (o null si no existe).
  Future<ExchangeRate?> latestRateRow(String currency) {
    final code = currency.trim().toUpperCase();
    if (code == baseCurrency) return Future.value(null);
    return _latestRatesByCurrency().then((map) => map[code]);
  }

  /// Devuelve la última tasa por moneda (sin incluir USD).
  Future<Map<String, ExchangeRate>> latestRates() => _latestRatesByCurrency();

  /// Tasas cacheadas normalizadas por 1 USD (incluye USD = 1.0) (QA-2 B12).
  Future<Map<String, double>> loadCachedRates() async {
    final rows = await _latestRatesByCurrency();
    return {
      baseCurrency: 1.0,
      for (final entry in rows.entries) entry.key: entry.value.rateToBase,
    };
  }

  /// Última fecha de actualización entre las tasas cacheadas (QA-2 B12).
  Future<DateTime?> lastFetchTime() async {
    final rows = await _latestRatesByCurrency();
    DateTime? latest;
    for (final row in rows.values) {
      if (latest == null || row.fetchedAt.isAfter(latest)) {
        latest = row.fetchedAt;
      }
    }
    return latest;
  }

  Future<Map<String, ExchangeRate>> _latestRatesByCurrency() async {
    try {
      final rows =
          await (db.select(db.exchangeRates)..orderBy([
                (r) => OrderingTerm.desc(r.fetchedAt),
                (r) => OrderingTerm.desc(r.id),
              ]))
              .get();
      final latest = <String, ExchangeRate>{};
      for (final row in rows) {
        final code = row.currency.toUpperCase();
        if (code == baseCurrency) continue;
        latest.putIfAbsent(code, () => row);
      }
      return latest;
    } catch (e) {
      throw ProfileException(
        'No se pudieron cargar las tasas de cambio.',
        cause: e,
      );
    }
  }

  /// Consulta las tasas en línea (dolarapi con respaldo en pydolarve), las
  /// guarda en la base local y devuelve las tasas obtenidas (incluye USD=1).
  Future<Map<String, double>> refreshRates() async {
    final fetched = <String, ({double rate, String source})>{};

    final ves = await _fetchVesRate();
    if (ves != null) fetched['VES'] = ves;

    if (ves != null) {
      final eur = await _fetchEurRate(vesPerUsd: ves.rate);
      if (eur != null) fetched['EUR'] = eur;
    }

    if (fetched.isEmpty) {
      throw const ProfileException(
        'No se pudieron obtener las tasas del BCV. Revisa tu conexión o '
        'ingresa una tasa manual.',
      );
    }

    final now = DateTime.now();
    try {
      await db.transaction(() async {
        for (final entry in fetched.entries) {
          await db
              .into(db.exchangeRates)
              .insert(
                ExchangeRatesCompanion.insert(
                  currency: entry.key,
                  rateToBase: entry.value.rate,
                  fetchedAt: now,
                  source: entry.value.source,
                ),
              );
        }
      });
    } catch (e) {
      throw ProfileException(
        'No se pudieron guardar las tasas de cambio.',
        cause: e,
      );
    }

    return {
      baseCurrency: 1.0,
      for (final entry in fetched.entries) entry.key: entry.value.rate,
    };
  }

  /// Guarda una tasa ingresada manualmente para [currency].
  Future<void> saveManualRate({
    required String currency,
    required double rateToBase,
  }) async {
    final code = currency.trim().toUpperCase();
    if (code == baseCurrency) {
      throw const ProfileException(
        'El dólar siempre tiene tasa 1,00 y no requiere configuración.',
      );
    }
    if (code.isEmpty) {
      throw const ProfileException('Selecciona una moneda válida.');
    }
    if (!rateToBase.isFinite || rateToBase <= 0) {
      throw const ProfileException(
        'La tasa debe ser un número mayor que cero.',
      );
    }
    try {
      await db
          .into(db.exchangeRates)
          .insert(
            ExchangeRatesCompanion.insert(
              currency: code,
              rateToBase: rateToBase,
              fetchedAt: DateTime.now(),
              source: 'manual',
            ),
          );
    } catch (e) {
      throw ProfileException('No se pudo guardar la tasa manual.', cause: e);
    }
  }

  Future<({double rate, String source})?> _fetchVesRate() async {
    final fromDolarApi = await _fetchDolarApiVes();
    if (fromDolarApi != null) {
      return (rate: fromDolarApi, source: 'dolarapi');
    }
    final fromPyDolar = await _fetchPyDolarVe();
    if (fromPyDolar != null) {
      return (rate: fromPyDolar, source: 'pydolarve');
    }
    return null;
  }

  Future<double?> _fetchDolarApiVes() async {
    final data = await _getJson(dolarApiUsdUrl);
    if (data == null) return null;
    return _extractRate(data);
  }

  Future<double?> _fetchPyDolarVe() async {
    final data = await _getJson(pyDolarVeBcvUrl);
    if (data == null) return null;
    return _extractRate(data);
  }

  Future<({double rate, String source})?> _fetchEurRate({
    required double vesPerUsd,
  }) async {
    final data = await _getJson(dolarApiEurUrl);
    if (data == null) return null;
    final value = _extractRate(data);
    if (value == null) return null;
    final currencyQuote = _extractQuoteCurrency(data);
    // Si la cotización es en VES (1 EUR = X VES), convertir a EUR por USD.
    if (currencyQuote == 'VES' || value > 5) {
      if (vesPerUsd <= 0) return null;
      final eurPerUsd = vesPerUsd / value;
      if (!eurPerUsd.isFinite || eurPerUsd <= 0) return null;
      return (rate: eurPerUsd, source: 'dolarapi');
    }
    return (rate: value, source: 'dolarapi');
  }

  Future<Map<String, dynamic>?> _getJson(String url) async {
    try {
      final response = await _client
          .get(
            Uri.parse(url),
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'ArcaApp/1.0',
            },
          )
          .timeout(timeout);
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is List && decoded.isNotEmpty) {
        final first = decoded.first;
        if (first is Map<String, dynamic>) return first;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  double? _extractRate(Map<String, dynamic> json) {
    // dolarapi: promedio | venta | compra.
    for (final key in const ['promedio', 'venta', 'compra']) {
      final parsed = _toPositiveDouble(json[key]);
      if (parsed != null) return parsed;
    }
    // pydolarve: current.value (o value directo).
    final current = json['current'];
    if (current is Map<String, dynamic>) {
      for (final key in const ['value', 'price', 'rate']) {
        final parsed = _toPositiveDouble(current[key]);
        if (parsed != null) return parsed;
      }
    }
    for (final key in const ['value', 'price', 'rate', 'promedio']) {
      final parsed = _toPositiveDouble(json[key]);
      if (parsed != null) return parsed;
    }
    return null;
  }

  String? _extractQuoteCurrency(Map<String, dynamic> json) {
    final raw = json['moneda'] ?? json['currency'];
    if (raw is String && raw.trim().isNotEmpty) {
      return raw.trim().toUpperCase();
    }
    return null;
  }

  double? _toPositiveDouble(Object? value) {
    double? parsed;
    if (value is num) {
      parsed = value.toDouble();
    } else if (value is String) {
      final cleaned = value.trim().replaceAll(',', '.');
      parsed = double.tryParse(cleaned);
    }
    if (parsed == null || !parsed.isFinite || parsed <= 0) return null;
    return parsed;
  }
}

/// Convierte [cents] de [from] a [to] usando tasas por USD.
/// Devuelve `null` si falta alguna tasa (QA-1 B7).
int? convertCents({
  required int cents,
  required String from,
  required String to,
  required Map<String, double> ratesPerUsd,
}) {
  final fromCode = from.trim().toUpperCase();
  final toCode = to.trim().toUpperCase();
  if (fromCode == toCode) return cents;

  double? rateOf(String code) {
    if (code == ExchangeRateService.baseCurrency) return 1.0;
    final direct = ratesPerUsd[code];
    if (direct == null || !direct.isFinite || direct <= 0) return null;
    return direct;
  }

  final fromRate = rateOf(fromCode);
  if (fromRate == null) return null;
  final toRate = rateOf(toCode);
  if (toRate == null) return null;
  return (cents / fromRate * toRate).round();
}

/// Indica si se puede convertir entre dos monedas con las tasas dadas.
bool canConvert({
  required String from,
  required String to,
  required Map<String, double> ratesPerUsd,
}) {
  final fromCode = from.trim().toUpperCase();
  final toCode = to.trim().toUpperCase();
  if (fromCode == toCode) return true;
  bool hasRate(String code) {
    if (code == ExchangeRateService.baseCurrency) return true;
    final rate = ratesPerUsd[code];
    return rate != null && rate.isFinite && rate > 0;
  }

  return hasRate(fromCode) && hasRate(toCode);
}

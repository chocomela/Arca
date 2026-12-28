import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/currency/currency.dart';
import '../../../../core/currency/exchange_rate_service.dart';
import '../../../../core/database/app_database.dart';
import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';

export '../../../../core/currency/exchange_rate_service.dart'
    show exchangeRateServiceProvider;

final currencyControllerProvider =
    NotifierProvider<CurrencyController, CurrencyState>(CurrencyController.new);

@immutable
class CurrencyState {
  final Currency preferredCurrency;
  final Map<String, ExchangeRate> rates;
  final bool loading;
  final bool refreshing;
  final String? errorMessage;

  const CurrencyState({
    this.preferredCurrency = Currency.ves,
    this.rates = const {},
    this.loading = false,
    this.refreshing = false,
    this.errorMessage,
  });

  /// Tasas normalizadas por 1 USD (incluye USD = 1.0).
  Map<String, double> get ratesPerUsd => {
    ExchangeRateService.baseCurrency: 1.0,
    for (final entry in rates.entries) entry.key: entry.value.rateToBase,
  };

  double? rateFor(String currency) {
    final code = currency.trim().toUpperCase();
    if (code == ExchangeRateService.baseCurrency) return 1.0;
    return rates[code]?.rateToBase;
  }

  bool hasRateFor(String currency) {
    final code = currency.trim().toUpperCase();
    if (code == ExchangeRateService.baseCurrency) return true;
    final rate = rates[code]?.rateToBase;
    return rate != null && rate.isFinite && rate > 0;
  }

  DateTime? get lastUpdatedAt {
    DateTime? latest;
    for (final row in rates.values) {
      if (latest == null || row.fetchedAt.isAfter(latest)) {
        latest = row.fetchedAt;
      }
    }
    return latest;
  }

  String? get lastSource {
    DateTime? latest;
    String? source;
    for (final row in rates.values) {
      if (latest == null || row.fetchedAt.isAfter(latest)) {
        latest = row.fetchedAt;
        source = row.source;
      }
    }
    return source;
  }

  /// Convierte [cents] desde [from] hacia la moneda preferida del perfil.
  /// Devuelve null si falta alguna tasa.
  int? convertToPreferred(int cents, {required String from}) {
    final fromCode = from.trim().toUpperCase();
    final target = preferredCurrency.code;
    if (fromCode == target) return cents;
    if (!canConvert(from: fromCode, to: target, ratesPerUsd: ratesPerUsd)) {
      return null;
    }
    final converted = convertCents(
      cents: cents,
      from: fromCode,
      to: target,
      ratesPerUsd: ratesPerUsd,
    );
    return converted;
  }

  CurrencyState copyWith({
    Currency? preferredCurrency,
    Map<String, ExchangeRate>? rates,
    bool? loading,
    bool? refreshing,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CurrencyState(
      preferredCurrency: preferredCurrency ?? this.preferredCurrency,
      rates: rates ?? this.rates,
      loading: loading ?? this.loading,
      refreshing: refreshing ?? this.refreshing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CurrencyController extends Notifier<CurrencyState> {
  int _generation = 0;

  ExchangeRateService get _service => ref.read(exchangeRateServiceProvider);

  @override
  CurrencyState build() {
    ref.listen<ProfileControllerState>(profileControllerProvider, (
      previous,
      next,
    ) {
      final nextPreferred = Currency.fromCode(
        next.activeProfile?.preferredCurrency ?? 'VES',
      );
      if (nextPreferred != state.preferredCurrency) {
        state = state.copyWith(preferredCurrency: nextPreferred);
      }
    });
    final rawPreferred =
        ref.read(profileControllerProvider).activeProfile?.preferredCurrency ??
        'VES';
    final preferred = Currency.fromCode(rawPreferred);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);
    Future.microtask(() => _loadCached(gen));
    return CurrencyState(preferredCurrency: preferred, loading: true);
  }

  Future<void> _loadCached(int gen) async {
    try {
      final rows = await _service.latestRates();
      if (_generation != gen) return;
      state = state.copyWith(
        rates: rows,
        loading: false,
        refreshing: false,
        clearError: true,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        refreshing: false,
        errorMessage: e.userMessage,
      );
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        refreshing: false,
        errorMessage: 'No se pudieron cargar las tasas de cambio.',
      );
    }
  }

  Future<void> refresh() => _loadCached(_generation);

  /// Descarga tasas nuevas (BCV) y actualiza la caché local.
  /// Devuelve true si se actualizaron correctamente.
  Future<bool> refreshRates() async {
    final gen = ++_generation;
    state = state.copyWith(refreshing: true, loading: false, clearError: true);
    try {
      await _service.refreshRates();
      final rows = await _service.latestRates();
      if (_generation != gen) return true;
      state = state.copyWith(
        rates: rows,
        refreshing: false,
        loading: false,
        clearError: true,
      );
      return true;
    } on ProfileException catch (e) {
      if (_generation == gen) {
        state = state.copyWith(
          refreshing: false,
          loading: false,
          errorMessage: e.userMessage,
        );
      }
      return false;
    } catch (_) {
      if (_generation == gen) {
        state = state.copyWith(
          refreshing: false,
          loading: false,
          errorMessage: 'No se pudieron actualizar las tasas de cambio.',
        );
      }
      return false;
    }
  }

  Future<void> setPreferredCurrency(Currency currency) async {
    final repo = ref.read(financesRepositoryProvider);
    if (repo == null) {
      throw const ProfileException(
        'Debes desbloquear un perfil para realizar esta acción.',
      );
    }
    await repo.setPreferredCurrency(currency.code);
    state = state.copyWith(preferredCurrency: currency, clearError: true);
    await ref.read(profileControllerProvider.notifier).refreshProfiles();
  }

  Future<void> saveManualRate({
    required String currency,
    required double rateToBase,
  }) async {
    final gen = ++_generation;
    await _service.saveManualRate(currency: currency, rateToBase: rateToBase);
    final rows = await _service.latestRates();
    if (_generation == gen) {
      state = state.copyWith(rates: rows, clearError: true);
    }
  }
}

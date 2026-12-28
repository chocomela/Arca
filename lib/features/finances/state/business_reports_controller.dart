import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';

final businessReportsControllerProvider =
    NotifierProvider<BusinessReportsController, BusinessReportsState>(
      BusinessReportsController.new,
    );

@immutable
class BusinessReportsState {
  final List<
    ({int productId, String productName, int quantitySold, int revenueCents})
  >
  topByRevenue;
  final List<
    ({int productId, String productName, int quantitySold, int revenueCents})
  >
  topByQuantity;
  final List<
    ({
      int productId,
      String productName,
      int costCents,
      int priceCents,
      double unitMarginPercent,
      int soldQuantity,
      int totalRevenueCents,
      int estimatedMarginCents,
    })
  >
  margins;
  final List<
    ({String monthKey, int salesCents, int purchasesCents, int profitCents})
  >
  monthlyProfit;
  final List<
    ({int customerId, String customerName, int orderCount, int revenueCents})
  >
  topCustomers;
  final List<ProductView> slowMovers;
  final ({DateTime? from, DateTime? to}) filters;
  final bool loading;
  final String? error;

  const BusinessReportsState({
    this.topByRevenue = const [],
    this.topByQuantity = const [],
    this.margins = const [],
    this.monthlyProfit = const [],
    this.topCustomers = const [],
    this.slowMovers = const [],
    this.filters = (from: null, to: null),
    this.loading = false,
    this.error,
  });

  BusinessReportsState copyWith({
    List<
      ({int productId, String productName, int quantitySold, int revenueCents})
    >?
    topByRevenue,
    List<
      ({int productId, String productName, int quantitySold, int revenueCents})
    >?
    topByQuantity,
    List<
      ({
        int productId,
        String productName,
        int costCents,
        int priceCents,
        double unitMarginPercent,
        int soldQuantity,
        int totalRevenueCents,
        int estimatedMarginCents,
      })
    >?
    margins,
    List<
      ({String monthKey, int salesCents, int purchasesCents, int profitCents})
    >?
    monthlyProfit,
    List<
      ({int customerId, String customerName, int orderCount, int revenueCents})
    >?
    topCustomers,
    List<ProductView>? slowMovers,
    ({DateTime? from, DateTime? to})? filters,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return BusinessReportsState(
      topByRevenue: topByRevenue ?? this.topByRevenue,
      topByQuantity: topByQuantity ?? this.topByQuantity,
      margins: margins ?? this.margins,
      monthlyProfit: monthlyProfit ?? this.monthlyProfit,
      topCustomers: topCustomers ?? this.topCustomers,
      slowMovers: slowMovers ?? this.slowMovers,
      filters: filters ?? this.filters,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class BusinessReportsController extends Notifier<BusinessReportsState> {
  int _generation = 0;
  ({DateTime? from, DateTime? to}) _filters = (from: null, to: null);
  int _months = 6;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  BusinessReportsState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      _filters = (from: null, to: null);
      return const BusinessReportsState();
    }

    Future.microtask(() => _load(repo, gen, _filters, _months));
    return BusinessReportsState(loading: true, filters: _filters);
  }

  Future<void> _load(
    FinancesRepository repo,
    int gen,
    ({DateTime? from, DateTime? to}) filters,
    int months,
  ) async {
    try {
      final results = await Future.wait<dynamic>([
        repo.topProductsByRevenue(from: filters.from, to: filters.to),
        repo.topProductsByQuantity(from: filters.from, to: filters.to),
        repo.productMargins(from: filters.from, to: filters.to),
        repo.monthlyProfit(months: months),
        repo.topCustomersByRevenue(from: filters.from, to: filters.to),
        repo.slowMovingProducts(),
      ]);
      if (_generation != gen) return;
      state = state.copyWith(
        topByRevenue:
            results[0]
                as List<
                  ({
                    int productId,
                    String productName,
                    int quantitySold,
                    int revenueCents,
                  })
                >,
        topByQuantity:
            results[1]
                as List<
                  ({
                    int productId,
                    String productName,
                    int quantitySold,
                    int revenueCents,
                  })
                >,
        margins:
            results[2]
                as List<
                  ({
                    int productId,
                    String productName,
                    int costCents,
                    int priceCents,
                    double unitMarginPercent,
                    int soldQuantity,
                    int totalRevenueCents,
                    int estimatedMarginCents,
                  })
                >,
        monthlyProfit:
            results[3]
                as List<
                  ({
                    String monthKey,
                    int salesCents,
                    int purchasesCents,
                    int profitCents,
                  })
                >,
        topCustomers:
            results[4]
                as List<
                  ({
                    int customerId,
                    String customerName,
                    int orderCount,
                    int revenueCents,
                  })
                >,
        slowMovers: results[5] as List<ProductView>,
        filters: filters,
        loading: false,
        clearError: true,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        filters: filters,
        error: e.userMessage,
      );
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        filters: filters,
        error: 'No se pudieron cargar los reportes de negocio.',
      );
    }
  }

  Future<void> loadAll({DateTime? from, DateTime? to, int months = 6}) async {
    final repo = _repo;
    _months = months;
    _filters = (from: from, to: to);
    if (repo == null) return;
    final gen = _generation;
    state = state.copyWith(loading: true, filters: _filters, clearError: true);
    await _load(repo, gen, _filters, _months);
  }

  Future<void> setRange({DateTime? from, DateTime? to, int? months}) async {
    final repo = _repo;
    if (months != null) _months = months;
    _filters = (from: from?.toLocal(), to: to?.toLocal());
    if (repo == null) return;
    final gen = _generation;
    state = state.copyWith(loading: true, filters: _filters, clearError: true);
    await _load(repo, gen, _filters, _months);
  }

  Future<void> refresh() async {
    final repo = _repo;
    if (repo == null) return;
    await _load(repo, _generation, _filters, _months);
  }
}

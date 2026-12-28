import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';
import 'alerts_controller.dart';
import 'inventory_controller.dart';
import 'products_controller.dart';
import 'transactions_controller.dart';

final salesControllerProvider = NotifierProvider<SalesController, SalesState>(
  SalesController.new,
);

@immutable
class SalesFilters {
  final DateTime? from;
  final DateTime? to;
  final int? customerId;
  final bool onlyUnpaid;

  const SalesFilters({
    this.from,
    this.to,
    this.customerId,
    this.onlyUnpaid = false,
  });

  SalesFilters copyWith({
    DateTime? from,
    bool clearFrom = false,
    DateTime? to,
    bool clearTo = false,
    int? customerId,
    bool clearCustomerId = false,
    bool? onlyUnpaid,
  }) {
    return SalesFilters(
      from: clearFrom ? null : (from ?? this.from),
      to: clearTo ? null : (to ?? this.to),
      customerId: clearCustomerId ? null : (customerId ?? this.customerId),
      onlyUnpaid: onlyUnpaid ?? this.onlyUnpaid,
    );
  }
}

@immutable
class SalesState {
  final List<SaleView> sales;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool busy;
  final String? error;
  final SalesFilters filters;

  const SalesState({
    this.sales = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.busy = false,
    this.error,
    this.filters = const SalesFilters(),
  });

  /// Ventas pagadas (para el chip "Pagadas"; el repositorio filtra
  /// únicamente `onlyUnpaid`).
  List<SaleView> get paidSales =>
      sales.where((s) => s.isPaid).toList(growable: false);

  List<SaleView> get unpaidSales =>
      sales.where((s) => !s.isPaid).toList(growable: false);

  SaleView? byId(int? id) {
    if (id == null) return null;
    for (final sale in sales) {
      if (sale.id == id) return sale;
    }
    return null;
  }

  SalesState copyWith({
    List<SaleView>? sales,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? busy,
    String? error,
    bool clearError = false,
    SalesFilters? filters,
  }) {
    return SalesState(
      sales: sales ?? this.sales,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
      filters: filters ?? this.filters,
    );
  }
}

class SalesController extends Notifier<SalesState> {
  static const int pageSize = 30;

  int _generation = 0;
  int _offset = 0;
  SalesFilters _filters = const SalesFilters();

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  SalesState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      _offset = 0;
      _filters = const SalesFilters();
      return const SalesState();
    }

    Future.microtask(() => _load(repo, gen, _filters));
    return SalesState(loading: true, filters: _filters);
  }

  Future<void> _load(
    FinancesRepository repo,
    int gen,
    SalesFilters filters,
  ) async {
    _offset = 0;
    try {
      final page = await repo.listSales(
        from: filters.from,
        to: filters.to,
        customerId: filters.customerId,
        onlyUnpaid: filters.onlyUnpaid,
        limit: pageSize,
        offset: 0,
      );
      if (_generation != gen) return;
      _offset = page.items.length;
      state = state.copyWith(
        sales: page.items,
        loading: false,
        loadingMore: false,
        hasMore: page.hasMore,
        filters: filters,
        clearError: true,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        filters: filters,
        error: e.userMessage,
      );
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        filters: filters,
        error: 'No se pudieron cargar las ventas.',
      );
    }
  }

  Future<void> loadFirstPage({SalesFilters? filters}) =>
      loadAll(filters: filters);

  Future<void> loadAll({SalesFilters? filters}) async {
    final repo = _repo;
    if (repo == null) return;
    if (filters != null) _filters = filters;
    final gen = _generation;
    state = state.copyWith(
      loading: true,
      loadingMore: false,
      hasMore: false,
      filters: _filters,
      clearError: true,
    );
    await _load(repo, gen, _filters);
  }

  Future<void> setFilters({
    DateTime? from,
    bool clearFrom = false,
    DateTime? to,
    bool clearTo = false,
    int? customerId,
    bool clearCustomerId = false,
    bool? onlyUnpaid,
  }) async {
    _filters = _filters.copyWith(
      from: from,
      clearFrom: clearFrom,
      to: to,
      clearTo: clearTo,
      customerId: customerId,
      clearCustomerId: clearCustomerId,
      onlyUnpaid: onlyUnpaid,
    );
    await loadAll(filters: _filters);
  }

  Future<void> refresh() async {
    final repo = _repo;
    if (repo == null) return;
    state = state.copyWith(loading: true, clearError: true);
    await _load(repo, _generation, _filters);
  }

  Future<void> loadMore() async {
    final repo = _repo;
    if (repo == null || state.loading || state.loadingMore || !state.hasMore) {
      return;
    }
    final gen = _generation;
    final activeFilters = _filters;
    state = state.copyWith(loadingMore: true, clearError: true);
    try {
      final page = await repo.listSales(
        from: activeFilters.from,
        to: activeFilters.to,
        customerId: activeFilters.customerId,
        onlyUnpaid: activeFilters.onlyUnpaid,
        limit: pageSize,
        offset: _offset,
      );
      if (_generation != gen || _filters != activeFilters) return;
      _offset += page.items.length;
      final existingIds = state.sales.map((s) => s.id).toSet();
      final fresh = page.items
          .where((s) => !existingIds.contains(s.id))
          .toList(growable: false);
      state = state.copyWith(
        sales: [...state.sales, ...fresh],
        loadingMore: false,
        hasMore: page.hasMore,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(loadingMore: false, error: e.userMessage);
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loadingMore: false,
        error: 'No se pudieron cargar más ventas.',
      );
    }
  }

  Future<({int saleId, int transactionId})> createSale({
    required int bankId,
    int? customerId,
    required DateTime date,
    required List<({int productId, int quantity, int unitPriceCents})> lines,
    int taxCents = 0,
    bool isPaid = true,
    DateTime? paidDate,
    String? notes,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final result = await repo.createSale(
        bankId: bankId,
        customerId: customerId,
        date: date,
        lines: lines,
        taxCents: taxCents,
        isPaid: isPaid,
        paidDate: paidDate,
        notes: notes,
      );
      await refresh();
      _notifyStockChanged();
      await _refreshTransactions();
      return result;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> deleteSale(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteSale(id);
      await refresh();
      _notifyStockChanged();
      await _refreshTransactions();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> markPaid(int id, {DateTime? paidDate}) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.markSalePaid(id, paidDate: paidDate);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> markUnpaid(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.markSaleUnpaid(id);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  void _notifyStockChanged() {
    ref.invalidate(productsControllerProvider);
    ref.invalidate(inventoryControllerProvider);
  }

  Future<void> _refreshTransactions() async {
    try {
      final txCtrl = ref.read(transactionsControllerProvider.notifier);
      await txCtrl.refresh();
      await txCtrl.refreshHomeSummary();
      ref.invalidate(alertsProvider);
    } catch (_) {
      // El controlador de movimientos puede no estar montado en tests.
    }
  }

  FinancesRepository _requireRepo() {
    final repo = _repo;
    if (repo == null) {
      throw const ProfileException(
        'Debes desbloquear un perfil para realizar esta acción.',
      );
    }
    return repo;
  }
}

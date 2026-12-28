import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';
import 'alerts_controller.dart';
import 'inventory_controller.dart';
import 'products_controller.dart';
import 'transactions_controller.dart';

final purchasesControllerProvider =
    NotifierProvider<PurchasesController, PurchasesState>(
      PurchasesController.new,
    );

@immutable
class PurchasesFilters {
  final DateTime? from;
  final DateTime? to;
  final int? supplierId;
  final bool onlyUnpaid;

  const PurchasesFilters({
    this.from,
    this.to,
    this.supplierId,
    this.onlyUnpaid = false,
  });

  PurchasesFilters copyWith({
    DateTime? from,
    bool clearFrom = false,
    DateTime? to,
    bool clearTo = false,
    int? supplierId,
    bool clearSupplierId = false,
    bool? onlyUnpaid,
  }) {
    return PurchasesFilters(
      from: clearFrom ? null : (from ?? this.from),
      to: clearTo ? null : (to ?? this.to),
      supplierId: clearSupplierId ? null : (supplierId ?? this.supplierId),
      onlyUnpaid: onlyUnpaid ?? this.onlyUnpaid,
    );
  }
}

@immutable
class PurchasesState {
  final List<PurchaseView> purchases;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool busy;
  final String? error;
  final PurchasesFilters filters;

  const PurchasesState({
    this.purchases = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.busy = false,
    this.error,
    this.filters = const PurchasesFilters(),
  });

  List<PurchaseView> get paidPurchases =>
      purchases.where((p) => p.isPaid).toList(growable: false);

  List<PurchaseView> get unpaidPurchases =>
      purchases.where((p) => !p.isPaid).toList(growable: false);

  PurchaseView? byId(int? id) {
    if (id == null) return null;
    for (final purchase in purchases) {
      if (purchase.id == id) return purchase;
    }
    return null;
  }

  PurchasesState copyWith({
    List<PurchaseView>? purchases,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? busy,
    String? error,
    bool clearError = false,
    PurchasesFilters? filters,
  }) {
    return PurchasesState(
      purchases: purchases ?? this.purchases,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
      filters: filters ?? this.filters,
    );
  }
}

class PurchasesController extends Notifier<PurchasesState> {
  static const int pageSize = 30;

  int _generation = 0;
  int _offset = 0;
  PurchasesFilters _filters = const PurchasesFilters();

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  PurchasesState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      _offset = 0;
      _filters = const PurchasesFilters();
      return const PurchasesState();
    }

    Future.microtask(() => _load(repo, gen, _filters));
    return PurchasesState(loading: true, filters: _filters);
  }

  Future<void> _load(
    FinancesRepository repo,
    int gen,
    PurchasesFilters filters,
  ) async {
    _offset = 0;
    try {
      final page = await repo.listPurchases(
        from: filters.from,
        to: filters.to,
        supplierId: filters.supplierId,
        onlyUnpaid: filters.onlyUnpaid,
        limit: pageSize,
        offset: 0,
      );
      if (_generation != gen) return;
      _offset = page.items.length;
      state = state.copyWith(
        purchases: page.items,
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
        error: 'No se pudieron cargar las compras.',
      );
    }
  }

  Future<void> loadFirstPage({PurchasesFilters? filters}) =>
      loadAll(filters: filters);

  Future<void> loadAll({PurchasesFilters? filters}) async {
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
    int? supplierId,
    bool clearSupplierId = false,
    bool? onlyUnpaid,
  }) async {
    _filters = _filters.copyWith(
      from: from,
      clearFrom: clearFrom,
      to: to,
      clearTo: clearTo,
      supplierId: supplierId,
      clearSupplierId: clearSupplierId,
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
      final page = await repo.listPurchases(
        from: activeFilters.from,
        to: activeFilters.to,
        supplierId: activeFilters.supplierId,
        onlyUnpaid: activeFilters.onlyUnpaid,
        limit: pageSize,
        offset: _offset,
      );
      if (_generation != gen || _filters != activeFilters) return;
      _offset += page.items.length;
      final existingIds = state.purchases.map((p) => p.id).toSet();
      final fresh = page.items
          .where((p) => !existingIds.contains(p.id))
          .toList(growable: false);
      state = state.copyWith(
        purchases: [...state.purchases, ...fresh],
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
        error: 'No se pudieron cargar más compras.',
      );
    }
  }

  Future<({int purchaseId, int transactionId})> createPurchase({
    required int bankId,
    int? supplierId,
    required DateTime date,
    required List<({int productId, int quantity, int unitCostCents})> lines,
    int taxCents = 0,
    bool isPaid = true,
    DateTime? paidDate,
    String? notes,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final result = await repo.createPurchase(
        bankId: bankId,
        supplierId: supplierId,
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

  Future<void> deletePurchase(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deletePurchase(id);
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
      await repo.markPurchasePaid(id, paidDate: paidDate);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> markUnpaid(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.markPurchaseUnpaid(id);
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

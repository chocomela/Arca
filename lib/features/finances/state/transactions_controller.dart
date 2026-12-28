import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';
import 'alerts_controller.dart';
import 'banks_controller.dart';
import 'charts_controller.dart';

final transactionsControllerProvider =
    NotifierProvider<TransactionsController, TransactionsState>(
      TransactionsController.new,
    );

@immutable
class TransactionsState {
  final List<FinanceTransaction> items;
  final TransactionFilters filters;
  final HomeDashboardSummary? homeSummary;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool busy;
  final String? errorMessage;

  const TransactionsState({
    this.items = const [],
    this.filters = const TransactionFilters(),
    this.homeSummary,
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.busy = false,
    this.errorMessage,
  });

  TransactionsState copyWith({
    List<FinanceTransaction>? items,
    TransactionFilters? filters,
    HomeDashboardSummary? homeSummary,
    bool clearHomeSummary = false,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? busy,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TransactionsState(
      items: items ?? this.items,
      filters: filters ?? this.filters,
      homeSummary: clearHomeSummary ? null : (homeSummary ?? this.homeSummary),
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      busy: busy ?? this.busy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class TransactionsController extends Notifier<TransactionsState> {
  static const int pageSize = 30;
  int _generation = 0;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  TransactionsState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      return const TransactionsState();
    }

    const initialFilters = TransactionFilters();
    Future.microtask(() => _loadAll(repo, gen, initialFilters));
    return const TransactionsState(loading: true);
  }

  Future<void> _loadAll(
    FinancesRepository repo,
    int gen,
    TransactionFilters filters,
  ) async {
    try {
      final results = await Future.wait([
        repo.listTransactions(filters: filters, limit: pageSize, offset: 0),
        repo.getHomeSummary(DateTime.now()),
      ]);
      if (_generation != gen) return;

      final list = results[0] as List<FinanceTransaction>;
      final summary = results[1] as HomeDashboardSummary;
      state = state.copyWith(
        items: list,
        homeSummary: summary,
        loading: false,
        loadingMore: false,
        hasMore: list.length >= pageSize,
        clearError: true,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        errorMessage: e.userMessage,
      );
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        errorMessage: 'No se pudieron cargar los movimientos.',
      );
    }
  }

  Future<void> refresh() async {
    final repo = _repo;
    if (repo == null) return;
    state = state.copyWith(loading: true, clearError: true);
    await _loadAll(repo, _generation, state.filters);
  }

  Future<void> refreshHomeSummary() async {
    final repo = _repo;
    if (repo == null) return;
    final gen = _generation;
    try {
      final summary = await repo.getHomeSummary(DateTime.now());
      if (_generation != gen) return;
      state = state.copyWith(homeSummary: summary);
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(errorMessage: e.userMessage);
    }
  }

  Future<void> loadMore() async {
    final repo = _repo;
    if (repo == null || state.loading || state.loadingMore || !state.hasMore) {
      return;
    }

    final gen = _generation;
    final activeFilters = state.filters;
    state = state.copyWith(loadingMore: true, clearError: true);

    try {
      final nextBatch = await repo.listTransactions(
        filters: activeFilters,
        limit: pageSize,
        offset: state.items.length,
      );
      if (_generation != gen || state.filters != activeFilters) return;
      state = state.copyWith(
        items: [...state.items, ...nextBatch],
        loadingMore: false,
        hasMore: nextBatch.length >= pageSize,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(loadingMore: false, errorMessage: e.userMessage);
    }
  }

  Future<void> applyFilters(TransactionFilters nextFilters) async {
    final repo = _repo;
    state = state.copyWith(
      filters: nextFilters,
      loading: repo != null,
      clearError: true,
    );
    if (repo == null) return;
    await _loadAll(repo, _generation, nextFilters);
  }

  Future<void> setSearchQuery(String query) {
    final trimmed = query.trim();
    return applyFilters(
      state.filters.copyWith(
        searchQuery: trimmed,
        clearSearchQuery: trimmed.isEmpty,
      ),
    );
  }

  Future<void> clearFilters() {
    return applyFilters(const TransactionFilters());
  }

  Future<FinanceTransaction> createTransaction({
    required String direction,
    required int bankId,
    int? categoryId,
    required int amountCents,
    required DateTime date,
    String? description,
    String? note,
    bool isAntExpense = false,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final created = await repo.createTransaction(
        direction: direction,
        bankId: bankId,
        categoryId: categoryId,
        amountCents: amountCents,
        date: date,
        description: description,
        note: note,
        isAntExpense: isAntExpense,
      );
      await _afterMutation();
      return created;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<FinanceTransaction> duplicateTransaction(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final duplicated = await repo.duplicateTransaction(id);
      await _afterMutation();
      return duplicated;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<String> deleteTransaction(int id) {
    return deleteTransactions([id]);
  }

  Future<String> deleteTransactions(List<int> ids) async {
    final repo = _requireRepo();
    final idSet = ids.toSet();
    final currentSummary = state.homeSummary;
    state = state.copyWith(
      busy: true,
      clearError: true,
      items: state.items.where((t) => !idSet.contains(t.id)).toList(),
      homeSummary: currentSummary == null
          ? null
          : HomeDashboardSummary(
              month: currentSummary.month,
              periodKey: currentSummary.periodKey,
              currencySummaries: currentSummary.currencySummaries,
              pendingFixedExpenses: currentSummary.pendingFixedExpenses,
              budgetProgress: currentSummary.budgetProgress,
              recentTransactions: currentSummary.recentTransactions
                  .where((t) => !idSet.contains(t.id))
                  .toList(),
            ),
    );
    try {
      final undoToken = await repo.deleteTransactions(ids);
      await _afterMutation();
      return undoToken;
    } catch (_) {
      await _loadAll(repo, _generation, state.filters);
      rethrow;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> restoreDeleted(String undoToken) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.restoreDeletedTransactions(undoToken);
      await _afterMutation();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  void discardUndo(String undoToken) {
    _repo?.discardUndo(undoToken);
  }

  Future<void> payFixedExpense(
    PendingScheduledItem item, {
    DateTime? paidDate,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.markFixedExpensePaid(item, paidDate: paidDate);
      await _afterMutation();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> _afterMutation() async {
    final repo = _repo;
    if (repo == null) return;
    await _loadAll(repo, _generation, state.filters);
    await ref.read(banksControllerProvider.notifier).refresh();
    ref.invalidate(alertsProvider);
    ref.invalidate(chartsControllerProvider);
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

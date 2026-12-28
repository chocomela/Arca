import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';

final debtsControllerProvider = NotifierProvider<DebtsController, DebtsState>(
  DebtsController.new,
);

@immutable
class DebtsState {
  final List<DebtView> debts;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool busy;
  final String? error;

  const DebtsState({
    this.debts = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.busy = false,
    this.error,
  });

  List<DebtView> get activeDebts =>
      debts.where((d) => d.isActive).toList(growable: false);

  List<DebtView> get owedToMeDebts => activeDebts
      .where((d) => d.direction == 'owed_to_me')
      .toList(growable: false);

  List<DebtView> get iOweDebts =>
      activeDebts.where((d) => d.direction == 'i_owe').toList(growable: false);

  List<DebtView> get overdueDebts =>
      activeDebts.where((d) => d.isOverdue).toList(growable: false);

  static int _outstanding(List<DebtView> list) => list.fold<int>(
    0,
    (sum, debt) => sum + (debt.remainingCents > 0 ? debt.remainingCents : 0),
  );

  int get totalOwedToMeCents => _outstanding(owedToMeDebts);
  int get totalIOweCents => _outstanding(iOweDebts);

  DebtView? byId(int? id) {
    if (id == null) return null;
    for (final debt in debts) {
      if (debt.id == id) return debt;
    }
    return null;
  }

  DebtsState copyWith({
    List<DebtView>? debts,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? busy,
    String? error,
    bool clearError = false,
  }) {
    return DebtsState(
      debts: debts ?? this.debts,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class DebtsController extends Notifier<DebtsState> {
  static const int pageSize = 30;

  int _generation = 0;
  int _offset = 0;
  bool _includeInactive = true;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  DebtsState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      _offset = 0;
      return const DebtsState();
    }

    Future.microtask(() => _load(repo, gen));
    return const DebtsState(loading: true);
  }

  Future<void> _load(FinancesRepository repo, int gen) async {
    _offset = 0;
    try {
      final page = await repo.listDebts(
        includeInactive: _includeInactive,
        limit: pageSize,
        offset: 0,
      );
      if (_generation != gen) return;
      _offset = page.items.length;
      state = state.copyWith(
        debts: page.items,
        loading: false,
        loadingMore: false,
        hasMore: page.hasMore,
        clearError: true,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        error: e.userMessage,
      );
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        error: 'No se pudieron cargar las deudas.',
      );
    }
  }

  Future<void> loadFirstPage({bool includeInactive = true}) async {
    final repo = _repo;
    if (repo == null) return;
    _includeInactive = includeInactive;
    final gen = _generation;
    state = state.copyWith(
      loading: true,
      loadingMore: false,
      hasMore: false,
      clearError: true,
    );
    await _load(repo, gen);
  }

  Future<void> loadAll({bool includeInactive = true}) =>
      loadFirstPage(includeInactive: includeInactive);

  Future<void> refresh() => loadFirstPage(includeInactive: _includeInactive);

  Future<void> loadMore() async {
    final repo = _repo;
    if (repo == null || state.loading || state.loadingMore || !state.hasMore) {
      return;
    }
    final gen = _generation;
    state = state.copyWith(loadingMore: true, clearError: true);
    try {
      final page = await repo.listDebts(
        includeInactive: _includeInactive,
        limit: pageSize,
        offset: _offset,
      );
      if (_generation != gen) return;
      _offset += page.items.length;
      final existingIds = state.debts.map((d) => d.id).toSet();
      final fresh = page.items
          .where((d) => !existingIds.contains(d.id))
          .toList(growable: false);
      state = state.copyWith(
        debts: [...state.debts, ...fresh],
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
        error: 'No se pudieron cargar más deudas.',
      );
    }
  }

  Future<int> create({
    required String counterparty,
    String? notes,
    required String direction,
    required int principalCents,
    DateTime? date,
    DateTime? dueDate,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final id = await repo.createDebt(
        counterparty: counterparty,
        notes: notes,
        direction: direction,
        principalCents: principalCents,
        date: date,
        dueDate: dueDate,
      );
      await refresh();
      return id;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> update(
    int id, {
    String? counterparty,
    String? notes,
    bool clearNotes = false,
    String? direction,
    int? principalCents,
    DateTime? date,
    DateTime? dueDate,
    bool clearDueDate = false,
    bool? isActive,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.updateDebt(
        id,
        counterparty: counterparty,
        notes: notes,
        clearNotes: clearNotes,
        direction: direction,
        principalCents: principalCents,
        date: date,
        dueDate: dueDate,
        clearDueDate: clearDueDate,
        isActive: isActive,
      );
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> delete(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteDebt(id);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> setActive(int id, bool active) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.setDebtActive(id, active);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<int> addPayment({
    required int debtId,
    required int amountCents,
    DateTime? date,
    String? note,
    int? transactionId,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final id = await repo.addDebtPayment(
        debtId: debtId,
        amountCents: amountCents,
        date: date,
        note: note,
        transactionId: transactionId,
      );
      await refresh();
      return id;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> deletePayment(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteDebtPayment(id);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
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

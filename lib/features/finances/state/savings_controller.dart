import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';

final savingsControllerProvider =
    NotifierProvider<SavingsController, SavingsState>(SavingsController.new);

@immutable
class SavingsState {
  final List<SavingsGoalView> goals;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool busy;
  final String? error;

  const SavingsState({
    this.goals = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.busy = false,
    this.error,
  });

  List<SavingsGoalView> get activeGoals =>
      goals.where((g) => g.isActive).toList(growable: false);

  List<SavingsGoalView> get completedGoals =>
      goals.where((g) => g.isActive && g.isCompleted).toList(growable: false);

  List<SavingsGoalView> get overdueGoals => goals
      .where((g) => g.isActive && g.isOverdue && !g.isCompleted)
      .toList(growable: false);

  int get totalTargetCents =>
      activeGoals.fold<int>(0, (sum, goal) => sum + goal.targetCents);

  int get totalSavedCents =>
      activeGoals.fold<int>(0, (sum, goal) => sum + goal.currentCents);

  SavingsGoalView? byId(int? id) {
    if (id == null) return null;
    for (final goal in goals) {
      if (goal.id == id) return goal;
    }
    return null;
  }

  SavingsState copyWith({
    List<SavingsGoalView>? goals,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? busy,
    String? error,
    bool clearError = false,
  }) {
    return SavingsState(
      goals: goals ?? this.goals,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class SavingsController extends Notifier<SavingsState> {
  static const int pageSize = 30;

  int _generation = 0;
  int _offset = 0;
  bool _includeInactive = true;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  SavingsState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      _offset = 0;
      return const SavingsState();
    }

    Future.microtask(() => _load(repo, gen));
    return const SavingsState(loading: true);
  }

  Future<void> _load(FinancesRepository repo, int gen) async {
    _offset = 0;
    try {
      final page = await repo.listSavingsGoals(
        includeInactive: _includeInactive,
        limit: pageSize,
        offset: 0,
      );
      if (_generation != gen) return;
      _offset = page.items.length;
      state = state.copyWith(
        goals: page.items,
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
        error: 'No se pudieron cargar las metas de ahorro.',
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
      final page = await repo.listSavingsGoals(
        includeInactive: _includeInactive,
        limit: pageSize,
        offset: _offset,
      );
      if (_generation != gen) return;
      _offset += page.items.length;
      final existingIds = state.goals.map((g) => g.id).toSet();
      final fresh = page.items
          .where((g) => !existingIds.contains(g.id))
          .toList(growable: false);
      state = state.copyWith(
        goals: [...state.goals, ...fresh],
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
        error: 'No se pudieron cargar más metas de ahorro.',
      );
    }
  }

  Future<int> create({
    required String name,
    String? notes,
    required int targetCents,
    int? bankId,
    DateTime? deadline,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final id = await repo.createSavingsGoal(
        name: name,
        notes: notes,
        targetCents: targetCents,
        bankId: bankId,
        deadline: deadline,
      );
      await refresh();
      return id;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> update(
    int id, {
    String? name,
    String? notes,
    bool clearNotes = false,
    int? targetCents,
    int? bankId,
    bool clearBankId = false,
    DateTime? deadline,
    bool clearDeadline = false,
    bool? isActive,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.updateSavingsGoal(
        id,
        name: name,
        notes: notes,
        clearNotes: clearNotes,
        targetCents: targetCents,
        bankId: bankId,
        clearBankId: clearBankId,
        deadline: deadline,
        clearDeadline: clearDeadline,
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
      await repo.deleteSavingsGoal(id);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> setActive(int id, bool active) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.setSavingsGoalActive(id, active);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<int> addContribution({
    required int goalId,
    required int amountCents,
    DateTime? date,
    String? note,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final id = await repo.addSavingsContribution(
        goalId: goalId,
        amountCents: amountCents,
        date: date,
        note: note,
      );
      await refresh();
      return id;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> deleteContribution(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteSavingsContribution(id);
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

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';
import 'alerts_controller.dart';
import 'transactions_controller.dart';

final categoriesControllerProvider =
    NotifierProvider<CategoriesController, CategoriesState>(
      CategoriesController.new,
    );

@immutable
class CategoriesState {
  final List<FinanceCategory> items;
  final bool loading;
  final bool busy;
  final String? errorMessage;

  const CategoriesState({
    this.items = const [],
    this.loading = false,
    this.busy = false,
    this.errorMessage,
  });

  List<FinanceCategory> byDirection(String direction) =>
      items.where((c) => c.direction == direction).toList(growable: false);

  List<FinanceCategory> roots({String? direction}) => items
      .where(
        (c) =>
            c.parentId == null &&
            (direction == null || c.direction == direction),
      )
      .toList(growable: false);

  List<FinanceCategory> childrenOf(int parentId) =>
      items.where((c) => c.parentId == parentId).toList(growable: false);

  FinanceCategory? byId(int? id) {
    if (id == null) return null;
    for (final cat in items) {
      if (cat.id == id) return cat;
    }
    return null;
  }

  String fullName(int? id) {
    final cat = byId(id);
    if (cat == null) return 'Sin categoría';
    final parent = byId(cat.parentId);
    if (parent == null) return cat.name;
    return '${parent.name} > ${cat.name}';
  }

  CategoriesState copyWith({
    List<FinanceCategory>? items,
    bool? loading,
    bool? busy,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CategoriesState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CategoriesController extends Notifier<CategoriesState> {
  int _generation = 0;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  CategoriesState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      return const CategoriesState();
    }

    Future.microtask(() => _load(repo, gen));
    return const CategoriesState(loading: true);
  }

  Future<void> _load(FinancesRepository repo, int gen) async {
    try {
      final list = await repo.listCategories();
      if (_generation != gen) return;
      state = state.copyWith(items: list, loading: false, clearError: true);
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(loading: false, errorMessage: e.userMessage);
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        errorMessage: 'No se pudieron cargar las categorías.',
      );
    }
  }

  Future<void> refresh() async {
    final repo = _repo;
    if (repo == null) return;
    await _load(repo, _generation);
  }

  Future<FinanceCategory> createCategory({
    required String name,
    required String direction,
    int? parentId,
    int? monthlyBudgetCents,
    String? colorHex,
    String? iconName,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final created = await repo.createCategory(
        name: name,
        direction: direction,
        parentId: parentId,
        monthlyBudgetCents: monthlyBudgetCents,
        colorHex: colorHex,
        iconName: iconName,
      );
      await refresh();
      await ref
          .read(transactionsControllerProvider.notifier)
          .refreshHomeSummary();
      ref.invalidate(alertsProvider);
      return created;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<FinanceCategory> updateCategory({
    required int id,
    String? name,
    String? direction,
    int? parentId,
    bool clearParentId = false,
    int? monthlyBudgetCents,
    bool clearMonthlyBudget = false,
    String? colorHex,
    bool clearColorHex = false,
    String? iconName,
    bool clearIconName = false,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final updated = await repo.updateCategory(
        id: id,
        name: name,
        direction: direction,
        parentId: parentId,
        clearParentId: clearParentId,
        monthlyBudgetCents: monthlyBudgetCents,
        clearMonthlyBudget: clearMonthlyBudget,
        colorHex: colorHex,
        clearColorHex: clearColorHex,
        iconName: iconName,
        clearIconName: clearIconName,
      );
      await refresh();
      await ref
          .read(transactionsControllerProvider.notifier)
          .refreshHomeSummary();
      ref.invalidate(alertsProvider);
      return updated;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<FinanceCategory> setCategoryBudget({
    required int categoryId,
    required int? monthlyBudgetCents,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final updated = await repo.setCategoryBudget(
        categoryId: categoryId,
        monthlyBudgetCents: monthlyBudgetCents,
      );
      await refresh();
      await ref
          .read(transactionsControllerProvider.notifier)
          .refreshHomeSummary();
      ref.invalidate(alertsProvider);
      return updated;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> deleteCategory(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteCategory(id);
      await refresh();
      await ref.read(transactionsControllerProvider.notifier).refresh();
      ref.invalidate(alertsProvider);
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

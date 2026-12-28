import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';

final suppliersControllerProvider =
    NotifierProvider<SuppliersController, SuppliersState>(
      SuppliersController.new,
    );

@immutable
class SuppliersState {
  final List<SupplierView> suppliers;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool busy;
  final String? error;

  const SuppliersState({
    this.suppliers = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.busy = false,
    this.error,
  });

  List<SupplierView> get activeSuppliers =>
      suppliers.where((s) => s.isActive).toList(growable: false);

  SupplierView? byId(int? id) {
    if (id == null) return null;
    for (final supplier in suppliers) {
      if (supplier.id == id) return supplier;
    }
    return null;
  }

  SuppliersState copyWith({
    List<SupplierView>? suppliers,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? busy,
    String? error,
    bool clearError = false,
  }) {
    return SuppliersState(
      suppliers: suppliers ?? this.suppliers,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class SuppliersController extends Notifier<SuppliersState> {
  static const int pageSize = 30;

  int _generation = 0;
  int _offset = 0;
  bool _includeInactive = true;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  SuppliersState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      _offset = 0;
      return const SuppliersState();
    }

    Future.microtask(() => _load(repo, gen));
    return const SuppliersState(loading: true);
  }

  Future<void> _load(FinancesRepository repo, int gen) async {
    _offset = 0;
    try {
      final page = await repo.listSuppliers(
        includeInactive: _includeInactive,
        limit: pageSize,
        offset: 0,
      );
      if (_generation != gen) return;
      _offset = page.items.length;
      state = state.copyWith(
        suppliers: page.items,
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
        error: 'No se pudieron cargar los proveedores.',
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
      final page = await repo.listSuppliers(
        includeInactive: _includeInactive,
        limit: pageSize,
        offset: _offset,
      );
      if (_generation != gen) return;
      _offset += page.items.length;
      final existingIds = state.suppliers.map((s) => s.id).toSet();
      final fresh = page.items
          .where((s) => !existingIds.contains(s.id))
          .toList(growable: false);
      state = state.copyWith(
        suppliers: [...state.suppliers, ...fresh],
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
        error: 'No se pudieron cargar más proveedores.',
      );
    }
  }

  Future<int> create({
    required String name,
    String? phone,
    String? email,
    String? notes,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final id = await repo.createSupplier(
        name: name,
        phone: phone,
        email: email,
        notes: notes,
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
    String? phone,
    bool clearPhone = false,
    String? email,
    bool clearEmail = false,
    String? notes,
    bool clearNotes = false,
    bool? isActive,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.updateSupplier(
        id,
        name: name,
        phone: phone,
        clearPhone: clearPhone,
        email: email,
        clearEmail: clearEmail,
        notes: notes,
        clearNotes: clearNotes,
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
      await repo.deleteSupplier(id);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> setActive(int id, bool active) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.setSupplierActive(id, active);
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

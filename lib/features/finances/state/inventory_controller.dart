import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';
import 'products_controller.dart';

final inventoryControllerProvider =
    NotifierProvider<InventoryController, InventoryState>(
      InventoryController.new,
    );

@immutable
class InventoryState {
  final List<MovementView> movements;
  final Map<int, int> stocks;
  final bool loading;
  final bool busy;
  final String? error;

  const InventoryState({
    this.movements = const [],
    this.stocks = const {},
    this.loading = false,
    this.busy = false,
    this.error,
  });

  int stockOf(int productId) => stocks[productId] ?? 0;

  InventoryState copyWith({
    List<MovementView>? movements,
    Map<int, int>? stocks,
    bool? loading,
    bool? busy,
    String? error,
    bool clearError = false,
  }) {
    return InventoryState(
      movements: movements ?? this.movements,
      stocks: stocks ?? this.stocks,
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class _InventoryFilters {
  final int? productId;
  final DateTime? from;
  final DateTime? to;
  final int? limit;

  const _InventoryFilters({this.productId, this.from, this.to, this.limit});
}

class InventoryController extends Notifier<InventoryState> {
  int _generation = 0;
  _InventoryFilters _filters = const _InventoryFilters();

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  InventoryState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      _filters = const _InventoryFilters();
      return const InventoryState();
    }

    Future.microtask(() => _load(repo, gen, _filters));
    return const InventoryState(loading: true);
  }

  Future<void> _load(
    FinancesRepository repo,
    int gen,
    _InventoryFilters filters,
  ) async {
    try {
      final movements = await repo.listMovements(
        productId: filters.productId,
        from: filters.from,
        to: filters.to,
        limit: filters.limit,
      );
      final stocks = await repo.allStocks();
      if (_generation != gen) return;
      state = state.copyWith(
        movements: movements,
        stocks: stocks,
        loading: false,
        clearError: true,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(loading: false, error: e.userMessage);
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        error: 'No se pudieron cargar los movimientos de inventario.',
      );
    }
  }

  /// Carga movimientos y stock actual. Sin filtros el repositorio limita a
  /// 200 resultados; pasar `limit: -1` (o <= 0) desactiva el límite.
  Future<void> loadAll({
    int? productId,
    DateTime? from,
    DateTime? to,
    int? limit,
  }) async {
    final repo = _repo;
    if (repo == null) return;
    _filters = _InventoryFilters(
      productId: productId,
      from: from,
      to: to,
      limit: limit,
    );
    final gen = _generation;
    state = state.copyWith(loading: true, clearError: true);
    await _load(repo, gen, _filters);
  }

  Future<void> refresh() async {
    final repo = _repo;
    if (repo == null) return;
    await _load(repo, _generation, _filters);
  }

  Future<int> addMovement({
    required int productId,
    required String type,
    required int quantity,
    int? unitCostCents,
    DateTime? date,
    String? referenceType,
    int? referenceId,
    String? note,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final id = await repo.addMovement(
        productId: productId,
        type: type,
        quantity: quantity,
        unitCostCents: unitCostCents,
        date: date,
        referenceType: referenceType,
        referenceId: referenceId,
        note: note,
      );
      await refresh();
      // Mantiene sincronizada la lista de productos (stock actual/bajo stock).
      await ref.read(productsControllerProvider.notifier).refresh();
      return id;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> deleteMovement(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteMovement(id);
      await refresh();
      await ref.read(productsControllerProvider.notifier).refresh();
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

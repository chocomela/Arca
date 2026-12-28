import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';

final productsControllerProvider =
    NotifierProvider<ProductsController, ProductsState>(ProductsController.new);

@immutable
class ProductsState {
  final List<ProductView> products;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool busy;
  final String? error;

  const ProductsState({
    this.products = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.busy = false,
    this.error,
  });

  /// Productos activos (los inactivos se muestran solo si se cargan con
  /// `includeInactive`).
  List<ProductView> get activeProducts =>
      products.where((p) => p.isActive).toList(growable: false);

  List<ProductView> get lowStockProducts =>
      products.where((p) => p.isActive && p.isLowStock).toList(growable: false);

  ProductView? byId(int? id) {
    if (id == null) return null;
    for (final product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  ProductsState copyWith({
    List<ProductView>? products,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? busy,
    String? error,
    bool clearError = false,
  }) {
    return ProductsState(
      products: products ?? this.products,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ProductsController extends Notifier<ProductsState> {
  static const int pageSize = 30;

  int _generation = 0;
  int _offset = 0;
  bool _includeInactive = true;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  ProductsState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      _offset = 0;
      return const ProductsState();
    }

    Future.microtask(() => _load(repo, gen));
    return const ProductsState(loading: true);
  }

  Future<void> _load(FinancesRepository repo, int gen) async {
    _offset = 0;
    try {
      final page = await repo.listProducts(
        includeInactive: _includeInactive,
        limit: pageSize,
        offset: 0,
      );
      if (_generation != gen) return;
      _offset = page.items.length;
      state = state.copyWith(
        products: page.items,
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
        error: 'No se pudieron cargar los productos.',
      );
    }
  }

  /// Carga (o recarga) la primera página de productos. Por defecto incluye
  /// inactivos para que la UI pueda mostrarlos y reactivarlos.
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
      final page = await repo.listProducts(
        includeInactive: _includeInactive,
        limit: pageSize,
        offset: _offset,
      );
      if (_generation != gen) return;
      _offset += page.items.length;
      final existingIds = state.products.map((p) => p.id).toSet();
      final fresh = page.items
          .where((p) => !existingIds.contains(p.id))
          .toList(growable: false);
      state = state.copyWith(
        products: [...state.products, ...fresh],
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
        error: 'No se pudieron cargar más productos.',
      );
    }
  }

  Future<int> create({
    required String name,
    String? description,
    String? sku,
    String? barcode,
    int? categoryId,
    int costCents = 0,
    int priceCents = 0,
    int minStock = 0,
    String unit = 'unit',
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final id = await repo.createProduct(
        name: name,
        description: description,
        sku: sku,
        barcode: barcode,
        categoryId: categoryId,
        costCents: costCents,
        priceCents: priceCents,
        minStock: minStock,
        unit: unit,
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
    String? description,
    bool clearDescription = false,
    String? sku,
    bool clearSku = false,
    String? barcode,
    bool clearBarcode = false,
    int? categoryId,
    bool clearCategoryId = false,
    int? costCents,
    int? priceCents,
    int? minStock,
    String? unit,
    bool? isActive,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.updateProduct(
        id,
        name: name,
        description: description,
        clearDescription: clearDescription,
        sku: sku,
        clearSku: clearSku,
        barcode: barcode,
        clearBarcode: clearBarcode,
        categoryId: categoryId,
        clearCategoryId: clearCategoryId,
        costCents: costCents,
        priceCents: priceCents,
        minStock: minStock,
        unit: unit,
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
      await repo.deleteProduct(id);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> setActive(int id, bool active) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.setProductActive(id, active);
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

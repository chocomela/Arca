import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';

final shipmentsControllerProvider =
    NotifierProvider<ShipmentsController, ShipmentsState>(
      ShipmentsController.new,
    );

@immutable
class ShipmentFilters {
  final String? status;
  final DateTime? from;
  final DateTime? to;
  final String? search;

  const ShipmentFilters({this.status, this.from, this.to, this.search});

  ShipmentFilters copyWith({
    String? status,
    bool clearStatus = false,
    DateTime? from,
    bool clearFrom = false,
    DateTime? to,
    bool clearTo = false,
    String? search,
    bool clearSearch = false,
  }) {
    return ShipmentFilters(
      status: clearStatus ? null : (status ?? this.status),
      from: clearFrom ? null : (from ?? this.from),
      to: clearTo ? null : (to ?? this.to),
      search: clearSearch ? null : (search ?? this.search),
    );
  }
}

@immutable
class ShipmentsState {
  final List<ShipmentView> shipments;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool busy;
  final String? error;
  final ShipmentFilters filters;

  const ShipmentsState({
    this.shipments = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.busy = false,
    this.error,
    this.filters = const ShipmentFilters(),
  });

  ShipmentView? byId(int? id) {
    if (id == null) return null;
    for (final shipment in shipments) {
      if (shipment.id == id) return shipment;
    }
    return null;
  }

  ShipmentsState copyWith({
    List<ShipmentView>? shipments,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? busy,
    String? error,
    bool clearError = false,
    ShipmentFilters? filters,
  }) {
    return ShipmentsState(
      shipments: shipments ?? this.shipments,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
      filters: filters ?? this.filters,
    );
  }
}

class ShipmentsController extends Notifier<ShipmentsState> {
  static const int pageSize = 30;

  int _generation = 0;
  int _offset = 0;
  ShipmentFilters _filters = const ShipmentFilters();

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  ShipmentsState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      _offset = 0;
      _filters = const ShipmentFilters();
      return const ShipmentsState();
    }

    Future.microtask(() => _load(repo, gen, _filters));
    return ShipmentsState(loading: true, filters: _filters);
  }

  Future<void> _load(
    FinancesRepository repo,
    int gen,
    ShipmentFilters filters,
  ) async {
    _offset = 0;
    try {
      final page = await repo.listShipments(
        status: filters.status,
        from: filters.from,
        to: filters.to,
        search: filters.search,
        limit: pageSize,
        offset: 0,
      );
      if (_generation != gen) return;
      _offset = page.items.length;
      state = state.copyWith(
        shipments: page.items,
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
        error: 'No se pudieron cargar los envíos.',
      );
    }
  }

  Future<void> loadFirstPage({ShipmentFilters? filters}) =>
      loadAll(filters: filters);

  Future<void> loadAll({ShipmentFilters? filters}) async {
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
    String? status,
    bool clearStatus = false,
    DateTime? from,
    bool clearFrom = false,
    DateTime? to,
    bool clearTo = false,
    String? search,
    bool clearSearch = false,
  }) async {
    _filters = _filters.copyWith(
      status: status,
      clearStatus: clearStatus,
      from: from,
      clearFrom: clearFrom,
      to: to,
      clearTo: clearTo,
      search: search,
      clearSearch: clearSearch,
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
      final page = await repo.listShipments(
        status: activeFilters.status,
        from: activeFilters.from,
        to: activeFilters.to,
        search: activeFilters.search,
        limit: pageSize,
        offset: _offset,
      );
      if (_generation != gen || _filters != activeFilters) return;
      _offset += page.items.length;
      final existingIds = state.shipments.map((s) => s.id).toSet();
      final fresh = page.items
          .where((s) => !existingIds.contains(s.id))
          .toList(growable: false);
      state = state.copyWith(
        shipments: [...state.shipments, ...fresh],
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
        error: 'No se pudieron cargar más envíos.',
      );
    }
  }

  Future<int> createShipment({
    int? saleId,
    required String carrier,
    String? trackingNumber,
    required String recipientName,
    required String address,
    String? notes,
    required int costCents,
    bool isPaid = false,
    DateTime? estimatedDeliveryDate,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final id = await repo.createShipment(
        saleId: saleId,
        carrier: carrier,
        trackingNumber: trackingNumber,
        recipientName: recipientName,
        address: address,
        notes: notes,
        costCents: costCents,
        isPaid: isPaid,
        estimatedDeliveryDate: estimatedDeliveryDate,
      );
      await refresh();
      return id;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> updateShipment(
    int shipmentId, {
    String? carrier,
    String? trackingNumber,
    bool clearTrackingNumber = false,
    String? recipientName,
    String? address,
    String? notes,
    bool clearNotes = false,
    int? costCents,
    bool? isPaid,
    DateTime? estimatedDeliveryDate,
    bool clearEstimatedDeliveryDate = false,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.updateShipment(
        shipmentId,
        carrier: carrier,
        trackingNumber: trackingNumber,
        clearTrackingNumber: clearTrackingNumber,
        recipientName: recipientName,
        address: address,
        notes: notes,
        clearNotes: clearNotes,
        costCents: costCents,
        isPaid: isPaid,
        estimatedDeliveryDate: estimatedDeliveryDate,
        clearEstimatedDeliveryDate: clearEstimatedDeliveryDate,
      );
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> changeStatus(
    int shipmentId,
    String newStatus, {
    String? note,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.changeShipmentStatus(
        shipmentId,
        newStatus: newStatus,
        note: note,
      );
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> deleteShipment(int shipmentId) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteShipment(shipmentId);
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

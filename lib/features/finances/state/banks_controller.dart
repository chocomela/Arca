import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';
import 'transactions_controller.dart';

final banksControllerProvider = NotifierProvider<BanksController, BanksState>(
  BanksController.new,
);

@immutable
class BanksState {
  final List<BankAccount> items;
  final bool loading;
  final bool busy;
  final String? errorMessage;

  const BanksState({
    this.items = const [],
    this.loading = false,
    this.busy = false,
    this.errorMessage,
  });

  List<BankAccount> get activeBanks =>
      items.where((b) => b.isActive).toList(growable: false);

  BankAccount? byId(int? id) {
    if (id == null) return null;
    for (final bank in items) {
      if (bank.id == id) return bank;
    }
    return null;
  }

  BanksState copyWith({
    List<BankAccount>? items,
    bool? loading,
    bool? busy,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BanksState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class BanksController extends Notifier<BanksState> {
  int _generation = 0;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  BanksState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      return const BanksState();
    }

    Future.microtask(() => _load(repo, gen));
    return const BanksState(loading: true);
  }

  Future<void> _load(FinancesRepository repo, int gen) async {
    try {
      final list = await repo.listBanks();
      if (_generation != gen) return;
      state = state.copyWith(items: list, loading: false, clearError: true);
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(loading: false, errorMessage: e.userMessage);
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        errorMessage: 'No se pudieron cargar las cuentas.',
      );
    }
  }

  Future<void> refresh() async {
    final repo = _repo;
    if (repo == null) return;
    await _load(repo, _generation);
  }

  Future<BankAccount> createBank({
    required String name,
    String currency = 'USD',
    int initialBalanceCents = 0,
    bool isActive = true,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final created = await repo.createBank(
        name: name,
        currency: currency,
        initialBalanceCents: initialBalanceCents,
        isActive: isActive,
      );
      await refresh();
      await ref
          .read(transactionsControllerProvider.notifier)
          .refreshHomeSummary();
      return created;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<BankAccount> updateBank({
    required int id,
    String? name,
    String? currency,
    int? initialBalanceCents,
    bool? isActive,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final updated = await repo.updateBank(
        id: id,
        name: name,
        currency: currency,
        initialBalanceCents: initialBalanceCents,
        isActive: isActive,
      );
      await refresh();
      await ref
          .read(transactionsControllerProvider.notifier)
          .refreshHomeSummary();
      return updated;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<({int adjustmentCents, int? transactionId})> reconcileBank({
    required int bankId,
    required int realBalanceCents,
    DateTime? date,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final result = await repo.reconcileBank(
        bankId: bankId,
        realBalanceCents: realBalanceCents,
        date: date,
      );
      await refresh();
      await ref
          .read(transactionsControllerProvider.notifier)
          .refreshHomeSummary();
      return result;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> undoReconciliation({
    required int bankId,
    int? transactionId,
    required DateTime? previousReconciliationDate,
    required int? previousReconciliationBalanceCents,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.undoReconciliation(
        bankId: bankId,
        transactionId: transactionId,
        previousReconciliationDate: previousReconciliationDate,
        previousReconciliationBalanceCents: previousReconciliationBalanceCents,
      );
      await refresh();
      await ref
          .read(transactionsControllerProvider.notifier)
          .refreshHomeSummary();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> deleteBank(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteBank(id);
      await refresh();
      await ref.read(transactionsControllerProvider.notifier).refresh();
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

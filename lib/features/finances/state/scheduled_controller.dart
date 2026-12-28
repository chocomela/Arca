import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/notification_service.dart';
import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';
import 'alerts_controller.dart';
import 'banks_controller.dart';
import 'transactions_controller.dart';

final scheduledControllerProvider =
    NotifierProvider<ScheduledController, ScheduledState>(
      ScheduledController.new,
    );

@immutable
class ScheduledState {
  final String periodKey;
  final List<ScheduledItemView> items;
  final List<PendingItemView> pendingIncomesList;
  final List<PendingItemView> pendingFixedExpensesList;
  final List<InstallmentProgressView> installments;
  final Set<int> overdue;
  final bool loading;
  final bool busy;
  final String? errorMessage;

  const ScheduledState({
    this.periodKey = '',
    this.items = const [],
    this.pendingIncomesList = const [],
    this.pendingFixedExpensesList = const [],
    this.installments = const [],
    this.overdue = const <int>{},
    this.loading = false,
    this.busy = false,
    this.errorMessage,
  });

  List<ScheduledItemView> byKind(String kind) =>
      items.where((item) => item.kind == kind).toList(growable: false);

  List<PendingItemView> get pendingIncomes => pendingIncomesList;
  List<PendingItemView> get pendingFixedExpenses => pendingFixedExpensesList;
  List<InstallmentProgressView> get installmentsPending => installments;
  Set<int> get overdueIds => overdue;

  List<PendingItemView> get allPending {
    final all = [...pendingIncomesList, ...pendingFixedExpensesList];
    all.sort((a, b) {
      final aDay = a.dayOfMonth ?? 32;
      final bDay = b.dayOfMonth ?? 32;
      final dayCmp = aDay.compareTo(bDay);
      if (dayCmp != 0) return dayCmp;
      return a.id.compareTo(b.id);
    });
    return all;
  }

  ScheduledState copyWith({
    String? periodKey,
    List<ScheduledItemView>? items,
    List<PendingItemView>? pendingIncomesList,
    List<PendingItemView>? pendingFixedExpensesList,
    List<InstallmentProgressView>? installments,
    Set<int>? overdue,
    bool? loading,
    bool? busy,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ScheduledState(
      periodKey: periodKey ?? this.periodKey,
      items: items ?? this.items,
      pendingIncomesList: pendingIncomesList ?? this.pendingIncomesList,
      pendingFixedExpensesList:
          pendingFixedExpensesList ?? this.pendingFixedExpensesList,
      installments: installments ?? this.installments,
      overdue: overdue ?? this.overdue,
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ScheduledController extends Notifier<ScheduledState> {
  int _generation = 0;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  static String _periodKeyFor(DateTime date) {
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}';
  }

  @override
  ScheduledState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    final periodKey = _periodKeyFor(DateTime.now());
    if (repo == null) {
      return ScheduledState(periodKey: periodKey);
    }

    Future.microtask(() => _loadAll(repo, gen, periodKey));
    return ScheduledState(periodKey: periodKey, loading: true);
  }

  Future<void> _loadAll(
    FinancesRepository repo,
    int gen,
    String periodKey,
  ) async {
    try {
      final results = await Future.wait<dynamic>([
        repo.listScheduledItems(),
        repo.pendingIncomes(periodKey),
        repo.pendingFixedExpenses(periodKey),
        repo.installmentsPending(),
        repo.overdueIds(DateTime.now()),
      ]);
      if (_generation != gen) return;

      state = state.copyWith(
        periodKey: periodKey,
        items: results[0] as List<ScheduledItemView>,
        pendingIncomesList: results[1] as List<PendingItemView>,
        pendingFixedExpensesList: results[2] as List<PendingItemView>,
        installments: results[3] as List<InstallmentProgressView>,
        overdue: results[4] as Set<int>,
        loading: false,
        clearError: true,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(loading: false, errorMessage: e.userMessage);
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        errorMessage: 'No se pudieron cargar los programados.',
      );
    }
  }

  Future<void> refresh({String? periodKey}) async {
    final repo = _repo;
    if (repo == null) return;
    final targetPeriod = periodKey ?? _periodKeyFor(DateTime.now());
    await _loadAll(repo, _generation, targetPeriod);
  }

  // ---------------------------------------------------------------------------
  // CONSULTAS
  // ---------------------------------------------------------------------------

  Future<List<PendingItemView>> pendingIncomes(String periodKey) async {
    final repo = _requireRepo();
    return repo.pendingIncomes(periodKey);
  }

  Future<List<PendingItemView>> pendingFixedExpenses(String periodKey) async {
    final repo = _requireRepo();
    return repo.pendingFixedExpenses(periodKey);
  }

  Future<List<InstallmentProgressView>> installmentsPending() async {
    final repo = _requireRepo();
    return repo.installmentsPending();
  }

  Future<Set<int>> overdueIds(DateTime now) async {
    final repo = _requireRepo();
    return repo.overdueIds(now);
  }

  // ---------------------------------------------------------------------------
  // CRUD DE PROGRAMADOS
  // ---------------------------------------------------------------------------

  Future<int> createScheduledItem({
    required String kind,
    int? bankId,
    int? categoryId,
    required String name,
    required int amountCents,
    int? dayOfMonth,
    int? totalInstallments,
    DateTime? startDate,
    String? cardLast4,
    bool isActive = true,
    int intervalMonths = 1,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final id = await repo.createScheduledItem(
        kind: kind,
        bankId: bankId,
        categoryId: categoryId,
        name: name,
        amountCents: amountCents,
        dayOfMonth: dayOfMonth,
        totalInstallments: totalInstallments,
        startDate: startDate,
        cardLast4: cardLast4,
        isActive: isActive,
        intervalMonths: intervalMonths,
      );
      await _afterScheduleMutation();
      return id;
    } on ProfileException catch (e) {
      state = state.copyWith(errorMessage: e.userMessage);
      rethrow;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> updateScheduledItem(
    int id, {
    String? kind,
    int? bankId,
    bool clearBankId = false,
    int? categoryId,
    bool clearCategoryId = false,
    String? name,
    int? amountCents,
    int? dayOfMonth,
    bool clearDayOfMonth = false,
    int? totalInstallments,
    bool clearTotalInstallments = false,
    DateTime? startDate,
    bool clearStartDate = false,
    String? cardLast4,
    bool clearCardLast4 = false,
    bool? isActive,
    int? intervalMonths,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.updateScheduledItem(
        id,
        kind: kind,
        bankId: bankId,
        clearBankId: clearBankId,
        categoryId: categoryId,
        clearCategoryId: clearCategoryId,
        name: name,
        amountCents: amountCents,
        dayOfMonth: dayOfMonth,
        clearDayOfMonth: clearDayOfMonth,
        totalInstallments: totalInstallments,
        clearTotalInstallments: clearTotalInstallments,
        startDate: startDate,
        clearStartDate: clearStartDate,
        cardLast4: cardLast4,
        clearCardLast4: clearCardLast4,
        isActive: isActive,
        intervalMonths: intervalMonths,
      );
      await _afterScheduleMutation();
    } on ProfileException catch (e) {
      state = state.copyWith(errorMessage: e.userMessage);
      rethrow;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> deleteScheduledItem(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteScheduledItem(id);
      await _afterScheduleMutation();
    } on ProfileException catch (e) {
      state = state.copyWith(errorMessage: e.userMessage);
      rethrow;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> setScheduledItemActive(int id, bool active) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.setScheduledItemActive(id, active);
      await _afterScheduleMutation();
    } on ProfileException catch (e) {
      state = state.copyWith(errorMessage: e.userMessage);
      rethrow;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> toggleScheduledItemActive(ScheduledItemView item) {
    return setScheduledItemActive(item.id, !item.isActive);
  }

  // ---------------------------------------------------------------------------
  // ACCIONES: MARCAR, OMITIR Y PAGAR CUOTA
  // ---------------------------------------------------------------------------

  Future<FinanceTransaction> markDone({
    required int scheduledItemId,
    required DateTime date,
    required String periodKey,
    int? bankId,
    int? categoryId,
    String? descriptionOverride,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final tx = await repo.markScheduledDone(
        scheduledItemId: scheduledItemId,
        date: date,
        periodKey: periodKey,
        bankId: bankId,
        categoryId: categoryId,
        descriptionOverride: descriptionOverride,
      );
      await _afterMovementMutation();
      return tx;
    } on ProfileException catch (e) {
      state = state.copyWith(errorMessage: e.userMessage);
      rethrow;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<FinanceTransaction> markScheduledDone({
    required int scheduledItemId,
    required DateTime date,
    required String periodKey,
    int? bankId,
    int? categoryId,
    String? descriptionOverride,
  }) {
    return markDone(
      scheduledItemId: scheduledItemId,
      date: date,
      periodKey: periodKey,
      bankId: bankId,
      categoryId: categoryId,
      descriptionOverride: descriptionOverride,
    );
  }

  Future<FinanceTransaction> skipPending({
    required int scheduledItemId,
    required String periodKey,
    DateTime? date,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final tx = await repo.skipScheduledPeriod(
        scheduledItemId: scheduledItemId,
        periodKey: periodKey,
        date: date,
      );
      await _afterMovementMutation();
      return tx;
    } on ProfileException catch (e) {
      state = state.copyWith(errorMessage: e.userMessage);
      rethrow;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<FinanceTransaction> skipThisMonth({
    required int scheduledItemId,
    required String periodKey,
    DateTime? date,
  }) {
    return skipPending(
      scheduledItemId: scheduledItemId,
      periodKey: periodKey,
      date: date,
    );
  }

  Future<FinanceTransaction> payInstallment({
    required int scheduledItemId,
    required int installmentNumber,
    required DateTime date,
    int? bankId,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final tx = await repo.payInstallment(
        scheduledItemId: scheduledItemId,
        installmentNumber: installmentNumber,
        date: date,
        bankId: bankId,
      );
      await _afterMovementMutation();
      return tx;
    } on ProfileException catch (e) {
      state = state.copyWith(errorMessage: e.userMessage);
      rethrow;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> _afterScheduleMutation() async {
    await refresh();
    await ref
        .read(transactionsControllerProvider.notifier)
        .refreshHomeSummary();
    await _syncNotifications();
  }

  Future<void> _afterMovementMutation() async {
    await refresh();
    await ref.read(transactionsControllerProvider.notifier).refresh();
    await ref.read(banksControllerProvider.notifier).refresh();
    ref.invalidate(alertsProvider);
  }

  Future<void> _syncNotifications() async {
    final profileId = _repo?.session.profileId;
    if (profileId == null) return;
    await ref
        .read(notificationServiceProvider)
        .syncProfileNotifications(profileId);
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

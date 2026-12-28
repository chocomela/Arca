import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';

typedef CategoryExpenseTotal = ({
  int? categoryId,
  String categoryName,
  int totalCents,
});

typedef MonthlyIncomeExpense = ({
  String monthKey,
  int incomeCents,
  int expenseCents,
});

typedef FixedVsVariableSummary = ({
  int fixedCents,
  int variableCents,
  int antCents,
});

typedef MonthComparisonSummary = ({
  int currentCents,
  int previousCents,
  double? percentChange,
});

typedef MonthProjectionSummary = ({
  int spentSoFarCents,
  int projectedCents,
  int daysElapsed,
  int daysInMonth,
});

const FixedVsVariableSummary emptyFixedVsVariable = (
  fixedCents: 0,
  variableCents: 0,
  antCents: 0,
);

const MonthComparisonSummary emptyMonthComparison = (
  currentCents: 0,
  previousCents: 0,
  percentChange: null,
);

const MonthProjectionSummary emptyMonthProjection = (
  spentSoFarCents: 0,
  projectedCents: 0,
  daysElapsed: 0,
  daysInMonth: 0,
);

final chartsControllerProvider =
    NotifierProvider<ChartsController, ChartsState>(ChartsController.new);

@immutable
class ChartsState {
  final DateTime currentMonth;
  final List<CategoryExpenseTotal> expensesByCategory;
  final List<CategoryExpenseTotal> antExpensesByCategory;
  final List<MonthlyIncomeExpense> incomeExpenseByMonth;
  final FixedVsVariableSummary fixedVsVariable;
  final MonthComparisonSummary monthComparison;
  final MonthProjectionSummary projection;
  final bool loading;
  final String? errorMessage;

  const ChartsState({
    required this.currentMonth,
    this.expensesByCategory = const [],
    this.antExpensesByCategory = const [],
    this.incomeExpenseByMonth = const [],
    this.fixedVsVariable = emptyFixedVsVariable,
    this.monthComparison = emptyMonthComparison,
    this.projection = emptyMonthProjection,
    this.loading = false,
    this.errorMessage,
  });

  ChartsState copyWith({
    DateTime? currentMonth,
    List<CategoryExpenseTotal>? expensesByCategory,
    List<CategoryExpenseTotal>? antExpensesByCategory,
    List<MonthlyIncomeExpense>? incomeExpenseByMonth,
    FixedVsVariableSummary? fixedVsVariable,
    MonthComparisonSummary? monthComparison,
    MonthProjectionSummary? projection,
    bool? loading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ChartsState(
      currentMonth: currentMonth ?? this.currentMonth,
      expensesByCategory: expensesByCategory ?? this.expensesByCategory,
      antExpensesByCategory:
          antExpensesByCategory ?? this.antExpensesByCategory,
      incomeExpenseByMonth: incomeExpenseByMonth ?? this.incomeExpenseByMonth,
      fixedVsVariable: fixedVsVariable ?? this.fixedVsVariable,
      monthComparison: monthComparison ?? this.monthComparison,
      projection: projection ?? this.projection,
      loading: loading ?? this.loading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ChartsController extends Notifier<ChartsState> {
  int _generation = 0;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  DateTime _normalizeMonth(DateTime month) {
    final local = month.toLocal();
    return DateTime(local.year, local.month, 1);
  }

  @override
  ChartsState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);
    final month = _normalizeMonth(DateTime.now());
    if (repo == null) {
      return ChartsState(currentMonth: month);
    }
    Future.microtask(() => _loadAllFor(repo, gen, month));
    return ChartsState(currentMonth: month, loading: true);
  }

  /// Recarga todas las gráficas para [month] (mes actual por defecto).
  Future<void> loadAll({DateTime? month}) async {
    final target = _normalizeMonth(month ?? DateTime.now());
    final repo = _repo;
    if (repo == null) {
      state = ChartsState(currentMonth: target);
      return;
    }
    final gen = ++_generation;
    state = ChartsState(currentMonth: target, loading: true);
    await _loadAllFor(repo, gen, target);
  }

  /// Alias de [loadAll] para el mes actual.
  Future<void> refresh() => loadAll();

  Future<void> _loadAllFor(
    FinancesRepository repo,
    int gen,
    DateTime month,
  ) async {
    final local = month.toLocal();
    final from = DateTime(local.year, local.month, 1);
    final to = DateTime(local.year, local.month + 1, 1);
    try {
      final expenses = await repo.expensesByCategory(from, to);
      final antExpenses = await repo.antExpensesByCategory(from, to);
      final monthly = await repo.incomeExpenseByMonth();
      final fixedVsVariable = await repo.fixedVsVariableByMonth(month);
      final comparison = await repo.monthComparison(month);
      final projection = await repo.projectionEndOfMonth(month);
      if (_generation != gen) return;
      state = ChartsState(
        currentMonth: month,
        expensesByCategory: expenses,
        antExpensesByCategory: antExpenses,
        incomeExpenseByMonth: monthly,
        fixedVsVariable: fixedVsVariable,
        monthComparison: comparison,
        projection: projection,
        loading: false,
      );
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(loading: false, errorMessage: e.userMessage);
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        errorMessage: 'No se pudieron cargar las gráficas.',
      );
    }
  }
}

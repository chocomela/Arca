import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../../l10n/l10n.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../state/categories_controller.dart';
import '../../state/charts_controller.dart';
import '../widgets/accessible_chart.dart';
import '../widgets/charts/ant_expenses_pie_chart.dart';
import '../widgets/charts/category_pie_chart.dart';
import '../widgets/charts/comparison_chip.dart';
import '../widgets/charts/fixed_vs_variable_bar_chart.dart';
import '../widgets/charts/chart_utils.dart' show monthLabelFromKey;
import '../widgets/charts/income_expense_bar_chart.dart';
import '../widgets/charts/monthly_balance_bar_chart.dart';
import '../widgets/charts/projection_card.dart';

class ChartsScreen extends ConsumerWidget {
  const ChartsScreen({super.key});

  String _safeFileSegment(String value) {
    final cleaned = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'perfil' : cleaned;
  }

  Future<void> _shareExcel(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      final repo = ref.read(financesRepositoryProvider);
      if (repo == null) {
        throw ProfileException(l10n.commonProfileLockedShare);
      }
      final bytes = await repo.exportToExcelBytes();
      final profile = ref.read(profileControllerProvider).activeProfile;
      final safeName = _safeFileSegment(profile?.name ?? 'perfil');
      final stamp = DateFormat('yyyyMMdd').format(DateTime.now());
      final fileName = 'finanzas_resumen_${safeName}_$stamp.xlsx';
      final xFile = XFile.fromData(
        bytes,
        name: fileName,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      await Share.shareXFiles(
        [xFile],
        subject: l10n.charts_shareSubject,
        text: l10n.charts_shareText(fileName),
      );
    } on ProfileException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.userMessage)));
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.charts_shareError)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(chartsControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final categoryColors = <int, String?>{
      for (final category in categoriesState.items)
        category.id: category.colorHex,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.charts_title),
        actions: [
          IconButton(
            tooltip: l10n.charts_shareTooltip,
            onPressed: () => _shareExcel(context, ref),
            icon: const Icon(Icons.share_outlined, semanticLabel: ''),
          ),
          IconButton(
            tooltip: l10n.charts_refreshTooltip,
            onPressed: () =>
                ref.read(chartsControllerProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh, semanticLabel: ''),
          ),
        ],
      ),
      body: _buildBody(context, ref, state, categoryColors),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    ChartsState state,
    Map<int, String?> categoryColors,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    if (state.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 44, color: scheme.error),
              const SizedBox(height: 12),
              Text(
                state.errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () =>
                    ref.read(chartsControllerProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh, semanticLabel: ''),
                label: Text(l10n.commonRetry),
              ),
            ],
          ),
        ),
      );
    }

    final hasComparisonData =
        state.monthComparison.currentCents > 0 ||
        state.monthComparison.previousCents > 0;
    final hasProjectionData =
        state.projection.daysElapsed > 0 &&
        (state.projection.spentSoFarCents > 0 ||
            state.projection.projectedCents > 0);

    final expenseRows = _categoryRows(state.expensesByCategory);
    final antExpenseRows = _categoryRows(state.antExpensesByCategory);
    final fixedRows = <({String label, String value})>[
      (
        label: l10n.charts_fixed,
        value: MoneyFormatter.formatCents(state.fixedVsVariable.fixedCents),
      ),
      (
        label: l10n.charts_variable,
        value: MoneyFormatter.formatCents(state.fixedVsVariable.variableCents),
      ),
      (
        label: l10n.charts_ant,
        value: MoneyFormatter.formatCents(state.fixedVsVariable.antCents),
      ),
    ];
    final incomeExpenseRows = <({String label, String value})>[
      for (final month in state.incomeExpenseByMonth)
        (
          label: monthLabelFromKey(month.monthKey),
          value:
              '${l10n.charts_income}: ${MoneyFormatter.formatCents(month.incomeCents)} · '
              '${l10n.charts_expenses}: ${MoneyFormatter.formatCents(month.expenseCents)}',
        ),
    ];
    final balanceRows = <({String label, String value})>[
      for (final month in state.incomeExpenseByMonth)
        (
          label: monthLabelFromKey(month.monthKey),
          value: MoneyFormatter.formatSignedCents(
            month.incomeCents - month.expenseCents,
          ),
        ),
    ];

    return RefreshIndicator(
      onRefresh: () => ref.read(chartsControllerProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _SectionTitle(l10n.charts_sectionThisMonth),
          if (hasComparisonData) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: ComparisonChip(comparison: state.monthComparison),
            ),
            const SizedBox(height: 10),
          ],
          if (hasProjectionData) ...[
            ProjectionCard(projection: state.projection),
            const SizedBox(height: 12),
          ],
          _ChartCard(
            title: l10n.charts_expensesByCategory,
            child: AccessibleChart(
              title: l10n.charts_expensesByCategory,
              semanticsLabel: _summaryFor(
                expenseRows,
                l10n.charts_noExpensesThisMonth,
              ),
              data: expenseRows,
              chart: CategoryPieChart(
                data: state.expensesByCategory,
                categoryColorsById: categoryColors,
              ),
            ),
          ),
          _ChartCard(
            title: l10n.charts_fixedVariableAnt,
            child: AccessibleChart(
              title: l10n.charts_fixedVariableAnt,
              semanticsLabel: _summaryFor(
                fixedRows,
                l10n.charts_noExpensesThisMonth,
              ),
              data: fixedRows,
              chart: FixedVsVariableBarChart(data: state.fixedVsVariable),
            ),
          ),
          _ChartCard(
            title: l10n.charts_antExpensesByCategory,
            child: AccessibleChart(
              title: l10n.charts_antExpensesByCategory,
              semanticsLabel: _summaryFor(
                antExpenseRows,
                l10n.charts_noAntExpensesThisMonth,
              ),
              data: antExpenseRows,
              chart: AntExpensesPieChart(
                data: state.antExpensesByCategory,
                categoryColorsById: categoryColors,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _SectionTitle(l10n.charts_sectionLastSixMonths),
          _ChartCard(
            title: l10n.charts_incomeVsExpenses,
            child: AccessibleChart(
              title: l10n.charts_incomeVsExpenses,
              semanticsLabel: _summaryFor(
                incomeExpenseRows,
                l10n.charts_noMovementsLastSixMonths,
              ),
              data: incomeExpenseRows,
              chart: IncomeExpenseBarChart(data: state.incomeExpenseByMonth),
            ),
          ),
          _ChartCard(
            title: l10n.charts_monthlyBalance,
            child: AccessibleChart(
              title: l10n.charts_monthlyBalance,
              semanticsLabel: _summaryFor(
                balanceRows,
                l10n.charts_noMovementsLastSixMonths,
              ),
              data: balanceRows,
              chart: MonthlyBalanceBarChart(data: state.incomeExpenseByMonth),
            ),
          ),
        ],
      ),
    );
  }

  static List<({String label, String value})> _categoryRows(
    List<CategoryExpenseTotal> items,
  ) {
    return [
      for (final item in items)
        if (item.totalCents > 0)
          (
            label: item.categoryName,
            value: MoneyFormatter.formatCents(item.totalCents),
          ),
    ];
  }

  static String _summaryFor(
    List<({String label, String value})> rows,
    String emptyText,
  ) {
    if (rows.isEmpty) return emptyText;
    return rows.map((row) => '${row.label}: ${row.value}').join('; ');
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _ChartCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

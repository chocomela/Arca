import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../../core/formatters/money_formatter.dart';
import '../../../../../l10n/l10n.dart';
import '../../../state/charts_controller.dart';
import 'chart_utils.dart';

/// Barras agrupadas de ingresos (verde) y gastos (rojo) por mes.
class IncomeExpenseBarChart extends StatelessWidget {
  static const Color incomeColor = Color(0xFF16A34A);
  static const Color expenseColor = Color(0xFFDC2626);

  final List<MonthlyIncomeExpense> data;

  const IncomeExpenseBarChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final hasData = data.any(
      (month) => month.incomeCents > 0 || month.expenseCents > 0,
    );
    if (!hasData) {
      return ChartPlaceholder(message: l10n.charts_noMovementsLastSixMonths);
    }

    final maxCents = data.fold<int>(0, (currentMax, month) {
      final monthMax = math.max(month.incomeCents, month.expenseCents);
      return math.max(currentMax, monthMax);
    });
    final maxY = maxCents <= 0 ? 1.0 : maxCents * 1.2;
    final interval = maxY / 4;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ChartLegendDot(color: incomeColor, label: l10n.charts_income),
            const SizedBox(width: 16),
            ChartLegendDot(color: expenseColor, label: l10n.charts_expenses),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 184,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              minY: 0,
              maxY: maxY,
              barGroups: [
                for (var i = 0; i < data.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: data[i].incomeCents.toDouble(),
                        color: incomeColor,
                        width: 9,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                      BarChartRodData(
                        toY: data[i].expenseCents.toDouble(),
                        color: expenseColor,
                        width: 9,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ],
                  ),
              ],
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: interval,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: scheme.outlineVariant.withValues(alpha: 0.4),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 46,
                    interval: interval,
                    getTitlesWidget: (value, meta) {
                      return SideTitleWidget(
                        axisSide: meta.axisSide,
                        space: 4,
                        child: Text(
                          compactMoney(value),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 10,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final index = value.round();
                      if ((value - index).abs() > 0.001 ||
                          index < 0 ||
                          index >= data.length) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        axisSide: meta.axisSide,
                        space: 4,
                        child: Text(
                          monthLabelFromKey(data[index].monthKey),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => scheme.inverseSurface,
                  tooltipRoundedRadius: 8,
                  maxContentWidth: 160,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    if (groupIndex < 0 || groupIndex >= data.length) {
                      return null;
                    }
                    final month = data[groupIndex];
                    final isIncome = rodIndex == 0;
                    final amount = isIncome
                        ? month.incomeCents
                        : month.expenseCents;
                    final monthLabel = monthLabelFromKey(month.monthKey);
                    final formatted = MoneyFormatter.formatCents(amount);
                    return BarTooltipItem(
                      isIncome
                          ? l10n.charts_incomeTooltip(monthLabel, formatted)
                          : l10n.charts_expenseTooltip(monthLabel, formatted),
                      TextStyle(
                        color: scheme.onInverseSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

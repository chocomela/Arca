import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../../core/formatters/money_formatter.dart';
import '../../../../../l10n/l10n.dart';
import '../../../state/charts_controller.dart';
import 'chart_utils.dart';

/// Barras del balance neto mensual (ingresos - gastos), simétricas alrededor de 0.
class MonthlyBalanceBarChart extends StatelessWidget {
  static const Color positiveColor = Color(0xFF16A34A);
  static const Color negativeColor = Color(0xFFDC2626);

  final List<MonthlyIncomeExpense> data;

  const MonthlyBalanceBarChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final isEmpty =
        data.isEmpty ||
        data.every(
          (month) => month.incomeCents == 0 && month.expenseCents == 0,
        );
    if (isEmpty) {
      return ChartPlaceholder(message: l10n.charts_noMovementsLastSixMonths);
    }

    final nets = [
      for (final month in data) month.incomeCents - month.expenseCents,
    ];
    final maxAbs = nets.fold<int>(0, (current, net) {
      return math.max(current, net.abs());
    });
    final bound = maxAbs <= 0 ? 1.0 : maxAbs * 1.2;
    final interval = bound / 2;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ChartLegendDot(color: positiveColor, label: l10n.charts_surplus),
            const SizedBox(width: 16),
            ChartLegendDot(color: negativeColor, label: l10n.charts_deficit),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 184,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              minY: -bound,
              maxY: bound,
              barGroups: [
                for (var i = 0; i < data.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        fromY: 0,
                        toY: nets[i].toDouble(),
                        color: nets[i] >= 0 ? positiveColor : negativeColor,
                        width: 14,
                        borderRadius: nets[i] >= 0
                            ? const BorderRadius.vertical(
                                top: Radius.circular(4),
                              )
                            : const BorderRadius.vertical(
                                bottom: Radius.circular(4),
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
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: 0,
                    color: scheme.outline.withValues(alpha: 0.6),
                    strokeWidth: 1,
                  ),
                ],
              ),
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
                    reservedSize: 50,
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
                  maxContentWidth: 170,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    if (groupIndex < 0 || groupIndex >= data.length) {
                      return null;
                    }
                    final month = data[groupIndex];
                    return BarTooltipItem(
                      l10n.charts_netTooltip(
                        monthLabelFromKey(month.monthKey),
                        MoneyFormatter.formatSignedCents(nets[groupIndex]),
                      ),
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

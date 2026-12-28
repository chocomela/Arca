import 'package:flutter/material.dart';

import '../../../../../core/formatters/money_formatter.dart';
import '../../../../../l10n/l10n.dart';
import '../../../state/charts_controller.dart';
import 'chart_utils.dart';

/// Barras horizontales de gastos fijos, variables y hormiga.
class FixedVsVariableBarChart extends StatelessWidget {
  static const Color fixedColor = Color(0xFF2563EB);
  static const Color variableColor = Color(0xFFEA580C);
  static const Color antColor = Color(0xFF7C3AED);

  final FixedVsVariableSummary data;

  const FixedVsVariableBarChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final total = data.fixedCents + data.variableCents + data.antCents;
    if (total <= 0) {
      return ChartPlaceholder(
        message: l10n.charts_noExpensesThisMonth,
        height: 160,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _HorizontalBarRow(
            label: l10n.charts_fixed,
            cents: data.fixedCents,
            color: fixedColor,
            total: total,
          ),
          const SizedBox(height: 16),
          _HorizontalBarRow(
            label: l10n.charts_variable,
            cents: data.variableCents,
            color: variableColor,
            total: total,
          ),
          const SizedBox(height: 16),
          _HorizontalBarRow(
            label: l10n.charts_ant,
            cents: data.antCents,
            color: antColor,
            total: total,
          ),
        ],
      ),
    );
  }
}

class _HorizontalBarRow extends StatelessWidget {
  final String label;
  final int cents;
  final Color color;
  final int total;

  const _HorizontalBarRow({
    required this.label,
    required this.cents,
    required this.color,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final fraction = total <= 0 ? 0.0 : (cents / total).clamp(0.0, 1.0);
    final percent = total <= 0 ? 0 : (cents / total * 100).round();
    final tooltip = l10n.charts_barTooltip(
      label,
      MoneyFormatter.formatCents(cents),
      percent,
    );

    return Tooltip(
      message: tooltip,
      triggerMode: TooltipTriggerMode.tap,
      waitDuration: Duration.zero,
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final barWidth = constraints.maxWidth * fraction;
                return Container(
                  height: 20,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: barWidth,
                    height: 20,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 90,
            child: Text(
              MoneyFormatter.formatCents(cents),
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

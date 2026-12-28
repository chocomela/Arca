import 'package:flutter/material.dart';

import '../../../../../l10n/l10n.dart';
import '../../../state/charts_controller.dart';

/// Chip que compara el gasto del mes actual contra el mes anterior.
class ComparisonChip extends StatelessWidget {
  static const Color _increaseColor = Color(0xFFDC2626);
  static const Color _decreaseColor = Color(0xFF16A34A);

  final MonthComparisonSummary comparison;

  const ComparisonChip({super.key, required this.comparison});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final percent = comparison.percentChange;

    final String label;
    final Color color;
    if (percent == null) {
      label = l10n.charts_noPreviousMonthData;
      color = scheme.onSurfaceVariant;
    } else if (percent > 0) {
      label = l10n.charts_comparisonIncrease(percent.round());
      color = _increaseColor;
    } else if (percent < 0) {
      label = l10n.charts_comparisonDecrease(percent.round());
      color = _decreaseColor;
    } else {
      label = l10n.charts_comparisonEqual;
      color = scheme.onSurfaceVariant;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../../core/formatters/money_formatter.dart';
import '../../../../../l10n/l10n.dart';
import '../../../state/charts_controller.dart';

/// Card compacto con el gasto acumulado y la proyección de fin de mes.
class ProjectionCard extends StatelessWidget {
  final MonthProjectionSummary projection;

  const ProjectionCard({super.key, required this.projection});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final spent = MoneyFormatter.formatCents(projection.spentSoFarCents);
    final projected = MoneyFormatter.formatCents(projection.projectedCents);
    final ratio = projection.projectedCents <= 0
        ? 0.0
        : (projection.spentSoFarCents / projection.projectedCents)
              .clamp(0.0, 1.0)
              .toDouble();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.charts_projectionSummary(spent, projected),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 5,
              color: scheme.primary,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }
}

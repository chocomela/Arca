import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../domain/finances_models.dart';

/// Fila horizontal de chips de plantillas ordenadas por usageCount.
class TemplateChips extends StatelessWidget {
  final List<TransactionTemplate> templates;
  final Map<int, BankAccount> banksById;
  final int? selectedTemplateId;
  final ValueChanged<TransactionTemplate> onSelected;

  const TemplateChips({
    super.key,
    required this.templates,
    required this.banksById,
    required this.onSelected,
    this.selectedTemplateId,
  });

  @override
  Widget build(BuildContext context) {
    if (templates.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.txQuickTemplates,
          style: theme.textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: templates.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final tpl = templates[index];
              final isSelected = tpl.id == selectedTemplateId;
              final bank = tpl.bankId != null ? banksById[tpl.bankId!] : null;
              final currency = bank?.currency ?? 'USD';
              final amountLabel = tpl.amountCents != null
                  ? ' · ${MoneyFormatter.formatCents(tpl.amountCents!, currency: currency)}'
                  : '';

              return FilterChip(
                selected: isSelected,
                avatar: Icon(
                  tpl.direction == 'income'
                      ? Icons.arrow_downward_rounded
                      : Icons.bolt_outlined,
                  size: 16,
                  color: tpl.direction == 'income'
                      ? scheme.primary
                      : scheme.tertiary,
                ),
                label: Text('${tpl.name}$amountLabel'),
                onSelected: (_) => onSelected(tpl),
              );
            },
          ),
        ),
      ],
    );
  }
}

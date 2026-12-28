import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/categories_controller.dart';
import '../../state/scheduled_controller.dart';
import '../../state/transactions_controller.dart';
import 'category_visuals.dart';

/// Ejecuta la eliminación (soft-delete temporal en memoria) y muestra el
/// SnackBar de 5 segundos con opción para Deshacer.
Future<void> deleteTransactionsWithUndo({
  required BuildContext context,
  required WidgetRef ref,
  required List<int> ids,
}) async {
  if (ids.isEmpty) return;
  final ctrl = ref.read(transactionsControllerProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;

  try {
    final undoToken = await ctrl.deleteTransactions(ids);
    await ref.read(scheduledControllerProvider.notifier).refresh();
    HapticFeedback.mediumImpact();

    messenger.hideCurrentSnackBar();
    final count = ids.length;

    final controller = messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(l10n.txDeletedCount(count)),
        action: SnackBarAction(
          label: l10n.txUndo,
          onPressed: () async {
            try {
              await ctrl.restoreDeleted(undoToken);
              await ref.read(scheduledControllerProvider.notifier).refresh();
              HapticFeedback.lightImpact();
            } on ProfileException catch (e) {
              messenger.showSnackBar(SnackBar(content: Text(e.userMessage)));
            }
          },
        ),
      ),
    );

    controller.closed.then((reason) {
      if (reason != SnackBarClosedReason.action) {
        ctrl.discardUndo(undoToken);
      }
    });
  } on ProfileException catch (e) {
    if (!context.mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(e.userMessage)));
  }
}

class TransactionTile extends StatelessWidget {
  static final DateFormat _dateFormat = DateFormat('d MMM', 'es_VE');

  final FinanceTransaction transaction;
  final BankAccount? bank;
  final FinanceCategory? category;
  final CategoriesState? categoriesState;
  final bool selectionMode;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDeletePressed;

  const TransactionTile({
    super.key,
    required this.transaction,
    this.bank,
    this.category,
    this.categoriesState,
    this.selectionMode = false,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.onDeletePressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final isIncome = transaction.isIncome;
    final currency = bank?.currency ?? 'USD';
    final signedCents = isIncome
        ? transaction.amountCents
        : -transaction.amountCents;
    final amountText = MoneyFormatter.formatSignedCents(
      signedCents,
      currency: currency,
    );

    final categoryLabel = category == null
        ? l10n.txNoCategory
        : (categoriesState?.fullName(category!.id) ?? category!.name);
    final title = (transaction.description?.trim().isNotEmpty ?? false)
        ? transaction.description!
        : (category?.name ?? (isIncome ? l10n.txIncome : l10n.txExpense));

    final bankLabel = bank?.name ?? l10n.txDeletedAccount;
    final dateLabel = _dateFormat.format(transaction.date.toLocal());

    final catColor =
        CategoryVisuals.colorFromHex(category?.colorHex) ??
        (isIncome ? scheme.primary : scheme.secondary);
    final catIcon = CategoryVisuals.iconFor(
      category?.iconName,
      direction: transaction.direction,
    );
    final warningColor = Colors.orange.shade800;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: selected
          ? scheme.primaryContainer.withValues(alpha: 0.45)
          : scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: selected
            ? BorderSide(color: scheme.primary, width: 1.5)
            : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: selectionMode
            ? Checkbox(value: selected, onChanged: (_) => onTap?.call())
            : CircleAvatar(
                backgroundColor: transaction.decryptionFailed
                    ? Colors.orange.withValues(alpha: 0.16)
                    : catColor.withValues(alpha: 0.16),
                foregroundColor: transaction.decryptionFailed
                    ? warningColor
                    : catColor,
                child: Icon(
                  transaction.decryptionFailed
                      ? Icons.warning_amber_rounded
                      : catIcon,
                  size: 20,
                ),
              ),
        title: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            color: transaction.decryptionFailed ? warningColor : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$categoryLabel · $bankLabel · $dateLabel',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (transaction.isAntExpense ||
                (transaction.note?.isNotEmpty ?? false))
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  children: [
                    if (transaction.isAntExpense)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.tertiaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          l10n.txAntBadge,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onTertiaryContainer,
                          ),
                        ),
                      ),
                    if (transaction.note?.isNotEmpty ?? false)
                      Expanded(
                        child: Text(
                          transaction.note!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
        trailing: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.45,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  amountText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isIncome ? scheme.primary : scheme.error,
                  ),
                ),
              ),
              if (onDeletePressed != null && !selectionMode) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: l10n.commonDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 20,
                    semanticLabel: '',
                  ),
                  onPressed: onDeletePressed,
                ),
              ],
            ],
          ),
        ),
        onTap: onTap,
        onLongPress: onLongPress,
      ),
    );
  }
}

/// Muestra los detalles de un movimiento con acciones rápidas de duplicar y borrar.
Future<void> showTransactionDetailSheet({
  required BuildContext context,
  required WidgetRef ref,
  required FinanceTransaction transaction,
  BankAccount? bank,
  String? categoryLabel,
}) {
  final dateFull = DateFormat('EEE d MMM yyyy', 'es_VE');
  final currency = bank?.currency ?? 'USD';
  final signed = transaction.isIncome
      ? transaction.amountCents
      : -transaction.amountCents;

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final scheme = theme.colorScheme;
      final l10n = sheetContext.l10n;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              transaction.description ??
                  (transaction.isIncome ? l10n.txIncome : l10n.txExpense),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              MoneyFormatter.formatSignedCents(signed, currency: currency),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: transaction.isIncome ? scheme.primary : scheme.error,
              ),
            ),
            const SizedBox(height: 16),
            _DetailRow(
              icon: Icons.account_balance_outlined,
              label: l10n.txAccount,
              value: bank?.displayLabel ?? l10n.txDeletedAccount,
            ),
            _DetailRow(
              icon: Icons.category_outlined,
              label: l10n.txCategory,
              value: categoryLabel ?? l10n.txNoCategory,
            ),
            _DetailRow(
              icon: Icons.calendar_today_outlined,
              label: l10n.commonDate,
              value: dateFull.format(transaction.date.toLocal()),
            ),
            if (transaction.isAntExpense)
              _DetailRow(
                icon: Icons.coffee_outlined,
                label: l10n.txClassification,
                value: l10n.txAntExpense,
              ),
            if (transaction.note?.isNotEmpty ?? false)
              _DetailRow(
                icon: Icons.sticky_note_2_outlined,
                label: l10n.txNote,
                value: transaction.note!,
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(sheetContext).pop();
                      try {
                        await ref
                            .read(transactionsControllerProvider.notifier)
                            .duplicateTransaction(transaction.id);
                        HapticFeedback.mediumImpact();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.txDuplicated)),
                        );
                      } on ProfileException catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                      }
                    },
                    icon: const Icon(Icons.copy_outlined, semanticLabel: ''),
                    label: Text(l10n.txDuplicate),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.errorContainer,
                      foregroundColor: scheme.onErrorContainer,
                    ),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      deleteTransactionsWithUndo(
                        context: context,
                        ref: ref,
                        ids: [transaction.id],
                      );
                    },
                    icon: const Icon(Icons.delete_outline, semanticLabel: ''),
                    label: Text(l10n.commonDelete),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

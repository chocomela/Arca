import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:arca/l10n/l10n.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/banks_controller.dart';
import '../../state/categories_controller.dart';
import '../../state/scheduled_controller.dart';
import '../../state/transactions_controller.dart';

class PendingListSection extends ConsumerWidget {
  const PendingListSection({super.key});

  void _showSnack(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showUndoSnack(
    BuildContext context,
    WidgetRef ref,
    FinanceTransaction tx,
    String message,
  ) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final txCtrl = ref.read(transactionsControllerProvider.notifier);
    final scheduledCtrl = ref.read(scheduledControllerProvider.notifier);

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(message),
        action: SnackBarAction(
          label: context.l10n.scheduled_undo,
          onPressed: () async {
            try {
              final token = await txCtrl.deleteTransactions([tx.id]);
              txCtrl.discardUndo(token);
              await scheduledCtrl.refresh();
              HapticFeedback.lightImpact();
            } on ProfileException catch (e) {
              messenger.showSnackBar(SnackBar(content: Text(e.userMessage)));
            }
          },
        ),
      ),
    );
  }

  Future<void> _markPending(
    BuildContext context,
    WidgetRef ref, {
    required PendingItemView item,
    required String periodKey,
    required List<BankAccount> banks,
    required CategoriesState categoriesState,
  }) async {
    final result = await showDialog<_PendingConfirmResult>(
      context: context,
      builder: (_) => _PendingConfirmDialog(
        item: item,
        banks: banks,
        categoriesState: categoriesState,
      ),
    );
    if (result == null) return;

    try {
      final tx = await ref
          .read(scheduledControllerProvider.notifier)
          .markDone(
            scheduledItemId: item.id,
            date: result.date,
            periodKey: periodKey,
            bankId: result.bankId,
            categoryId: result.categoryId,
            descriptionOverride: result.descriptionOverride,
          );
      HapticFeedback.lightImpact();
      if (!context.mounted) return;
      final l10n = context.l10n;
      _showUndoSnack(
        context,
        ref,
        tx,
        item.isIncome
            ? l10n.scheduled_incomeRegistered(item.name)
            : l10n.scheduled_paymentRegistered(item.name),
      );
    } on ProfileException catch (e) {
      if (context.mounted) _showSnack(context, e.userMessage);
    }
  }

  Future<void> _payInstallment(
    BuildContext context,
    WidgetRef ref, {
    required InstallmentProgressView installment,
  }) async {
    final nextNumber = installment.nextInstallmentNumber;
    if (nextNumber == null) return;

    final pickedDate = await showDialog<DateTime>(
      context: context,
      builder: (_) => _InstallmentPayDialog(
        installment: installment,
        installmentNumber: nextNumber,
      ),
    );
    if (pickedDate == null) return;

    try {
      final tx = await ref
          .read(scheduledControllerProvider.notifier)
          .payInstallment(
            scheduledItemId: installment.id,
            installmentNumber: nextNumber,
            date: pickedDate,
          );
      HapticFeedback.lightImpact();
      if (!context.mounted) return;
      _showUndoSnack(
        context,
        ref,
        tx,
        context.l10n.scheduled_installmentPaid(nextNumber, installment.name),
      );
    } on ProfileException catch (e) {
      if (context.mounted) _showSnack(context, e.userMessage);
    }
  }

  Future<void> _confirmSkip(
    BuildContext context,
    WidgetRef ref, {
    required PendingItemView item,
    required String periodKey,
  }) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.scheduled_skipThisMonth),
        content: Text(
          item.isIncome
              ? l10n.scheduled_skipIncomeConfirm(item.name)
              : l10n.scheduled_skipExpenseConfirm(item.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.commonConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final tx = await ref
          .read(scheduledControllerProvider.notifier)
          .skipPending(scheduledItemId: item.id, periodKey: periodKey);
      HapticFeedback.lightImpact();
      if (!context.mounted) return;
      _showUndoSnack(context, ref, tx, l10n.scheduled_monthSkipped(item.name));
    } on ProfileException catch (e) {
      if (context.mounted) _showSnack(context, e.userMessage);
    }
  }

  Future<void> _showPendingActions(
    BuildContext context,
    WidgetRef ref, {
    required PendingItemView item,
    required String periodKey,
  }) async {
    final l10n = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  l10n.scheduled_dayAmount(
                    '${item.dayOfMonth}',
                    MoneyFormatter.formatCents(
                      item.amountCents,
                      currency: item.currency,
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.skip_next_outlined),
                title: Text(l10n.scheduled_skipThisMonth),
                subtitle: Text(
                  item.isIncome
                      ? l10n.scheduled_skipIncomeHint
                      : l10n.scheduled_skipExpenseHint,
                  style: theme.textTheme.bodySmall,
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _confirmSkip(context, ref, item: item, periodKey: periodKey);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheduledState = ref.watch(scheduledControllerProvider);
    final banksState = ref.watch(banksControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final pending = scheduledState.allPending;
    final installments = scheduledState.installments;
    final overdue = scheduledState.overdue;
    final periodKey = scheduledState.periodKey;

    final compactPendingEmpty =
        !scheduledState.loading && pending.isEmpty && installments.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.scheduled_pendingThisMonth,
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(width: 8),
            if (pending.isNotEmpty)
              Badge.count(
                count: pending.length,
                backgroundColor: scheme.secondary,
              ),
            if (!scheduledState.loading && pending.isEmpty)
              Flexible(
                child: Text(
                  l10n.scheduled_noPending,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
        if (scheduledState.loading && scheduledState.items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(),
          )
        else if (pending.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final item in pending)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Dismissible(
                key: ValueKey('pending_scheduled_${item.id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: scheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.skip_next_outlined,
                    color: scheme.onTertiaryContainer,
                  ),
                ),
                confirmDismiss: (_) async {
                  await _confirmSkip(
                    context,
                    ref,
                    item: item,
                    periodKey: periodKey,
                  );
                  return false;
                },
                child: _PendingTile(
                  item: item,
                  isOverdue: overdue.contains(item.id),
                  onTap: () => _markPending(
                    context,
                    ref,
                    item: item,
                    periodKey: periodKey,
                    banks: banksState.items,
                    categoriesState: categoriesState,
                  ),
                  onLongPress: () => _showPendingActions(
                    context,
                    ref,
                    item: item,
                    periodKey: periodKey,
                  ),
                ),
              ),
            ),
        ],
        SizedBox(height: compactPendingEmpty ? 8 : 12),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.scheduled_activeInstallments,
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (installments.isEmpty) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n.scheduled_noActiveInstallments,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (installments.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final installment in installments)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _InstallmentTile(
                installment: installment,
                onPay:
                    installment.nextInstallmentNumber == null ||
                        scheduledState.busy
                    ? null
                    : () => _payInstallment(
                        context,
                        ref,
                        installment: installment,
                      ),
              ),
            ),
        ],
      ],
    );
  }
}

class _PendingTile extends StatelessWidget {
  final PendingItemView item;
  final bool isOverdue;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _PendingTile({
    required this.item,
    required this.isOverdue,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isIncome = item.isIncome;
    final amount = MoneyFormatter.formatCents(
      item.amountCents,
      currency: item.currency,
    );
    final day = item.dayOfMonth?.toString() ?? '?';

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      child: ListTile(
        onTap: onTap,
        onLongPress: onLongPress,
        leading: CircleAvatar(
          backgroundColor: isIncome
              ? scheme.primaryContainer
              : scheme.tertiaryContainer,
          foregroundColor: isIncome
              ? scheme.onPrimaryContainer
              : scheme.onTertiaryContainer,
          child: Icon(
            isIncome
                ? Icons.arrow_downward_rounded
                : Icons.receipt_long_outlined,
            size: 20,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isOverdue) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.error,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  l10n.scheduled_overdue,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onError,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          isIncome
              ? l10n.scheduled_pendingIncomeDetail(day, amount)
              : l10n.scheduled_pendingExpenseDetail(day, amount),
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: isOverdue ? scheme.error : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _InstallmentTile extends StatelessWidget {
  final InstallmentProgressView installment;
  final VoidCallback? onPay;

  const _InstallmentTile({required this.installment, required this.onPay});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final next = installment.nextInstallmentNumber;
    final progress = installment.totalCount <= 0
        ? 0.0
        : (installment.paidCount / installment.totalCount).clamp(0.0, 1.0);

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.tertiaryContainer,
                  foregroundColor: scheme.onTertiaryContainer,
                  child: const Icon(Icons.credit_card_outlined, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        installment.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        l10n.scheduled_perUnitAmount(
                          MoneyFormatter.formatCents(
                            installment.amountCents,
                            currency: installment.currency,
                          ),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${installment.paidCount}/${installment.totalCount}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                FilledButton.tonal(
                  onPressed: onPay,
                  child: Text(
                    next != null
                        ? l10n.scheduled_payInstallment(next)
                        : l10n.scheduled_completed,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.scheduled_remainingAmount(
                      MoneyFormatter.formatCents(
                        installment.remainingCents,
                        currency: installment.currency,
                      ),
                    ),
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingConfirmResult {
  final DateTime date;
  final int? bankId;
  final int? categoryId;
  final String? descriptionOverride;

  const _PendingConfirmResult({
    required this.date,
    this.bankId,
    this.categoryId,
    this.descriptionOverride,
  });
}

class _PendingConfirmDialog extends StatefulWidget {
  final PendingItemView item;
  final List<BankAccount> banks;
  final CategoriesState categoriesState;

  const _PendingConfirmDialog({
    required this.item,
    required this.banks,
    required this.categoriesState,
  });

  @override
  State<_PendingConfirmDialog> createState() => _PendingConfirmDialogState();
}

class _PendingConfirmDialogState extends State<_PendingConfirmDialog> {
  static final DateFormat _dateFormat = DateFormat('EEE d MMM yyyy', 'es_VE');

  final _descCtrl = TextEditingController();
  late DateTime _date;
  int? _bankId;
  int? _categoryId;

  @override
  void initState() {
    super.initState();
    _date = DateTime.now();
    final item = widget.item;
    _bankId = widget.banks.any((b) => b.id == item.bankId) ? item.bankId : null;
    final category = widget.categoriesState.byId(item.categoryId);
    _categoryId = category != null && category.direction == _direction
        ? item.categoryId
        : null;
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  String get _direction => widget.item.isIncome ? 'income' : 'expense';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10, 12, 31),
      locale: const Locale('es', 'VE'),
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  List<({int id, String label})> _categoryOptions() {
    final filtered = widget.categoriesState.byDirection(_direction);
    final byParent = <int?, List<FinanceCategory>>{};
    for (final cat in filtered) {
      byParent.putIfAbsent(cat.parentId, () => []).add(cat);
    }
    final result = <({int id, String label})>[];
    void visit(int? parentId, String prefix) {
      final list = byParent[parentId];
      if (list == null) return;
      for (final item in list) {
        final label = prefix.isEmpty ? item.name : '$prefix > ${item.name}';
        result.add((id: item.id, label: label));
        visit(item.id, label);
      }
    }

    visit(null, '');
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final item = widget.item;
    final options = _categoryOptions();
    final validCategoryId = options.any((o) => o.id == _categoryId)
        ? _categoryId
        : null;
    final amount = MoneyFormatter.formatCents(
      item.amountCents,
      currency: item.currency,
    );
    final day = item.dayOfMonth?.toString() ?? '?';

    return AlertDialog(
      title: Text(item.name),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              item.isIncome
                  ? l10n.scheduled_pendingIncomeDetail(day, amount)
                  : l10n.scheduled_pendingExpenseDetail(day, amount),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              button: true,
              label: '${l10n.commonDate}: ${_dateFormat.format(_date)}',
              child: InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: l10n.commonDate,
                    prefixIcon: const Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(_dateFormat.format(_date)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              key: ValueKey('pending_bank_$_bankId'),
              initialValue: _bankId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.scheduled_bankLabel,
                prefixIcon: const Icon(Icons.account_balance_outlined),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(l10n.scheduled_noAccount),
                ),
                for (final bank in widget.banks)
                  DropdownMenuItem<int?>(
                    value: bank.id,
                    child: Text(bank.displayLabel),
                  ),
              ],
              onChanged: (value) => setState(() => _bankId = value),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              key: ValueKey('pending_category_${_direction}_$validCategoryId'),
              initialValue: validCategoryId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.scheduled_categoryLabel,
                prefixIcon: const Icon(Icons.category_outlined),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(l10n.scheduled_noCategory),
                ),
                for (final option in options)
                  DropdownMenuItem<int?>(
                    value: option.id,
                    child: Text(option.label),
                  ),
              ],
              onChanged: (value) => setState(() => _categoryId = value),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.scheduled_descriptionOptional,
                hintText: l10n.scheduled_descriptionHint(item.name),
                prefixIcon: const Icon(Icons.notes_outlined),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final override = _descCtrl.text.trim();
            Navigator.of(context).pop(
              _PendingConfirmResult(
                date: _date,
                bankId: _bankId,
                categoryId: validCategoryId,
                descriptionOverride: override.isEmpty ? null : override,
              ),
            );
          },
          child: Text(l10n.commonConfirm),
        ),
      ],
    );
  }
}

class _InstallmentPayDialog extends StatefulWidget {
  final InstallmentProgressView installment;
  final int installmentNumber;

  const _InstallmentPayDialog({
    required this.installment,
    required this.installmentNumber,
  });

  @override
  State<_InstallmentPayDialog> createState() => _InstallmentPayDialogState();
}

class _InstallmentPayDialogState extends State<_InstallmentPayDialog> {
  static final DateFormat _dateFormat = DateFormat('EEE d MMM yyyy', 'es_VE');
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _date = DateTime.now();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10, 12, 31),
      locale: const Locale('es', 'VE'),
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final installment = widget.installment;

    return AlertDialog(
      title: Text(l10n.scheduled_payInstallment(widget.installmentNumber)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${installment.name} · '
            '${MoneyFormatter.formatCents(installment.amountCents, currency: installment.currency)}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.scheduled_installmentOf(
              widget.installmentNumber,
              installment.totalCount,
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            button: true,
            label: '${l10n.commonDate}: ${_dateFormat.format(_date)}',
            child: InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.commonDate,
                  prefixIcon: const Icon(Icons.calendar_today_outlined),
                ),
                child: Text(_dateFormat.format(_date)),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_date),
          child: Text(l10n.commonConfirm),
        ),
      ],
    );
  }
}

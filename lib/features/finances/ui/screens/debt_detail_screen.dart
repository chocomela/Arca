import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../state/debts_controller.dart';
import '../widgets/add_debt_payment_sheet.dart';
import 'debt_form_screen.dart';

class DebtDetailScreen extends ConsumerStatefulWidget {
  final int debtId;

  const DebtDetailScreen({super.key, required this.debtId});

  @override
  ConsumerState<DebtDetailScreen> createState() => _DebtDetailScreenState();
}

class _DebtDetailScreenState extends ConsumerState<DebtDetailScreen> {
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  Future<List<DebtPaymentView>> _paymentsFuture = Future.value(
    const <DebtPaymentView>[],
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reloadPayments();
    });
  }

  void _reloadPayments() {
    final repo = ref.read(financesRepositoryProvider);
    setState(() {
      _paymentsFuture = repo == null
          ? Future.value(const <DebtPaymentView>[])
          : repo.listDebtPayments(widget.debtId);
    });
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit(DebtView debt) async {
    await Navigator.of(
      context,
    ).push<int>(MaterialPageRoute(builder: (_) => DebtFormScreen(debt: debt)));
    if (!mounted) return;
    await ref.read(debtsControllerProvider.notifier).refresh();
    _reloadPayments();
  }

  Future<void> _openPaymentSheet(DebtView debt) async {
    final l10n = context.l10n;
    final created = await showAddDebtPaymentSheet(context, debt: debt);
    if (!mounted) return;
    if (created == true) {
      _reloadPayments();
      _showSnack(l10n.debtDetail_paymentRegistered);
    }
  }

  Future<void> _deletePayment(DebtPaymentView payment) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.debtDetail_deletePaymentTitle),
        content: Text(l10n.debtDetail_deletePaymentConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(debtsControllerProvider.notifier)
          .deletePayment(payment.id);
      if (!mounted) return;
      _reloadPayments();
      _showSnack(l10n.debtDetail_paymentDeleted);
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    }
  }

  Future<void> _deleteDebt(DebtView debt) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.debts_deleteTitle),
        content: Text(l10n.debts_deleteConfirm(debt.counterparty)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.debts_deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(debtsControllerProvider.notifier).delete(debt.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final debtsState = ref.watch(debtsControllerProvider);
    final debt = debtsState.byId(widget.debtId);

    return Scaffold(
      appBar: AppBar(
        title: Text(debt?.counterparty ?? l10n.debts_title),
        actions: [
          if (debt != null) ...[
            IconButton(
              tooltip: l10n.debtDetail_editTooltip,
              onPressed: () => _edit(debt),
              icon: const Icon(Icons.edit_outlined, semanticLabel: ''),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'delete') _deleteDebt(debt);
              },
              itemBuilder: (_) => [
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, color: scheme.error),
                      const SizedBox(width: 8),
                      Text(
                        l10n.debts_deleteTitle,
                        style: TextStyle(color: scheme.error),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: debt == null
          ? Center(
              child: debtsState.loading
                  ? const CircularProgressIndicator()
                  : Text(l10n.debtDetail_notFound),
            )
          : RefreshIndicator(
              onRefresh: () async {
                await ref.read(debtsControllerProvider.notifier).refresh();
                _reloadPayments();
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  _DebtProgressCard(debt: debt, dateFormat: _dateFormat),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () => _openPaymentSheet(debt),
                    icon: const Icon(Icons.add, semanticLabel: ''),
                    label: Text(l10n.debtDetail_registerPayment),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    l10n.debtDetail_paymentsTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  FutureBuilder<List<DebtPaymentView>>(
                    future: _paymentsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (snapshot.hasError) {
                        return Card(
                          elevation: 0,
                          color: scheme.surfaceContainerLow,
                          child: ListTile(
                            leading: const Icon(Icons.error_outline),
                            title: Text(l10n.debtDetail_paymentsLoadError),
                            subtitle: Text(
                              snapshot.error is ProfileException
                                  ? (snapshot.error as ProfileException)
                                        .userMessage
                                  : l10n.commonTryAgain,
                            ),
                          ),
                        );
                      }
                      final payments =
                          snapshot.data ?? const <DebtPaymentView>[];
                      if (payments.isEmpty) {
                        return Card(
                          elevation: 0,
                          color: scheme.surfaceContainerLow,
                          child: ListTile(
                            leading: const Icon(Icons.payments_outlined),
                            title: Text(l10n.debtDetail_noPaymentsTitle),
                            subtitle: Text(l10n.debtDetail_noPaymentsSubtitle),
                          ),
                        );
                      }
                      return Column(
                        children: [
                          for (final payment in payments)
                            _PaymentTile(
                              payment: payment,
                              dateFormat: _dateFormat,
                              onDelete: () => _deletePayment(payment),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}

class _DebtProgressCard extends StatelessWidget {
  final DebtView debt;
  final DateFormat dateFormat;

  const _DebtProgressCard({required this.debt, required this.dateFormat});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final percent = (debt.progress * 100).round();
    final remaining = debt.remainingCents;
    final isOwedToMe = debt.direction == 'owed_to_me';

    return Card(
      elevation: 0,
      color: debt.isFullyPaid
          ? scheme.primaryContainer
          : scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    debt.isFullyPaid
                        ? l10n.debts_settled
                        : l10n.debtDetail_progressTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!debt.isActive)
                  Chip(label: Text(l10n.debts_inactiveChip))
                else if (debt.isFullyPaid)
                  Chip(label: Text(l10n.debts_paidChip))
                else if (debt.isOverdue)
                  Chip(
                    label: Text(l10n.debts_overdueChip),
                    backgroundColor: scheme.errorContainer,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  isOwedToMe ? Icons.call_received : Icons.call_made,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  isOwedToMe ? l10n.debts_owedToMe : l10n.debts_iOwe,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.savings_progressOfTarget(
                MoneyFormatter.formatCents(debt.totalPaidCents),
                MoneyFormatter.formatCents(debt.principalCents),
              ),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: debt.progress,
                minHeight: 10,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.savingsDetail_progressSummary(
                percent,
                debt.isFullyPaid
                    ? l10n.debtDetail_noBalance
                    : l10n.debts_remaining(
                        MoneyFormatter.formatCents(remaining),
                      ),
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.event_outlined,
              label: l10n.commonDate,
              value: dateFormat.format(debt.date),
            ),
            _InfoRow(
              icon: Icons.event_busy_outlined,
              label: l10n.debtDetail_dueDateLabel,
              value: debt.dueDate == null
                  ? l10n.debtForm_noDueDate
                  : (debt.isFullyPaid
                        ? dateFormat.format(debt.dueDate!)
                        : l10n.debtDetail_dueDateStatus(
                            dateFormat.format(debt.dueDate!),
                            _deadlineLabel(debt, l10n),
                          )),
            ),
            if (debt.notes != null && debt.notes!.trim().isNotEmpty)
              _InfoRow(
                icon: Icons.notes_outlined,
                label: l10n.commonNotes,
                value: debt.notes!,
              ),
          ],
        ),
      ),
    );
  }

  String _deadlineLabel(DebtView debt, AppLocalizations l10n) {
    final days = debt.daysRemaining;
    if (days == null) return '';
    if (debt.isOverdue || days < 0) return l10n.debts_overdueChip;
    return l10n.debts_daysRemaining(days);
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label: $value',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  final DebtPaymentView payment;
  final DateFormat dateFormat;
  final VoidCallback onDelete;

  const _PaymentTile({
    required this.payment,
    required this.dateFormat,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasNote = payment.note?.trim().isNotEmpty == true;
    final linked = payment.transactionId != null;
    final dateLabel = dateFormat.format(payment.date);

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
          child: const Icon(Icons.payments_outlined),
        ),
        title: Text(hasNote ? payment.note! : l10n.debtDetail_paymentFallback),
        subtitle: Text(
          linked ? l10n.debtDetail_paymentLinked(dateLabel) : dateLabel,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              MoneyFormatter.formatCents(payment.amountCents),
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            IconButton(
              tooltip: l10n.debtDetail_deletePaymentTooltip,
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, semanticLabel: ''),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/debts_controller.dart';
import 'debt_detail_screen.dart';
import 'debt_form_screen.dart';

class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  static const String _currency = 'USD';
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
  final _scrollCtrl = ScrollController();

  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(debtsControllerProvider.notifier).loadAll();
    });
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(debtsControllerProvider.notifier).loadMore();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm({DebtView? debt}) async {
    await Navigator.of(
      context,
    ).push<int>(MaterialPageRoute(builder: (_) => DebtFormScreen(debt: debt)));
    if (!mounted) return;
    await ref.read(debtsControllerProvider.notifier).refresh();
  }

  Future<void> _openDetail(DebtView debt) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => DebtDetailScreen(debtId: debt.id)),
    );
    if (!mounted) return;
    await ref.read(debtsControllerProvider.notifier).refresh();
  }

  Future<void> _confirmDelete(DebtView debt) async {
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
      _showSnack(l10n.debts_deleted);
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    }
  }

  Future<void> _showActions(DebtView debt) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                debt.counterparty,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                debt.isFullyPaid
                    ? l10n.debts_settled
                    : (debt.isActive
                          ? l10n.debts_activeStatus
                          : l10n.debts_inactiveStatus),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.commonEdit),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: Icon(
                debt.isActive
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              title: Text(
                debt.isActive ? l10n.debts_deactivate : l10n.debts_activate,
              ),
              onTap: () => Navigator.of(ctx).pop('toggle'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                l10n.debts_deleteAction,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    if (action == 'edit') {
      await _openForm(debt: debt);
      return;
    }
    if (action == 'toggle') {
      try {
        await ref
            .read(debtsControllerProvider.notifier)
            .setActive(debt.id, !debt.isActive);
        if (!mounted) return;
        _showSnack(
          debt.isActive ? l10n.debts_deactivated : l10n.debts_activated,
        );
      } on ProfileException catch (e) {
        if (!mounted) return;
        _showSnack(e.userMessage);
      }
      return;
    }
    if (action == 'delete') {
      await _confirmDelete(debt);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(debtsControllerProvider);
    final filtered = state.debts
        .where((debt) {
          if (_filter == 'all') return true;
          return debt.direction == _filter;
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.debts_title)),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: l10n.debts_new,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add, semanticLabel: ''),
        label: Text(l10n.debts_new),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(debtsControllerProvider.notifier).refresh();
        },
        child: Builder(
          builder: (context) {
            final children = <Widget>[
              if (state.error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    state.error!,
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _DebtsSummaryCard(
                totalOwedToMeCents: state.totalOwedToMeCents,
                totalIOweCents: state.totalIOweCents,
                activeCount: state.activeDebts.length,
                overdueCount: state.overdueDebts.length,
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'all',
                    label: Text(l10n.debts_filterAll),
                  ),
                  ButtonSegment(
                    value: 'owed_to_me',
                    label: Text(l10n.debts_owedToMe),
                  ),
                  ButtonSegment(value: 'i_owe', label: Text(l10n.debts_iOwe)),
                ],
                selected: {_filter},
                onSelectionChanged: (selection) =>
                    setState(() => _filter = selection.first),
              ),
              const SizedBox(height: 12),
              if (state.loading && state.debts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.debts.isEmpty)
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.handshake_outlined),
                    title: Text(l10n.debts_emptyTitle),
                    subtitle: Text(l10n.debts_emptySubtitle),
                  ),
                )
              else if (filtered.isEmpty)
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.inbox_outlined),
                    title: Text(l10n.debts_emptyFiltered),
                  ),
                )
              else
                for (final debt in filtered)
                  _DebtCard(
                    debt: debt,
                    currency: _currency,
                    dateFormat: _dateFormat,
                    onTap: () => _openDetail(debt),
                    onLongPress: () => _showActions(debt),
                  ),
              const SizedBox(height: 24),
              Center(
                child: state.loadingMore
                    ? const CircularProgressIndicator()
                    : const SizedBox.shrink(),
              ),
            ];
            return ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: children.length,
              itemBuilder: (_, index) => children[index],
            );
          },
        ),
      ),
    );
  }
}

class _DebtsSummaryCard extends StatelessWidget {
  final int totalOwedToMeCents;
  final int totalIOweCents;
  final int activeCount;
  final int overdueCount;

  const _DebtsSummaryCard({
    required this.totalOwedToMeCents,
    required this.totalIOweCents,
    required this.activeCount,
    required this.overdueCount,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 0,
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.handshake_outlined),
                const SizedBox(width: 8),
                Text(
                  l10n.debts_summaryTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.debts_owedToMe,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onPrimaryContainer.withValues(
                            alpha: 0.78,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        MoneyFormatter.formatCents(
                          totalOwedToMeCents,
                          currency: 'USD',
                        ),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.debts_iOwe,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onPrimaryContainer.withValues(
                            alpha: 0.78,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        MoneyFormatter.formatCents(
                          totalIOweCents,
                          currency: 'USD',
                        ),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.debts_summaryCounts(activeCount, overdueCount),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onPrimaryContainer.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  final DebtView debt;
  final String currency;
  final DateFormat dateFormat;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _DebtCard({
    required this.debt,
    required this.currency,
    required this.dateFormat,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final percent = (debt.progress * 100).round();
    final isOwedToMe = debt.direction == 'owed_to_me';
    final directionLabel = isOwedToMe ? l10n.debts_owedToMe : l10n.debts_iOwe;
    final statusColor = debt.isFullyPaid
        ? scheme.primary
        : (debt.isOverdue ? scheme.error : scheme.onSurfaceVariant);

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: '${debt.counterparty}, $directionLabel',
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: isOwedToMe
                          ? scheme.primaryContainer
                          : scheme.secondaryContainer,
                      foregroundColor: isOwedToMe
                          ? scheme.onPrimaryContainer
                          : scheme.onSecondaryContainer,
                      child: Icon(
                        isOwedToMe ? Icons.call_received : Icons.call_made,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            debt.counterparty,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            directionLabel,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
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
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: debt.progress,
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.debts_paidOfTotal(
                          MoneyFormatter.formatCents(
                            debt.totalPaidCents,
                            currency: currency,
                          ),
                          MoneyFormatter.formatCents(
                            debt.principalCents,
                            currency: currency,
                          ),
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '$percent%',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  debt.isFullyPaid
                      ? l10n.debts_settled
                      : l10n.debts_remaining(
                          MoneyFormatter.formatCents(
                            debt.remainingCents,
                            currency: currency,
                          ),
                        ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: debt.isFullyPaid
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
                if (debt.dueDate != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.event_outlined,
                        size: 15,
                        color: debt.isOverdue
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          debt.isFullyPaid
                              ? l10n.debts_dueDate(
                                  dateFormat.format(debt.dueDate!),
                                )
                              : l10n.debts_dueDateWithStatus(
                                  dateFormat.format(debt.dueDate!),
                                  _deadlineLabel(debt, l10n),
                                ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: debt.isOverdue
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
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

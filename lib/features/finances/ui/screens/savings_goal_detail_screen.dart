import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../state/banks_controller.dart';
import '../../state/savings_controller.dart';
import '../widgets/add_savings_contribution_sheet.dart';
import 'savings_goal_form_screen.dart';

class SavingsGoalDetailScreen extends ConsumerStatefulWidget {
  final int goalId;

  const SavingsGoalDetailScreen({super.key, required this.goalId});

  @override
  ConsumerState<SavingsGoalDetailScreen> createState() =>
      _SavingsGoalDetailScreenState();
}

class _SavingsGoalDetailScreenState
    extends ConsumerState<SavingsGoalDetailScreen> {
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  Future<List<SavingsContributionView>> _contributionsFuture = Future.value(
    const <SavingsContributionView>[],
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reloadContributions();
    });
  }

  void _reloadContributions() {
    final repo = ref.read(financesRepositoryProvider);
    setState(() {
      _contributionsFuture = repo == null
          ? Future.value(const <SavingsContributionView>[])
          : repo.listSavingsContributions(widget.goalId);
    });
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit(SavingsGoalView goal) async {
    await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => SavingsGoalFormScreen(goal: goal)),
    );
    if (!mounted) return;
    await ref.read(savingsControllerProvider.notifier).refresh();
    _reloadContributions();
  }

  Future<void> _openContributionSheet(
    SavingsGoalView goal,
    String currency, {
    required bool withdrawal,
  }) async {
    final l10n = context.l10n;
    final created = await showAddSavingsContributionSheet(
      context,
      goal: goal,
      currency: currency,
      initialType: withdrawal ? 'withdrawal' : 'contribution',
    );
    if (!mounted) return;
    if (created == true) {
      _reloadContributions();
      _showSnack(
        withdrawal
            ? l10n.savingsDetail_withdrawalRegistered
            : l10n.savingsDetail_contributionRegistered,
      );
    }
  }

  Future<void> _deleteContribution(SavingsContributionView contribution) async {
    final l10n = context.l10n;
    final isWithdrawal = contribution.amountCents < 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.savingsDetail_deleteMovementTitle),
        content: Text(
          isWithdrawal
              ? l10n.savingsDetail_deleteWithdrawalConfirm
              : l10n.savingsDetail_deleteContributionConfirm,
        ),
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
          .read(savingsControllerProvider.notifier)
          .deleteContribution(contribution.id);
      if (!mounted) return;
      _reloadContributions();
      _showSnack(l10n.savingsDetail_movementDeleted);
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    }
  }

  Future<void> _deleteGoal(SavingsGoalView goal) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.savings_deleteGoalTitle),
        content: Text(l10n.savings_deleteGoalConfirm(goal.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.savings_deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(savingsControllerProvider.notifier).delete(goal.id);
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
    final savingsState = ref.watch(savingsControllerProvider);
    final banksState = ref.watch(banksControllerProvider);
    final goal = savingsState.byId(widget.goalId);
    final currency = goal?.bankId == null
        ? 'USD'
        : (banksState.byId(goal!.bankId)?.currency ?? 'USD');

    return Scaffold(
      appBar: AppBar(
        title: Text(goal?.name ?? l10n.savingsDetail_title),
        actions: [
          if (goal != null) ...[
            IconButton(
              tooltip: l10n.savingsDetail_editTooltip,
              onPressed: () => _edit(goal),
              icon: const Icon(Icons.edit_outlined, semanticLabel: ''),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'delete') _deleteGoal(goal);
              },
              itemBuilder: (_) => [
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, color: scheme.error),
                      const SizedBox(width: 8),
                      Text(
                        l10n.savingsDetail_deleteAction,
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
      body: goal == null
          ? Center(
              child: savingsState.loading
                  ? const CircularProgressIndicator()
                  : Text(l10n.savingsDetail_notFound),
            )
          : RefreshIndicator(
              onRefresh: () async {
                await ref.read(savingsControllerProvider.notifier).refresh();
                _reloadContributions();
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  _GoalProgressCard(goal: goal, currency: currency),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => _openContributionSheet(
                            goal,
                            currency,
                            withdrawal: false,
                          ),
                          icon: const Icon(Icons.add, semanticLabel: ''),
                          label: Text(l10n.savingsDetail_contribute),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openContributionSheet(
                            goal,
                            currency,
                            withdrawal: true,
                          ),
                          icon: const Icon(Icons.remove, semanticLabel: ''),
                          label: Text(l10n.savingsDetail_withdraw),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    l10n.savingsDetail_contributionsTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  FutureBuilder<List<SavingsContributionView>>(
                    future: _contributionsFuture,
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
                            title: Text(l10n.savingsDetail_loadError),
                            subtitle: Text(
                              snapshot.error is ProfileException
                                  ? (snapshot.error as ProfileException)
                                        .userMessage
                                  : l10n.savingsDetail_tryAgain,
                            ),
                          ),
                        );
                      }
                      final contributions =
                          snapshot.data ?? const <SavingsContributionView>[];
                      if (contributions.isEmpty) {
                        return Card(
                          elevation: 0,
                          color: scheme.surfaceContainerLow,
                          child: ListTile(
                            leading: const Icon(Icons.savings_outlined),
                            title: Text(l10n.savingsDetail_emptyTitle),
                            subtitle: Text(l10n.savingsDetail_emptySubtitle),
                          ),
                        );
                      }
                      return Column(
                        children: [
                          for (final contribution in contributions)
                            _ContributionTile(
                              contribution: contribution,
                              currency: currency,
                              dateFormat: _dateFormat,
                              onDelete: () => _deleteContribution(contribution),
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

class _GoalProgressCard extends StatelessWidget {
  final SavingsGoalView goal;
  final String currency;

  const _GoalProgressCard({required this.goal, required this.currency});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final percent = (goal.progress * 100).round();
    final remaining = goal.remainingCents;
    final deadlineText = goal.deadline == null
        ? null
        : DateFormat('dd/MM/yyyy').format(goal.deadline!);

    return Card(
      elevation: 0,
      color: goal.isCompleted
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
                    goal.isCompleted
                        ? l10n.savings_goalCompleted
                        : l10n.savingsDetail_progressTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!goal.isActive)
                  Chip(label: Text(l10n.savings_statusInactive))
                else if (goal.isCompleted)
                  Chip(label: Text(l10n.savings_statusCompleted))
                else if (goal.isOverdue)
                  Chip(
                    label: Text(l10n.savings_statusOverdue),
                    backgroundColor: scheme.errorContainer,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.savings_progressOfTarget(
                MoneyFormatter.formatCents(
                  goal.currentCents,
                  currency: currency,
                ),
                MoneyFormatter.formatCents(
                  goal.targetCents,
                  currency: currency,
                ),
              ),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: goal.progress,
                minHeight: 10,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.savingsDetail_progressSummary(
                percent,
                remaining > 0
                    ? l10n.savings_remainingAmount(
                        MoneyFormatter.formatCents(
                          remaining,
                          currency: currency,
                        ),
                      )
                    : l10n.savingsDetail_goalReached,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.event_outlined,
              label: l10n.savings_deadlineLabel,
              value: deadlineText == null
                  ? l10n.savings_noDeadline
                  : (goal.isCompleted
                        ? deadlineText
                        : l10n.savingsDetail_deadlineValue(
                            deadlineText,
                            _deadlineLabel(l10n),
                          )),
            ),
            if (goal.bankName != null)
              _InfoRow(
                icon: Icons.account_balance_outlined,
                label: l10n.savingsDetail_account,
                value: goal.bankName!,
              ),
            if (goal.notes != null && goal.notes!.trim().isNotEmpty)
              _InfoRow(
                icon: Icons.notes_outlined,
                label: l10n.commonNotes,
                value: goal.notes!,
              ),
          ],
        ),
      ),
    );
  }

  String _deadlineLabel(AppLocalizations l10n) {
    final days = goal.daysRemaining;
    if (days == null) return '';
    if (goal.isOverdue || days < 0) return l10n.savings_statusOverdue;
    return l10n.savings_daysRemaining(days);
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

class _ContributionTile extends StatelessWidget {
  final SavingsContributionView contribution;
  final String currency;
  final DateFormat dateFormat;
  final VoidCallback onDelete;

  const _ContributionTile({
    required this.contribution,
    required this.currency,
    required this.dateFormat,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isWithdrawal = contribution.amountCents < 0;
    final color = isWithdrawal ? scheme.error : scheme.primary;

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          foregroundColor: color,
          child: Icon(isWithdrawal ? Icons.remove : Icons.add),
        ),
        title: Text(
          contribution.note?.trim().isNotEmpty == true
              ? contribution.note!
              : (isWithdrawal
                    ? l10n.savingsSheet_withdrawal
                    : l10n.savingsSheet_contribution),
        ),
        subtitle: Text(dateFormat.format(contribution.date)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              MoneyFormatter.formatSignedCents(
                contribution.amountCents,
                currency: currency,
              ),
              style: theme.textTheme.titleSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
            IconButton(
              tooltip: l10n.savingsDetail_deleteMovementTitle,
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, semanticLabel: ''),
            ),
          ],
        ),
      ),
    );
  }
}

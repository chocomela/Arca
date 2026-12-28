import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../../l10n/l10n.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/banks_controller.dart';
import '../../state/savings_controller.dart';
import 'savings_goal_detail_screen.dart';
import 'savings_goal_form_screen.dart';

class SavingsGoalsScreen extends ConsumerStatefulWidget {
  const SavingsGoalsScreen({super.key});

  @override
  ConsumerState<SavingsGoalsScreen> createState() => _SavingsGoalsScreenState();
}

class _SavingsGoalsScreenState extends ConsumerState<SavingsGoalsScreen> {
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(savingsControllerProvider.notifier).loadAll();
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
      ref.read(savingsControllerProvider.notifier).loadMore();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _currencyFor(SavingsGoalView goal, BanksState banksState) {
    if (goal.bankId == null) return 'USD';
    return banksState.byId(goal.bankId)?.currency ?? 'USD';
  }

  Future<void> _openForm({SavingsGoalView? goal}) async {
    await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => SavingsGoalFormScreen(goal: goal)),
    );
    if (!mounted) return;
    await ref.read(savingsControllerProvider.notifier).refresh();
  }

  Future<void> _openDetail(SavingsGoalView goal) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SavingsGoalDetailScreen(goalId: goal.id),
      ),
    );
    if (!mounted) return;
    await ref.read(savingsControllerProvider.notifier).refresh();
  }

  Future<void> _confirmDelete(SavingsGoalView goal) async {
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
      _showSnack(l10n.savings_goalDeleted);
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    }
  }

  Future<void> _showActions(SavingsGoalView goal) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                goal.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                goal.isCompleted
                    ? l10n.savings_goalCompleted
                    : (goal.isActive
                          ? l10n.savings_goalActiveStatus
                          : l10n.savings_goalInactiveStatus),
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
                goal.isActive
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              title: Text(
                goal.isActive ? l10n.savings_deactivate : l10n.savings_activate,
              ),
              onTap: () => Navigator.of(ctx).pop('toggle'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                l10n.savings_deleteAction,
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
      await _openForm(goal: goal);
      return;
    }
    if (action == 'toggle') {
      try {
        await ref
            .read(savingsControllerProvider.notifier)
            .setActive(goal.id, !goal.isActive);
        if (!mounted) return;
        _showSnack(
          goal.isActive
              ? l10n.savings_goalDeactivated
              : l10n.savings_goalActivated,
        );
      } on ProfileException catch (e) {
        if (!mounted) return;
        _showSnack(e.userMessage);
      }
      return;
    }
    if (action == 'delete') {
      await _confirmDelete(goal);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(savingsControllerProvider);
    final banksState = ref.watch(banksControllerProvider);
    final activeGoals = state.activeGoals;
    final completedCount = state.completedGoals.length;
    final totalSaved = state.totalSavedCents;
    final totalTarget = state.totalTargetCents;
    final totalProgress = totalTarget <= 0
        ? 0.0
        : (totalSaved / totalTarget).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.savings_goalsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: l10n.savings_newGoal,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add, semanticLabel: ''),
        label: Text(l10n.savings_newGoal),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(savingsControllerProvider.notifier).refresh();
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
              if (activeGoals.isNotEmpty) ...[
                Card(
                  elevation: 0,
                  color: scheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.savings_outlined),
                            const SizedBox(width: 8),
                            Text(
                              l10n.savings_totalSavings,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.savings_progressOfTarget(
                            MoneyFormatter.formatCents(totalSaved),
                            MoneyFormatter.formatCents(totalTarget),
                          ),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: totalProgress,
                            minHeight: 10,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.savings_goalCounts(
                            activeGoals.length,
                            completedCount,
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (state.loading && state.goals.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.goals.isEmpty)
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.savings_outlined),
                    title: Text(l10n.savings_emptyTitle),
                    subtitle: Text(l10n.savings_emptySubtitle),
                  ),
                )
              else
                for (final goal in state.goals)
                  _SavingsGoalCard(
                    goal: goal,
                    currency: _currencyFor(goal, banksState),
                    dateFormat: _dateFormat,
                    onTap: () => _openDetail(goal),
                    onLongPress: () => _showActions(goal),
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

class _SavingsGoalCard extends StatelessWidget {
  final SavingsGoalView goal;
  final String currency;
  final DateFormat dateFormat;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _SavingsGoalCard({
    required this.goal,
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
    final percent = (goal.progress * 100).round();
    final remaining = goal.remainingCents;
    final statusColor = goal.isCompleted
        ? scheme.primary
        : (goal.isOverdue ? scheme.error : scheme.onSurfaceVariant);

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: l10n.a11y_open_savings_goal(goal.name),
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
                      backgroundColor: goal.isCompleted
                          ? scheme.primaryContainer
                          : scheme.secondaryContainer,
                      foregroundColor: goal.isCompleted
                          ? scheme.onPrimaryContainer
                          : scheme.onSecondaryContainer,
                      child: Icon(
                        goal.isCompleted ? Icons.check : Icons.savings_outlined,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            goal.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (goal.bankName != null)
                            Text(
                              goal.bankName!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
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
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: goal.progress,
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${MoneyFormatter.formatCents(goal.currentCents, currency: currency)}'
                        ' / '
                        '${MoneyFormatter.formatCents(goal.targetCents, currency: currency)}',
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
                  goal.isCompleted
                      ? l10n.savings_goalCompleted
                      : l10n.savings_remainingAmount(
                          MoneyFormatter.formatCents(
                            remaining,
                            currency: currency,
                          ),
                        ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: goal.isCompleted
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
                if (goal.deadline != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.event_outlined,
                        size: 15,
                        color: goal.isOverdue
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          goal.isCompleted
                              ? l10n.savings_deadlineWithDate(
                                  dateFormat.format(goal.deadline!),
                                )
                              : l10n.savings_deadlineWithDateStatus(
                                  dateFormat.format(goal.deadline!),
                                  _deadlineLabel(l10n, goal),
                                ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: goal.isOverdue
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

  String _deadlineLabel(AppLocalizations l10n, SavingsGoalView goal) {
    final days = goal.daysRemaining;
    if (days == null) return '';
    if (goal.isOverdue || days < 0) return l10n.savings_statusOverdue;
    return l10n.savings_daysRemaining(days);
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arca/l10n/l10n.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/widgets/app_card.dart';
import '../../../../core/theme/widgets/empty_state.dart';
import '../../../../core/theme/widgets/money_text.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/banks_controller.dart';
import '../../state/categories_controller.dart';
import '../../state/scheduled_controller.dart';
import 'scheduled_form_screen.dart';

class ScheduledScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;

  const ScheduledScreen({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<ScheduledScreen> createState() => _ScheduledScreenState();
}

class _ScheduledScreenState extends ConsumerState<ScheduledScreen>
    with SingleTickerProviderStateMixin {
  static const _tabKinds = ['fixed_expense', 'income', 'installment'];

  String _tabLabel(AppLocalizations l10n, String kind) {
    switch (kind) {
      case 'income':
        return l10n.scheduled_tabIncome;
      case 'installment':
        return l10n.scheduled_tabInstallments;
      default:
        return l10n.scheduled_tabFixedExpenses;
    }
  }

  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    final safeInitial = widget.initialTabIndex.clamp(0, _tabKinds.length - 1);
    _tabController = TabController(
      length: _tabKinds.length,
      initialIndex: safeInitial,
      vsync: this,
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(scheduledControllerProvider.notifier).refresh();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm(String kind, {ScheduledItemView? existing}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ScheduledFormScreen(kind: kind, existing: existing),
      ),
    );
  }

  Future<void> _toggleActive(ScheduledItemView item) async {
    final l10n = context.l10n;
    try {
      await ref
          .read(scheduledControllerProvider.notifier)
          .setScheduledItemActive(item.id, !item.isActive);
      HapticFeedback.lightImpact();
      _showSnack(
        item.isActive ? l10n.scheduled_deactivated : l10n.scheduled_activated,
      );
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _delete(ScheduledItemView item) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.scheduled_deleteTitle(item.name)),
        content: Text(l10n.scheduled_deleteMessage),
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
    if (confirmed != true) return;
    try {
      await ref
          .read(scheduledControllerProvider.notifier)
          .deleteScheduledItem(item.id);
      HapticFeedback.mediumImpact();
      _showSnack(l10n.scheduled_deleted);
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _payInstallment(
    ScheduledItemView item,
    InstallmentProgressView progress,
  ) async {
    final nextNumber = progress.nextInstallmentNumber;
    if (nextNumber == null) return;
    final l10n = context.l10n;
    final banks = ref.read(banksControllerProvider).items;

    final result = await showDialog<({DateTime date, int? bankId})>(
      context: context,
      builder: (_) => _ScheduledInstallmentPayDialog(
        item: item,
        progress: progress,
        installmentNumber: nextNumber,
        banks: banks,
      ),
    );
    if (result == null) return;
    try {
      await ref
          .read(scheduledControllerProvider.notifier)
          .payInstallment(
            scheduledItemId: item.id,
            installmentNumber: nextNumber,
            date: result.date,
            bankId: result.bankId,
          );
      HapticFeedback.lightImpact();
      _showSnack(l10n.scheduled_installmentPaid(nextNumber, item.name));
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _showActions(ScheduledItemView item) async {
    final l10n = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        final scheme = Theme.of(sheetCtx).colorScheme;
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
                  item.kind == 'installment'
                      ? l10n.scheduled_installmentsCount(
                          item.totalInstallments ?? 0,
                        )
                      : l10n.scheduled_day('${item.dayOfMonth}'),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(l10n.commonEdit),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _openForm(item.kind, existing: item);
                },
              ),
              ListTile(
                leading: Icon(
                  item.isActive
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                ),
                title: Text(
                  item.isActive
                      ? l10n.scheduled_deactivate
                      : l10n.scheduled_activate,
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _toggleActive(item);
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline, color: scheme.error),
                title: Text(
                  l10n.commonDelete,
                  style: TextStyle(color: scheme.error),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _delete(item);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(scheduledControllerProvider);
    final banksState = ref.watch(banksControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final banksById = {for (final bank in banksState.items) bank.id: bank};
    final progressById = {for (final item in state.installments) item.id: item};
    final currentKind = _tabKinds[_tabController.index];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.scheduled_title),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            for (final kind in _tabKinds) Tab(text: _tabLabel(l10n, kind)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: l10n.scheduled_new,
        onPressed: () => _openForm(currentKind),
        icon: const Icon(Icons.add, semanticLabel: ''),
        label: Text(l10n.scheduled_new),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          for (final kind in _tabKinds)
            _ScheduledTabList(
              kind: kind,
              items: state.byKind(kind),
              loading: state.loading,
              errorMessage: state.errorMessage,
              banksById: banksById,
              categoriesState: categoriesState,
              progressById: progressById,
              onTap: (item) => _openForm(item.kind, existing: item),
              onLongPress: _showActions,
              onPayInstallment: _payInstallment,
              onRefresh: () =>
                  ref.read(scheduledControllerProvider.notifier).refresh(),
            ),
        ],
      ),
    );
  }
}

class _ScheduledTabList extends StatelessWidget {
  final String kind;
  final List<ScheduledItemView> items;
  final bool loading;
  final String? errorMessage;
  final Map<int, BankAccount> banksById;
  final CategoriesState categoriesState;
  final Map<int, InstallmentProgressView> progressById;
  final ValueChanged<ScheduledItemView> onTap;
  final ValueChanged<ScheduledItemView> onLongPress;
  final void Function(ScheduledItemView, InstallmentProgressView)
  onPayInstallment;
  final Future<void> Function() onRefresh;

  const _ScheduledTabList({
    required this.kind,
    required this.items,
    required this.loading,
    required this.errorMessage,
    required this.banksById,
    required this.categoriesState,
    required this.progressById,
    required this.onTap,
    required this.onLongPress,
    required this.onPayInstallment,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (loading && items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: items.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(24, 48, 24, 120),
              children: [
                EmptyState(
                  icon: kind == 'income'
                      ? Icons.savings_outlined
                      : (kind == 'installment'
                            ? Icons.credit_card_outlined
                            : Icons.receipt_long_outlined),
                  title: kind == 'income'
                      ? l10n.scheduled_emptyIncome
                      : (kind == 'installment'
                            ? l10n.scheduled_emptyInstallments
                            : l10n.scheduled_emptyFixedExpenses),
                  subtitle: errorMessage ?? l10n.scheduled_emptyHint,
                  action: errorMessage != null
                      ? OutlinedButton(
                          onPressed: () => onRefresh(),
                          child: Text(l10n.commonRetry),
                        )
                      : null,
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                120,
              ),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final item = items[index];
                final bank = item.bankId != null
                    ? banksById[item.bankId!]
                    : null;
                final currency = bank?.currency ?? 'VES';
                final categoryLabel = item.categoryId != null
                    ? categoriesState.fullName(item.categoryId)
                    : l10n.scheduled_noCategory;
                final bankLabel = bank?.name ?? l10n.scheduled_noAccount;
                final progress = progressById[item.id];
                final isInstallment = item.kind == 'installment';

                final String detail;
                if (isInstallment) {
                  final total =
                      progress?.totalCount ?? item.totalInstallments ?? 0;
                  final paid = progress?.paidCount ?? 0;
                  detail = l10n.scheduled_installmentDetail(
                    paid,
                    total,
                    MoneyFormatter.formatCents(
                      item.amountCents,
                      currency: currency,
                    ),
                  );
                } else {
                  detail = l10n.scheduled_dayAmount(
                    '${item.dayOfMonth}',
                    MoneyFormatter.formatCents(
                      item.amountCents,
                      currency: currency,
                    ),
                  );
                }

                final IconData icon;
                final Color iconColor;
                if (item.kind == 'income') {
                  icon = Icons.arrow_downward_rounded;
                  iconColor = scheme.primary;
                } else if (isInstallment) {
                  icon = Icons.credit_card_outlined;
                  iconColor = scheme.tertiary;
                } else {
                  icon = Icons.receipt_long_outlined;
                  iconColor = scheme.secondary;
                }

                final totalCount =
                    progress?.totalCount ?? item.totalInstallments ?? 0;
                final paidCount = progress?.paidCount ?? 0;
                final progressRatio = totalCount <= 0
                    ? 0.0
                    : (paidCount / totalCount).clamp(0.0, 1.0);
                final nextNumber = progress?.nextInstallmentNumber;

                return AppCard(
                  padding: EdgeInsets.zero,
                  onTap: () => onTap(item),
                  onLongPress: () => onLongPress(item),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              (item.isActive ? iconColor : scheme.outline)
                                  .withValues(alpha: 0.16),
                          foregroundColor: item.isActive
                              ? iconColor
                              : scheme.outline,
                          child: Icon(icon, size: 20),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: item.isActive
                                      ? null
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (!item.isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.sm,
                                  ),
                                ),
                                child: Text(
                                  l10n.scheduled_inactive,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              detail,
                              style: const TextStyle(
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            Text(
                              '$bankLabel · $categoryLabel',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        trailing: const Icon(Icons.more_vert, size: 18),
                      ),
                      if (isInstallment && progress != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.md,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                child: LinearProgressIndicator(
                                  value: progressRatio,
                                  minHeight: 8,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  Expanded(
                                    child: MoneyText(
                                      progress.remainingCents,
                                      currency: currency,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                  if (item.isActive && nextNumber != null)
                                    FilledButton.tonal(
                                      onPressed: () =>
                                          onPayInstallment(item, progress),
                                      child: Text(
                                        l10n.scheduled_payInstallment(
                                          nextNumber,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _ScheduledInstallmentPayDialog extends StatefulWidget {
  final ScheduledItemView item;
  final InstallmentProgressView progress;
  final int installmentNumber;
  final List<BankAccount> banks;

  const _ScheduledInstallmentPayDialog({
    required this.item,
    required this.progress,
    required this.installmentNumber,
    required this.banks,
  });

  @override
  State<_ScheduledInstallmentPayDialog> createState() =>
      _ScheduledInstallmentPayDialogState();
}

class _ScheduledInstallmentPayDialogState
    extends State<_ScheduledInstallmentPayDialog> {
  DateTime _selectedDate = DateTime.now();
  int? _selectedBankId;

  @override
  void initState() {
    super.initState();
    _selectedBankId = widget.item.bankId ??
        (widget.banks.isNotEmpty ? widget.banks.first.id : null);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final formattedDate =
        '${_selectedDate.day.toString().padLeft(2, '0')}/'
        '${_selectedDate.month.toString().padLeft(2, '0')}/'
        '${_selectedDate.year}';

    return AlertDialog(
      title: Text(l10n.scheduled_payInstallment(widget.installmentNumber)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.item.name} · ${l10n.scheduled_installmentOf(widget.installmentNumber, widget.progress.totalCount)}',
          ),
          const SizedBox(height: AppSpacing.md),
          MoneyText(
            widget.item.amountCents,
            currency: widget.progress.currency,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(formattedDate),
          ),
          if (widget.banks.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<int>(
              initialValue: widget.banks.any((b) => b.id == _selectedBankId)
                  ? _selectedBankId
                  : widget.banks.first.id,
              decoration: InputDecoration(labelText: l10n.scheduled_bankLabel),
              items: [
                for (final bank in widget.banks)
                  DropdownMenuItem(value: bank.id, child: Text(bank.name)),
              ],
              onChanged: (value) => setState(() => _selectedBankId = value),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(
            context,
          ).pop((date: _selectedDate, bankId: _selectedBankId)),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

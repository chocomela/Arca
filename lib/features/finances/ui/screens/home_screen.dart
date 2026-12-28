import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/widgets/app_card.dart';
import '../../../../core/theme/widgets/money_text.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../state/alerts_controller.dart';
import '../../state/banks_controller.dart';
import '../../state/categories_controller.dart';
import '../../state/charts_controller.dart';
import '../../state/currency_controller.dart';
import '../../state/debts_controller.dart';
import '../../state/products_controller.dart';
import '../../state/purchases_controller.dart';
import '../../state/sales_controller.dart';
import '../../state/scheduled_controller.dart';
import '../../state/savings_controller.dart';
import '../../state/shipments_controller.dart';
import '../../state/transactions_controller.dart';
import '../widgets/add_transaction_sheet.dart';
import '../widgets/alert_banner.dart';
import '../widgets/category_visuals.dart';
import '../widgets/charts/comparison_chip.dart';
import '../widgets/charts/projection_card.dart';
import '../widgets/pending_list_section.dart';
import '../widgets/transaction_tile.dart';
import 'debts_screen.dart';
import 'purchases_screen.dart';
import 'sales_screen.dart';
import 'savings_goals_screen.dart';
import 'scheduled_screen.dart';
import 'shipments_screen.dart';

class HomeScreen extends ConsumerWidget {
  static final DateFormat _monthFormat = DateFormat('MMMM yyyy', 'es_VE');

  final VoidCallback? onViewAllTransactions;
  final VoidCallback? onOpenWarehouse;
  final bool showFab;

  const HomeScreen({
    super.key,
    this.onViewAllTransactions,
    this.onOpenWarehouse,
    this.showFab = true,
  });

  String _safeFileSegment(String value) {
    final cleaned = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'perfil' : cleaned;
  }

  Future<void> _shareSummaryExcel(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      final repo = ref.read(financesRepositoryProvider);
      if (repo == null) {
        throw ProfileException(l10n.commonProfileLockedShare);
      }
      final bytes = await repo.exportToExcelBytes();
      final profile = ref.read(profileControllerProvider).activeProfile;
      final safeName = _safeFileSegment(profile?.name ?? 'perfil');
      final stamp = DateFormat('yyyyMMdd').format(DateTime.now());
      final fileName = 'finanzas_resumen_${safeName}_$stamp.xlsx';
      final xFile = XFile.fromData(
        bytes,
        name: fileName,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      await Share.shareXFiles(
        [xFile],
        subject: l10n.charts_shareSubject,
        text: l10n.charts_shareText(fileName),
      );
    } on ProfileException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.userMessage)));
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.charts_shareError)));
    }
  }

  Future<void> _openSalesScreen(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const SalesScreen()));
    try {
      await Future.wait([
        ref.read(salesControllerProvider.notifier).refresh(),
        ref.read(productsControllerProvider.notifier).refresh(),
      ]);
    } catch (_) {
      // Los controladores pueden haberse desmontado al volver.
    }
  }

  Future<void> _openPurchasesScreen(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const PurchasesScreen()));
    try {
      await Future.wait([
        ref.read(purchasesControllerProvider.notifier).refresh(),
        ref.read(productsControllerProvider.notifier).refresh(),
      ]);
    } catch (_) {
      // Los controladores pueden haberse desmontado al volver.
    }
  }

  Future<void> _openShipmentsScreen(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const ShipmentsScreen()));
    try {
      await ref.read(shipmentsControllerProvider.notifier).refresh();
    } catch (_) {
      // El controlador puede haberse desmontado al volver.
    }
  }

  Future<void> _openSavingsGoalsScreen(
    BuildContext context,
    WidgetRef ref,
  ) async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const SavingsGoalsScreen()));
    try {
      await ref.read(savingsControllerProvider.notifier).refresh();
    } catch (_) {
      // El controlador puede haberse desmontado al volver.
    }
  }

  Future<void> _openDebtsScreen(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const DebtsScreen()));
    try {
      await ref.read(debtsControllerProvider.notifier).refresh();
    } catch (_) {
      // El controlador puede haberse desmontado al volver.
    }
  }

  Future<void> _openInstallmentsScreen(
    BuildContext context,
    WidgetRef ref,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => const ScheduledScreen(initialTabIndex: 2),
      ),
    );
    try {
      await ref.read(scheduledControllerProvider.notifier).refresh();
    } catch (_) {
      // El controlador puede haberse desmontado al volver.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileState = ref.watch(profileControllerProvider);
    final l10n = context.l10n;
    final txState = ref.watch(transactionsControllerProvider);
    final banksState = ref.watch(banksControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final chartsState = ref.watch(chartsControllerProvider);
    final currencyState = ref.watch(currencyControllerProvider);
    final productsState = ref.watch(productsControllerProvider);
    final salesState = ref.watch(salesControllerProvider);
    final purchasesState = ref.watch(purchasesControllerProvider);
    final shipmentsState = ref.watch(shipmentsControllerProvider);
    final savingsState = ref.watch(savingsControllerProvider);
    final debtsState = ref.watch(debtsControllerProvider);
    final scheduledState = ref.watch(scheduledControllerProvider);

    final activeProfile = profileState.activeProfile;
    final isBusiness = activeProfile?.profileType == 'business';
    final summary = txState.homeSummary;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final banksById = {for (final b in banksState.items) b.id: b};

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.navHome),
            if (activeProfile != null)
              Text(
                activeProfile.name,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.home_lockProfile,
            onPressed: () =>
                ref.read(profileControllerProvider.notifier).lock(),
            icon: const Icon(Icons.lock_outline, semanticLabel: ''),
          ),
        ],
      ),
      floatingActionButton: showFab
          ? FloatingActionButton.extended(
              tooltip: l10n.txNewExpense,
              onPressed: () => showAddTransactionSheet(context),
              icon: const Icon(Icons.add, semanticLabel: ''),
              label: Text(l10n.txNewExpense),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            ref.read(transactionsControllerProvider.notifier).refresh(),
            ref.read(scheduledControllerProvider.notifier).refresh(),
            ref.read(banksControllerProvider.notifier).refresh(),
            ref.read(categoriesControllerProvider.notifier).refresh(),
            ref.read(alertsProvider.notifier).refresh(),
            ref.read(chartsControllerProvider.notifier).refresh(),
            ref.read(productsControllerProvider.notifier).refresh(),
            ref.read(salesControllerProvider.notifier).refresh(),
            ref.read(purchasesControllerProvider.notifier).refresh(),
            ref.read(shipmentsControllerProvider.notifier).refresh(),
            ref.read(savingsControllerProvider.notifier).refresh(),
            ref.read(debtsControllerProvider.notifier).refresh(),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            if (txState.errorMessage != null) ...[
              _ErrorBanner(message: txState.errorMessage!),
              const SizedBox(height: 12),
            ],
            if (isBusiness) ...[
              _BusinessSummaryCard(
                salesState: salesState,
                purchasesState: purchasesState,
                shipmentsState: shipmentsState,
                onSalesTap: () => _openSalesScreen(context, ref),
                onPurchasesTap: () => _openPurchasesScreen(context, ref),
                onShipmentsTap: () => _openShipmentsScreen(context, ref),
              ),
              const SizedBox(height: 12),
              _BusinessProductsCard(
                state: productsState,
                onTap: onOpenWarehouse,
              ),
              const SizedBox(height: 12),
            ],
            _RemainingMoneyCard(
              summary: summary,
              loading: txState.loading && summary == null,
              monthLabel: _monthFormat.format(summary?.month ?? DateTime.now()),
              chartComparison:
                  chartsState.loading || chartsState.errorMessage != null
                  ? null
                  : chartsState.monthComparison,
              chartProjection:
                  chartsState.loading || chartsState.errorMessage != null
                  ? null
                  : chartsState.projection,
              currencyState: currencyState,
              onLongPress: () => _shareSummaryExcel(context, ref),
            ),
            const SizedBox(height: 16),
            const AlertBanner(),
            const PendingListSection(),
            if (summary != null && summary.budgetProgress.isNotEmpty) ...[
              const SizedBox(height: 16),
              _BudgetsSection(
                items: summary.budgetProgress,
                categoriesState: categoriesState,
              ),
            ],
            const SizedBox(height: 16),
            _RecentTransactionsSection(
              transactions: summary?.recentTransactions ?? const [],
              banksById: banksById,
              categoriesState: categoriesState,
              onViewAll: onViewAllTransactions,
              onTapTx: (tx) => showTransactionDetailSheet(
                context: context,
                ref: ref,
                transaction: tx,
                bank: tx.bankId != null ? banksById[tx.bankId!] : null,
                categoryLabel: categoriesState.fullName(tx.categoryId),
              ),
              onDeleteTx: (tx) => deleteTransactionsWithUndo(
                context: context,
                ref: ref,
                ids: [tx.id],
              ),
            ),
            const SizedBox(height: 16),
            _SavingsGoalsCard(
              state: savingsState,
              onTap: () => _openSavingsGoalsScreen(context, ref),
            ),
            const SizedBox(height: 16),
            _DebtsCard(
              state: debtsState,
              onTap: () => _openDebtsScreen(context, ref),
            ),
            if (scheduledState.installments.isNotEmpty) ...[
              const SizedBox(height: 16),
              _ActiveInstallmentsCard(
                installments: scheduledState.installments,
                onTap: () => _openInstallmentsScreen(context, ref),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BusinessSummaryCard extends StatelessWidget {
  final SalesState salesState;
  final PurchasesState purchasesState;
  final ShipmentsState shipmentsState;
  final VoidCallback? onSalesTap;
  final VoidCallback? onPurchasesTap;
  final VoidCallback? onShipmentsTap;

  const _BusinessSummaryCard({
    required this.salesState,
    required this.purchasesState,
    required this.shipmentsState,
    this.onSalesTap,
    this.onPurchasesTap,
    this.onShipmentsTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textColor = scheme.onTertiaryContainer;
    final now = DateTime.now();

    final monthSales = salesState.sales
        .where((s) {
          final local = s.date.toLocal();
          return local.year == now.year && local.month == now.month;
        })
        .toList(growable: false);
    final monthSalesTotal = monthSales.fold<int>(
      0,
      (sum, sale) => sum + sale.totalCents,
    );
    final salesCurrency = monthSales.isNotEmpty
        ? monthSales.first.bankCurrency
        : 'USD';
    final salesLabel = l10n.home_monthSales(
      monthSales.length,
      MoneyFormatter.formatCents(monthSalesTotal, currency: salesCurrency),
    );

    final monthPurchases = purchasesState.purchases
        .where((p) {
          final local = p.date.toLocal();
          return local.year == now.year && local.month == now.month;
        })
        .toList(growable: false);
    final monthPurchasesTotal = monthPurchases.fold<int>(
      0,
      (sum, purchase) => sum + purchase.totalCents,
    );
    final purchasesCurrency = monthPurchases.isNotEmpty
        ? monthPurchases.first.bankCurrency
        : 'USD';
    final purchasesLabel = l10n.home_monthPurchases(
      monthPurchases.length,
      MoneyFormatter.formatCents(
        monthPurchasesTotal,
        currency: purchasesCurrency,
      ),
    );
    final pendingShipments = shipmentsState.shipments
        .where((s) => s.isOpen)
        .length;
    final shipmentsLabel = l10n.home_pendingShipments(pendingShipments);

    return Card(
      elevation: 0,
      color: scheme.tertiaryContainer,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.tertiary,
                  foregroundColor: scheme.onTertiary,
                  child: const Icon(Icons.storefront_outlined),
                ),
                const SizedBox(width: 12),
                Text(
                  l10n.home_business,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              button: true,
              label: salesLabel,
              child: InkWell(
                onTap: onSalesTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          salesLabel,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right, color: textColor),
                    ],
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: textColor.withValues(alpha: 0.2)),
            Semantics(
              button: true,
              label: purchasesLabel,
              child: InkWell(
                onTap: onPurchasesTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          purchasesLabel,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right, color: textColor),
                    ],
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: textColor.withValues(alpha: 0.2)),
            Semantics(
              button: true,
              label: shipmentsLabel,
              child: InkWell(
                onTap: onShipmentsTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          shipmentsLabel,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right, color: textColor),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BusinessProductsCard extends StatelessWidget {
  final ProductsState state;
  final VoidCallback? onTap;

  const _BusinessProductsCard({required this.state, this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final activeCount = state.activeProducts.length;
    final lowCount = state.lowStockProducts.length;
    final hasLowStock = lowCount > 0;

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label:
            '${l10n.products_tabProducts}, ${l10n.home_productsActive(activeCount)}, ${l10n.home_lowStock(lowCount)}',
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.secondaryContainer,
                  foregroundColor: scheme.onSecondaryContainer,
                  child: const Icon(Icons.inventory_2_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.products_tabProducts,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.home_productsActive(activeCount),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: hasLowStock
                              ? scheme.error
                              : scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l10n.home_lowStock(lowCount),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: hasLowStock
                                ? scheme.onError
                                : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SavingsGoalsCard extends StatelessWidget {
  final SavingsState state;
  final VoidCallback? onTap;

  const _SavingsGoalsCard({required this.state, this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final activeGoals = state.activeGoals;
    final completedCount = state.completedGoals.length;
    final totalSaved = state.totalSavedCents;
    final totalTarget = state.totalTargetCents;
    final progress = totalTarget <= 0
        ? 0.0
        : (totalSaved / totalTarget).clamp(0.0, 1.0);

    if (activeGoals.isEmpty) {
      return Card(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          label: '${l10n.savings_goalsTitle}, ${l10n.home_savingsEmptyHint}',
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: const Icon(Icons.savings_outlined),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.savings_goalsTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.home_savingsEmptyHint,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final topGoals = activeGoals.take(2).toList(growable: false);
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label:
            '${l10n.savings_goalsTitle}, ${l10n.savings_progressOfTarget(MoneyFormatter.formatCents(totalSaved), MoneyFormatter.formatCents(totalTarget))}',
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                      child: const Icon(Icons.savings_outlined),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.savings_goalsTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.savings_progressOfTarget(
                    MoneyFormatter.formatCents(totalSaved),
                    MoneyFormatter.formatCents(totalTarget),
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: progress, minHeight: 8),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.savings_goalCounts(activeGoals.length, completedCount),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                for (final goal in topGoals)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            goal.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        Text(
                          '${(goal.progress * 100).round()}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: goal.isOverdue
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (activeGoals.length > topGoals.length)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      l10n.home_andMore(activeGoals.length - topGoals.length),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DebtsCard extends StatelessWidget {
  final DebtsState state;
  final VoidCallback? onTap;

  const _DebtsCard({required this.state, this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final activeDebts = state.activeDebts;
    final overdueCount = state.overdueDebts.length;

    if (activeDebts.isEmpty) {
      return Card(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          label: '${l10n.debts_title}, ${l10n.home_debtsHint}',
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.tertiaryContainer,
                    foregroundColor: scheme.onTertiaryContainer,
                    child: const Icon(Icons.handshake_outlined),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.debts_title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.home_debtsHint,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label:
            '${l10n.debts_title}, ${l10n.debts_owedToMe} ${MoneyFormatter.formatCents(state.totalOwedToMeCents)}, ${l10n.debts_iOwe} ${MoneyFormatter.formatCents(state.totalIOweCents)}',
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: scheme.tertiaryContainer,
                      foregroundColor: scheme.onTertiaryContainer,
                      child: const Icon(Icons.handshake_outlined),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.debts_title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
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
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            MoneyFormatter.formatCents(
                              state.totalOwedToMeCents,
                            ),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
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
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            MoneyFormatter.formatCents(state.totalIOweCents),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  overdueCount > 0
                      ? '${l10n.home_activeDebts(activeDebts.length)} · ${l10n.home_overdueDebts(overdueCount)}'
                      : l10n.home_activeDebts(activeDebts.length),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: overdueCount > 0
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RemainingMoneyCard extends StatelessWidget {
  final HomeDashboardSummary? summary;
  final bool loading;
  final String monthLabel;
  final MonthComparisonSummary? chartComparison;
  final MonthProjectionSummary? chartProjection;
  final CurrencyState? currencyState;
  final VoidCallback? onLongPress;

  const _RemainingMoneyCard({
    required this.summary,
    required this.loading,
    required this.monthLabel,
    this.chartComparison,
    this.chartProjection,
    this.currencyState,
    this.onLongPress,
  });

  bool _needsConversion(List<CurrencyBalanceSummary> currencies) {
    final state = currencyState;
    if (state == null || currencies.isEmpty) return false;
    final target = state.preferredCurrency.code;
    return currencies.length > 1 ||
        currencies.any((e) => e.currency.toUpperCase() != target);
  }

  int? _equivalentTotal(List<CurrencyBalanceSummary> currencies) {
    final state = currencyState;
    if (state == null || currencies.isEmpty) return null;
    if (!_needsConversion(currencies)) return null;

    var total = 0;
    for (final entry in currencies) {
      final converted = state.convertToPreferred(
        entry.remainingCents,
        from: entry.currency,
      );
      if (converted == null) return null;
      total += converted;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final currencies = summary?.currencySummaries ?? const [];

    return Semantics(
      button: true,
      label: l10n.home_remainingMoney,
      child: GestureDetector(
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: Card(
          elevation: 0,
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        l10n.home_remainingMoney,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: Text(
                        monthLabel,
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onPrimaryContainer.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (loading)
                  const LinearProgressIndicator()
                else if (currencies.isEmpty)
                  Text(
                    MoneyFormatter.formatCents(0, currency: 'USD'),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else
                  for (var i = 0; i < currencies.length; i++) ...[
                    if (i > 0) const Divider(height: 20),
                    _CurrencySummaryBlock(entry: currencies[i]),
                  ],
                if (!loading && _equivalentTotal(currencies) != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.home_equivalent(
                      MoneyFormatter.formatCents(
                        _equivalentTotal(currencies)!,
                        currency: currencyState!.preferredCurrency.code,
                      ),
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onPrimaryContainer.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ] else if (!loading &&
                    _needsConversion(currencies) &&
                    currencyState != null) ...[
                  // QA-1 B7: sin tasa no se inventa equivalencia; se muestra el
                  // marcador con tooltip y se conserva solo el monto por banco.
                  const SizedBox(height: 8),
                  Tooltip(
                    message: l10n.home_sinTasaTooltip,
                    child: Text(
                      '${l10n.home_equivalent('—')} · ${l10n.home_sinTasa}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onPrimaryContainer.withValues(
                          alpha: 0.85,
                        ),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                if (!loading && hasChartChipOrProjection) ...[
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final chip = showChartComparison
                          ? ComparisonChip(comparison: chartComparison!)
                          : null;
                      final projection = showChartProjection
                          ? ProjectionCard(projection: chartProjection!)
                          : null;
                      if (constraints.maxWidth >= 520) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (chip != null) ...[
                              chip,
                              if (projection != null) const SizedBox(width: 10),
                            ],
                            if (projection != null) Expanded(child: projection),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ?chip,
                          if (chip != null && projection != null)
                            const SizedBox(height: 10),
                          ?projection,
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool get showChartComparison =>
      chartComparison != null &&
      (chartComparison!.currentCents > 0 || chartComparison!.previousCents > 0);

  bool get showChartProjection =>
      chartProjection != null &&
      chartProjection!.daysElapsed > 0 &&
      (chartProjection!.spentSoFarCents > 0 ||
          chartProjection!.projectedCents > 0);

  bool get hasChartChipOrProjection =>
      showChartComparison || showChartProjection;
}

class _CurrencySummaryBlock extends StatelessWidget {
  final CurrencyBalanceSummary entry;

  const _CurrencySummaryBlock({required this.entry});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isNegative = entry.remainingCents < 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                MoneyFormatter.formatCents(
                  entry.remainingCents,
                  currency: entry.currency,
                ),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: isNegative ? scheme.error : scheme.onPrimaryContainer,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                entry.currency,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            _MetricPill(
              label: l10n.home_expectedIncome,
              value: MoneyFormatter.formatCents(
                entry.expectedIncomeCents,
                currency: entry.currency,
              ),
            ),
            _MetricPill(
              label: l10n.home_pendingFixed,
              value: MoneyFormatter.formatCents(
                entry.expectedFixedExpenseCents,
                currency: entry.currency,
              ),
            ),
            _MetricPill(
              label: l10n.home_spent,
              value: MoneyFormatter.formatCents(
                entry.actualExpenseCents,
                currency: entry.currency,
              ),
            ),
            _MetricPill(
              label: l10n.home_inAccounts,
              value: MoneyFormatter.formatCents(
                entry.accountsBalanceCents,
                currency: entry.currency,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;

  const _MetricPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onPrimaryContainer.withValues(alpha: 0.78),
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: scheme.onPrimaryContainer,
          ),
        ),
      ],
    );
  }
}

class _BudgetsSection extends StatelessWidget {
  final List<CategoryBudgetProgress> items;
  final CategoriesState categoriesState;

  const _BudgetsSection({required this.items, required this.categoriesState});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.home_categoryBudgets, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          elevation: 0,
          color: scheme.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _BudgetProgressRow(
                    item: items[i],
                    label: categoriesState.fullName(items[i].category.id),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BudgetProgressRow extends StatelessWidget {
  final CategoryBudgetProgress item;
  final String label;

  const _BudgetProgressRow({required this.item, required this.label});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pct = (item.rawProgress * 100).round();
    final barColor = item.isOverBudget
        ? scheme.error
        : (item.rawProgress >= 0.8 ? scheme.tertiary : scheme.primary);
    final icon = CategoryVisuals.iconFor(
      item.category.iconName,
      direction: item.category.direction,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: barColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              l10n.home_budgetItem(
                MoneyFormatter.formatCents(
                  item.spentCents,
                  currency: item.currency,
                ),
                MoneyFormatter.formatCents(
                  item.budgetCents,
                  currency: item.currency,
                ),
                pct,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: item.isOverBudget
                    ? scheme.error
                    : scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: item.clampedProgress,
            minHeight: 8,
            color: barColor,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

class _RecentTransactionsSection extends StatelessWidget {
  final List<FinanceTransaction> transactions;
  final Map<int, BankAccount> banksById;
  final CategoriesState categoriesState;
  final VoidCallback? onViewAll;
  final ValueChanged<FinanceTransaction> onTapTx;
  final ValueChanged<FinanceTransaction> onDeleteTx;

  const _RecentTransactionsSection({
    required this.transactions,
    required this.banksById,
    required this.categoriesState,
    required this.onTapTx,
    required this.onDeleteTx,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.home_latestTransactions,
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (onViewAll != null)
              Flexible(
                child: TextButton(
                  onPressed: onViewAll,
                  child: Text(
                    l10n.home_viewAll,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (transactions.isEmpty)
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(l10n.home_noTransactionsTitle),
              subtitle: Text(l10n.home_noTransactionsSubtitle),
            ),
          )
        else
          for (final tx in transactions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Dismissible(
                key: ValueKey('home_recent_${tx.id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.delete_outline,
                    color: scheme.onErrorContainer,
                  ),
                ),
                onDismissed: (_) => onDeleteTx(tx),
                child: TransactionTile(
                  transaction: tx,
                  bank: tx.bankId != null ? banksById[tx.bankId!] : null,
                  category: categoriesState.byId(tx.categoryId),
                  categoriesState: categoriesState,
                  onTap: () => onTapTx(tx),
                ),
              ),
            ),
      ],
    );
  }
}

class _ActiveInstallmentsCard extends StatelessWidget {
  final List<InstallmentProgressView> installments;
  final VoidCallback? onTap;

  const _ActiveInstallmentsCard({
    required this.installments,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final totalPaid = installments.fold<int>(0, (sum, i) => sum + i.paidCount);
    final totalCount = installments.fold<int>(0, (sum, i) => sum + i.totalCount);
    final totalRemaining = installments.fold<int>(
      0,
      (sum, i) => sum + i.remainingCents,
    );
    final progress = totalCount <= 0
        ? 0.0
        : (totalPaid / totalCount).clamp(0.0, 1.0);
    final primaryCurrency = installments.first.currency;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: scheme.secondaryContainer,
                foregroundColor: scheme.onSecondaryContainer,
                child: const Icon(Icons.credit_card_outlined),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  l10n.scheduled_activeInstallments,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          MoneyText(
            totalRemaining,
            currency: primaryCurrency,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: LinearProgressIndicator(value: progress, minHeight: 8),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.scheduled_installmentDetail(
              totalPaid,
              totalCount,
              MoneyFormatter.formatCents(
                installments.first.amountCents,
                currency: primaryCurrency,
              ),
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
    );
  }
}

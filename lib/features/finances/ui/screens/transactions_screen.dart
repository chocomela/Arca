import 'dart:async';

import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/banks_controller.dart';
import '../../state/categories_controller.dart';
import '../../state/transactions_controller.dart';
import '../widgets/add_transaction_sheet.dart';
import '../widgets/transaction_tile.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  static final DateFormat _shortDate = DateFormat('dd/MM/yy', 'es_VE');

  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  Timer? _searchDebounce;

  bool _selectionMode = false;
  final Set<int> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(transactionsControllerProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      ref.read(transactionsControllerProvider.notifier).setSearchQuery(value);
    });
  }

  void _enterSelectionWith(int id) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(id);
    });
  }

  void _toggleSelected(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) {
          _selectionMode = false;
        }
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _bulkDelete() async {
    if (_selectedIds.isEmpty) return;
    final ids = _selectedIds.toList();
    _exitSelectionMode();
    await deleteTransactionsWithUndo(context: context, ref: ref, ids: ids);
  }

  Future<void> _duplicateTx(FinanceTransaction tx) async {
    try {
      await ref
          .read(transactionsControllerProvider.notifier)
          .duplicateTransaction(tx.id);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.txDuplicated)));
    } on ProfileException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.userMessage)));
    }
  }

  Future<void> _showLongPressMenu(FinanceTransaction tx) async {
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
                leading: const Icon(Icons.copy_outlined),
                title: Text(sheetCtx.l10n.txDuplicate),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _duplicateTx(tx);
                },
              ),
              ListTile(
                leading: const Icon(Icons.checklist_outlined),
                title: Text(sheetCtx.l10n.txSelectMultiple),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _enterSelectionWith(tx.id);
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline, color: scheme.error),
                title: Text(
                  sheetCtx.l10n.commonDelete,
                  style: TextStyle(color: scheme.error),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  deleteTransactionsWithUndo(
                    context: context,
                    ref: ref,
                    ids: [tx.id],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickTypeFilter(TransactionFilters current) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        final ctrl = ref.read(transactionsControllerProvider.notifier);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  sheetCtx.l10n.txFilterByType,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.all_inclusive),
                title: Text(sheetCtx.l10n.txFilterAll),
                selected:
                    current.direction == null && current.isAntExpense == null,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  ctrl.applyFilters(
                    current.copyWith(
                      clearDirection: true,
                      clearIsAntExpense: true,
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.arrow_upward_rounded),
                title: Text(sheetCtx.l10n.txFilterExpensesOnly),
                selected:
                    current.direction == 'expense' &&
                    current.isAntExpense == null,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  ctrl.applyFilters(
                    current.copyWith(
                      direction: 'expense',
                      clearIsAntExpense: true,
                      clearCategoryId: true,
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.arrow_downward_rounded),
                title: Text(sheetCtx.l10n.txFilterIncomeOnly),
                selected: current.direction == 'income',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  ctrl.applyFilters(
                    current.copyWith(
                      direction: 'income',
                      clearIsAntExpense: true,
                      clearCategoryId: true,
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.coffee_outlined),
                title: Text(sheetCtx.l10n.txFilterAntExpensesOnly),
                selected: current.isAntExpense == true,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  ctrl.applyFilters(
                    current.copyWith(direction: 'expense', isAntExpense: true),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickBankFilter(
    TransactionFilters current,
    List<BankAccount> banks,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        final ctrl = ref.read(transactionsControllerProvider.notifier);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(
                  sheetCtx.l10n.txFilterByAccount,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined),
                title: Text(sheetCtx.l10n.txFilterAllAccounts),
                selected: current.bankId == null,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  ctrl.applyFilters(current.copyWith(clearBankId: true));
                },
              ),
              for (final bank in banks)
                ListTile(
                  leading: const Icon(Icons.account_balance_outlined),
                  title: Text(bank.displayLabel),
                  selected: current.bankId == bank.id,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    ctrl.applyFilters(current.copyWith(bankId: bank.id));
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickCategoryFilter(
    TransactionFilters current,
    CategoriesState catState,
  ) async {
    final treeItems = _buildFlatCategoryTree(
      catState,
      direction: current.direction,
    );

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        final ctrl = ref.read(transactionsControllerProvider.notifier);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(
                  sheetCtx.l10n.txFilterByCategory,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.category_outlined),
                title: Text(sheetCtx.l10n.txFilterAllCategories),
                selected: current.categoryId == null,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  ctrl.applyFilters(current.copyWith(clearCategoryId: true));
                },
              ),
              for (final entry in treeItems)
                ListTile(
                  contentPadding: EdgeInsets.only(
                    left: 16.0 + entry.depth * 22.0,
                    right: 16,
                  ),
                  leading: Icon(
                    entry.depth > 0
                        ? Icons.subdirectory_arrow_right
                        : Icons.label_outline,
                  ),
                  title: Text(entry.category.name),
                  subtitle: entry.depth == 0 && current.direction == null
                      ? Text(
                          entry.category.isIncome
                              ? sheetCtx.l10n.txIncome
                              : sheetCtx.l10n.txExpense,
                        )
                      : null,
                  selected: current.categoryId == entry.category.id,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    ctrl.applyFilters(
                      current.copyWith(categoryId: entry.category.id),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickDateRangeFilter(TransactionFilters current) async {
    final ctrl = ref.read(transactionsControllerProvider.notifier);
    final now = DateTime.now();

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  sheetCtx.l10n.txFilterByDate,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.all_inclusive),
                title: Text(sheetCtx.l10n.txAnyDate),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  ctrl.applyFilters(
                    current.copyWith(clearFromDate: true, clearToDate: true),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.calendar_view_month),
                title: Text(sheetCtx.l10n.txThisMonth),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  final from = DateTime(now.year, now.month, 1);
                  final to = DateTime(now.year, now.month + 1, 0);
                  ctrl.applyFilters(
                    current.copyWith(fromDate: from, toDate: to),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.today_outlined),
                title: Text(sheetCtx.l10n.txLast7Days),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  final today = DateTime(now.year, now.month, now.day);
                  final from = today.subtract(const Duration(days: 6));
                  ctrl.applyFilters(
                    current.copyWith(fromDate: from, toDate: today),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.date_range_outlined),
                title: Text(sheetCtx.l10n.txCustomRange),
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  final picked = await showDateRangePicker(
                    context: context,
                    locale: const Locale('es', 'VE'),
                    firstDate: DateTime(2000),
                    lastDate: DateTime(now.year + 5, 12, 31),
                    initialDateRange:
                        (current.fromDate != null && current.toDate != null)
                        ? DateTimeRange(
                            start: current.fromDate!,
                            end: current.toDate!,
                          )
                        : null,
                  );
                  if (picked != null && mounted) {
                    ctrl.applyFilters(
                      current.copyWith(
                        fromDate: picked.start,
                        toDate: picked.end,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  List<_CategoryTreeNode> _buildFlatCategoryTree(
    CategoriesState catState, {
    String? direction,
  }) {
    final source = direction == null
        ? catState.items
        : catState.byDirection(direction);
    final byParent = <int?, List<FinanceCategory>>{};
    for (final cat in source) {
      byParent.putIfAbsent(cat.parentId, () => []).add(cat);
    }
    final result = <_CategoryTreeNode>[];
    void visit(int? parentId, int depth) {
      final list = byParent[parentId];
      if (list == null) return;
      for (final cat in list) {
        result.add(_CategoryTreeNode(category: cat, depth: depth));
        visit(cat.id, depth + 1);
      }
    }

    visit(null, 0);
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final txState = ref.watch(transactionsControllerProvider);
    final banksState = ref.watch(banksControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);

    final banksById = {for (final b in banksState.items) b.id: b};
    final filters = txState.filters;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final l10n = context.l10n;
    final typeLabel = filters.isAntExpense == true
        ? l10n.txAntPlural
        : (filters.direction == 'income'
              ? l10n.txIncomePlural
              : (filters.direction == 'expense'
                    ? l10n.txExpensesPlural
                    : l10n.txType));
    final bankLabel = filters.bankId != null
        ? (banksById[filters.bankId!]?.name ?? l10n.txAccount)
        : l10n.txAccount;
    final categoryLabel = filters.categoryId != null
        ? categoriesState.fullName(filters.categoryId)
        : l10n.txCategory;
    final dateLabel = (filters.fromDate != null && filters.toDate != null)
        ? '${_shortDate.format(filters.fromDate!)} - ${_shortDate.format(filters.toDate!)}'
        : l10n.commonDate;

    return Scaffold(
      appBar: _selectionMode
          ? AppBar(
              backgroundColor: scheme.secondaryContainer,
              foregroundColor: scheme.onSecondaryContainer,
              leading: IconButton(
                tooltip: l10n.txCancelSelection,
                onPressed: _exitSelectionMode,
                icon: const Icon(Icons.close, semanticLabel: ''),
              ),
              title: Text(l10n.txSelectedCount(_selectedIds.length)),
              actions: [
                IconButton(
                  tooltip: l10n.txSelectAll,
                  onPressed: () {
                    setState(() {
                      if (_selectedIds.length == txState.items.length) {
                        _selectedIds.clear();
                      } else {
                        _selectedIds
                          ..clear()
                          ..addAll(txState.items.map((e) => e.id));
                      }
                    });
                  },
                  icon: const Icon(Icons.select_all, semanticLabel: ''),
                ),
                IconButton(
                  tooltip: l10n.txDeleteSelected,
                  onPressed: _selectedIds.isEmpty ? null : _bulkDelete,
                  icon: const Icon(Icons.delete_outline, semanticLabel: ''),
                ),
              ],
            )
          : AppBar(
              title: Text(l10n.txTitle),
              actions: [
                IconButton(
                  tooltip: l10n.txMultipleSelection,
                  onPressed: txState.items.isEmpty
                      ? null
                      : () => setState(() => _selectionMode = true),
                  icon: const Icon(Icons.checklist_outlined, semanticLabel: ''),
                ),
                IconButton(
                  tooltip: l10n.txNewTransaction,
                  onPressed: () => showAddTransactionSheet(context),
                  icon: const Icon(Icons.add, semanticLabel: ''),
                ),
              ],
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SearchBar(
              controller: _searchCtrl,
              hintText: l10n.txSearchHint,
              leading: const Icon(Icons.search),
              elevation: const WidgetStatePropertyAll(0),
              backgroundColor: WidgetStatePropertyAll(
                scheme.surfaceContainerHigh,
              ),
              trailing: [
                if (_searchCtrl.text.isNotEmpty)
                  IconButton(
                    tooltip: l10n.commonClearSearch,
                    onPressed: () {
                      _searchCtrl.clear();
                      _searchDebounce?.cancel();
                      ref
                          .read(transactionsControllerProvider.notifier)
                          .setSearchQuery('');
                      setState(() {});
                    },
                    icon: const Icon(Icons.close, semanticLabel: ''),
                  ),
              ],
              onChanged: _onSearchChanged,
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                FilterChip(
                  label: Text(typeLabel),
                  selected:
                      filters.direction != null || filters.isAntExpense != null,
                  onSelected: (_) => _pickTypeFilter(filters),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(bankLabel),
                  selected: filters.bankId != null,
                  onSelected: (_) => _pickBankFilter(filters, banksState.items),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(categoryLabel),
                  selected: filters.categoryId != null,
                  onSelected: (_) =>
                      _pickCategoryFilter(filters, categoriesState),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(dateLabel),
                  selected: filters.fromDate != null || filters.toDate != null,
                  onSelected: (_) => _pickDateRangeFilter(filters),
                ),
                if (filters.hasActiveFilters) ...[
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.filter_alt_off_outlined, size: 18),
                    label: Text(l10n.txClearFilters),
                    onPressed: () {
                      _searchCtrl.clear();
                      _searchDebounce?.cancel();
                      ref
                          .read(transactionsControllerProvider.notifier)
                          .clearFilters();
                      setState(() {});
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () =>
                  ref.read(transactionsControllerProvider.notifier).refresh(),
              child: txState.loading && txState.items.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : txState.items.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(32),
                      children: [
                        const SizedBox(height: 48),
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 52,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          filters.hasActiveFilters
                              ? l10n.txEmptyFiltered
                              : l10n.txEmpty,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          filters.hasActiveFilters
                              ? l10n.txEmptyFilteredHint
                              : l10n.txEmptyHint,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      controller: _scrollCtrl,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      itemCount:
                          txState.items.length + (txState.hasMore ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        if (index >= txState.items.length) {
                          if (txState.loadingMore) {
                            return const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          return TextButton(
                            onPressed: () => ref
                                .read(transactionsControllerProvider.notifier)
                                .loadMore(),
                            child: Text(l10n.txLoadMore),
                          );
                        }

                        final tx = txState.items[index];
                        final selected = _selectedIds.contains(tx.id);

                        return TransactionTile(
                          transaction: tx,
                          bank: tx.bankId != null
                              ? banksById[tx.bankId!]
                              : null,
                          category: categoriesState.byId(tx.categoryId),
                          categoriesState: categoriesState,
                          selectionMode: _selectionMode,
                          selected: selected,
                          onTap: _selectionMode
                              ? () => _toggleSelected(tx.id)
                              : () => showTransactionDetailSheet(
                                  context: context,
                                  ref: ref,
                                  transaction: tx,
                                  bank: tx.bankId != null
                                      ? banksById[tx.bankId!]
                                      : null,
                                  categoryLabel: categoriesState.fullName(
                                    tx.categoryId,
                                  ),
                                ),
                          onLongPress: _selectionMode
                              ? () => _toggleSelected(tx.id)
                              : () => _showLongPressMenu(tx),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryTreeNode {
  final FinanceCategory category;
  final int depth;

  const _CategoryTreeNode({required this.category, required this.depth});
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../../l10n/l10n.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/purchases_controller.dart';
import 'purchase_detail_screen.dart';
import 'purchase_form_screen.dart';

enum _PurchasesStatusFilter { all, unpaid, paid }

class PurchasesScreen extends ConsumerStatefulWidget {
  const PurchasesScreen({super.key});

  @override
  ConsumerState<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends ConsumerState<PurchasesScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM', 'es_VE');

  _PurchasesStatusFilter _status = _PurchasesStatusFilter.all;
  DateTime? _fromDate;
  DateTime? _toDate;
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(purchasesControllerProvider.notifier).loadAll();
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
      ref.read(purchasesControllerProvider.notifier).loadMore();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _selectStatus(_PurchasesStatusFilter status) async {
    setState(() => _status = status);
    final ctrl = ref.read(purchasesControllerProvider.notifier);
    await ctrl.setFilters(onlyUnpaid: status == _PurchasesStatusFilter.unpaid);
  }

  Future<void> _pickFromDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _fromDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final date = DateTime(picked.year, picked.month, picked.day);
    setState(() => _fromDate = date);
    await ref.read(purchasesControllerProvider.notifier).setFilters(from: date);
  }

  Future<void> _pickToDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _toDate ?? _fromDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final date = DateTime(picked.year, picked.month, picked.day);
    setState(() => _toDate = date);
    await ref
        .read(purchasesControllerProvider.notifier)
        .setFilters(to: date.add(const Duration(days: 1)));
  }

  Future<void> _clearDates() async {
    setState(() {
      _fromDate = null;
      _toDate = null;
    });
    await ref
        .read(purchasesControllerProvider.notifier)
        .setFilters(clearFrom: true, clearTo: true);
  }

  Future<void> _openForm() async {
    await Navigator.of(
      context,
    ).push<int>(MaterialPageRoute(builder: (_) => const PurchaseFormScreen()));
    if (!mounted) return;
    await ref.read(purchasesControllerProvider.notifier).refresh();
  }

  Future<void> _openDetail(PurchaseView purchase) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PurchaseDetailScreen(purchaseId: purchase.id),
      ),
    );
    if (!mounted) return;
    await ref.read(purchasesControllerProvider.notifier).refresh();
  }

  Future<void> _confirmDelete(PurchaseView purchase) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.purchases_deleteTitle),
        content: Text(l10n.purchases_deleteMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.purchases_deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(purchasesControllerProvider.notifier)
          .deletePurchase(purchase.id);
      if (!mounted) return;
      _showSnack(l10n.purchases_deleted);
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    }
  }

  Future<void> _showActions(PurchaseView purchase) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                purchase.supplierName ?? l10n.purchases_noSupplier,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '-${MoneyFormatter.formatCents(purchase.totalCents, currency: purchase.bankCurrency)}',
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(l10n.purchases_viewDetail),
              onTap: () => Navigator.of(ctx).pop('detail'),
            ),
            ListTile(
              leading: Icon(
                purchase.isPaid
                    ? Icons.schedule_outlined
                    : Icons.check_circle_outline,
              ),
              title: Text(
                purchase.isPaid
                    ? l10n.purchases_markUnpaid
                    : l10n.purchases_markPaid,
              ),
              onTap: () => Navigator.of(ctx).pop('toggle_paid'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                l10n.purchases_deleteAction,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    final ctrl = ref.read(purchasesControllerProvider.notifier);
    if (action == 'detail') {
      await _openDetail(purchase);
      return;
    }
    if (action == 'toggle_paid') {
      try {
        if (purchase.isPaid) {
          await ctrl.markUnpaid(purchase.id);
          if (!mounted) return;
          _showSnack(l10n.purchases_markedUnpaid);
        } else {
          await ctrl.markPaid(purchase.id);
          if (!mounted) return;
          _showSnack(l10n.purchases_markedPaid);
        }
      } on ProfileException catch (e) {
        if (!mounted) return;
        _showSnack(e.userMessage);
      }
      return;
    }
    if (action == 'delete') {
      await _confirmDelete(purchase);
    }
  }

  String _dateLabel(DateTime date) {
    final local = date.toLocal();
    return _dateFormat.format(local).replaceAll('.', '');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(purchasesControllerProvider);
    final hasDates = _fromDate != null || _toDate != null;

    final visible = state.purchases
        .where((purchase) {
          switch (_status) {
            case _PurchasesStatusFilter.all:
              return true;
            case _PurchasesStatusFilter.unpaid:
              return !purchase.isPaid;
            case _PurchasesStatusFilter.paid:
              return purchase.isPaid;
          }
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.purchases_title)),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: l10n.purchases_new,
        onPressed: _openForm,
        icon: const Icon(Icons.add, semanticLabel: ''),
        label: Text(l10n.purchases_new),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(purchasesControllerProvider.notifier).refresh();
        },
        child: Builder(
          builder: (context) {
            final children = <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(l10n.purchases_filterAll),
                    selected: _status == _PurchasesStatusFilter.all,
                    onSelected: (_) =>
                        _selectStatus(_PurchasesStatusFilter.all),
                  ),
                  ChoiceChip(
                    label: Text(l10n.purchases_filterUnpaid),
                    selected: _status == _PurchasesStatusFilter.unpaid,
                    onSelected: (_) =>
                        _selectStatus(_PurchasesStatusFilter.unpaid),
                  ),
                  ChoiceChip(
                    label: Text(l10n.purchases_filterPaid),
                    selected: _status == _PurchasesStatusFilter.paid,
                    onSelected: (_) =>
                        _selectStatus(_PurchasesStatusFilter.paid),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickFromDate,
                      icon: const Icon(
                        Icons.date_range,
                        size: 18,
                        semanticLabel: '',
                      ),
                      label: Text(
                        _fromDate == null
                            ? l10n.purchases_from
                            : l10n.purchases_fromWithDate(
                                _formatShortDate(_fromDate!),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickToDate,
                      icon: const Icon(
                        Icons.date_range,
                        size: 18,
                        semanticLabel: '',
                      ),
                      label: Text(
                        _toDate == null
                            ? l10n.purchases_to
                            : l10n.purchases_toWithDate(
                                _formatShortDate(_toDate!),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              if (hasDates)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _clearDates,
                    icon: const Icon(
                      Icons.filter_alt_off_outlined,
                      size: 18,
                      semanticLabel: '',
                    ),
                    label: Text(l10n.purchases_clearDates),
                  ),
                ),
              if (state.error != null) ...[
                const SizedBox(height: 8),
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
              ],
              const SizedBox(height: 8),
              if (state.loading && state.purchases.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (visible.isEmpty)
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.shopping_cart_outlined),
                    title: Text(
                      state.purchases.isEmpty
                          ? l10n.purchases_emptyTitle
                          : l10n.purchases_emptyFilteredTitle,
                    ),
                    subtitle: Text(
                      state.purchases.isEmpty
                          ? l10n.purchases_emptySubtitle
                          : l10n.purchases_emptyFilteredSubtitle,
                    ),
                  ),
                )
              else
                for (final purchase in visible)
                  _PurchaseTile(
                    key: ValueKey('purchase_${purchase.id}'),
                    purchase: purchase,
                    dateLabel: _dateLabel(purchase.date),
                    onTap: () => _openDetail(purchase),
                    onLongPress: () => _showActions(purchase),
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

  static String _formatShortDate(DateTime date) {
    final local = date.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    return '$dd/$mm/${local.year}';
  }
}

class _PurchaseTile extends StatelessWidget {
  final PurchaseView purchase;
  final String dateLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _PurchaseTile({
    super.key,
    required this.purchase,
    required this.dateLabel,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        onLongPress: onLongPress,
        leading: CircleAvatar(
          backgroundColor: purchase.isPaid
              ? scheme.secondaryContainer
              : scheme.tertiaryContainer,
          foregroundColor: purchase.isPaid
              ? scheme.onSecondaryContainer
              : scheme.onTertiaryContainer,
          child: const Icon(Icons.shopping_cart_outlined),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                purchase.supplierName ?? l10n.purchases_noSupplier,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!purchase.isPaid)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.error,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  l10n.purchases_statusPending,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onError,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          '$dateLabel · ${purchase.itemsLabel}',
          style: theme.textTheme.bodySmall,
        ),
        trailing: Text(
          '-${MoneyFormatter.formatCents(purchase.totalCents, currency: purchase.bankCurrency)}',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: scheme.error,
          ),
        ),
      ),
    );
  }
}

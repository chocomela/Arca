import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:arca/l10n/l10n.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/sales_controller.dart';
import 'sale_detail_screen.dart';
import 'sale_form_screen.dart';

enum _SalesStatusFilter { all, unpaid, paid }

class SalesScreen extends ConsumerStatefulWidget {
  const SalesScreen({super.key});

  @override
  ConsumerState<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends ConsumerState<SalesScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM', 'es_VE');

  _SalesStatusFilter _status = _SalesStatusFilter.all;
  DateTime? _fromDate;
  DateTime? _toDate;
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(salesControllerProvider.notifier).loadAll();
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
      ref.read(salesControllerProvider.notifier).loadMore();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _selectStatus(_SalesStatusFilter status) async {
    setState(() => _status = status);
    final ctrl = ref.read(salesControllerProvider.notifier);
    await ctrl.setFilters(onlyUnpaid: status == _SalesStatusFilter.unpaid);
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
    await ref.read(salesControllerProvider.notifier).setFilters(from: date);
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
        .read(salesControllerProvider.notifier)
        .setFilters(to: date.add(const Duration(days: 1)));
  }

  Future<void> _clearDates() async {
    setState(() {
      _fromDate = null;
      _toDate = null;
    });
    await ref
        .read(salesControllerProvider.notifier)
        .setFilters(clearFrom: true, clearTo: true);
  }

  Future<void> _openForm() async {
    await Navigator.of(context)
        .push<int>(MaterialPageRoute(builder: (_) => const SaleFormScreen()));
    if (!mounted) return;
    await ref.read(salesControllerProvider.notifier).refresh();
  }

  Future<void> _openDetail(SaleView sale) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SaleDetailScreen(saleId: sale.id)),
    );
    if (!mounted) return;
    await ref.read(salesControllerProvider.notifier).refresh();
  }

  Future<void> _confirmDelete(SaleView sale) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.sales_deleteSale),
        content: Text(l10n.sales_deleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.sales_deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(salesControllerProvider.notifier).deleteSale(sale.id);
      if (!mounted) return;
      _showSnack(l10n.sales_deleted);
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    }
  }

  Future<void> _showActions(SaleView sale) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                sale.customerName ?? l10n.sales_noCustomer,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                MoneyFormatter.formatCents(
                  sale.totalCents,
                  currency: sale.bankCurrency,
                ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(l10n.sales_viewDetail),
              onTap: () => Navigator.of(ctx).pop('detail'),
            ),
            ListTile(
              leading: Icon(
                sale.isPaid
                    ? Icons.schedule_outlined
                    : Icons.check_circle_outline,
              ),
              title: Text(
                sale.isPaid ? l10n.sales_markUnpaid : l10n.sales_markPaid,
              ),
              onTap: () => Navigator.of(ctx).pop('toggle_paid'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                l10n.sales_deleteAction,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    final ctrl = ref.read(salesControllerProvider.notifier);
    if (action == 'detail') {
      await _openDetail(sale);
      return;
    }
    if (action == 'toggle_paid') {
      try {
        if (sale.isPaid) {
          await ctrl.markUnpaid(sale.id);
          if (!mounted) return;
          _showSnack(l10n.sales_markedUnpaid);
        } else {
          await ctrl.markPaid(sale.id);
          if (!mounted) return;
          _showSnack(l10n.sales_markedPaid);
        }
      } on ProfileException catch (e) {
        if (!mounted) return;
        _showSnack(e.userMessage);
      }
      return;
    }
    if (action == 'delete') {
      await _confirmDelete(sale);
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
    final state = ref.watch(salesControllerProvider);
    final hasDates = _fromDate != null || _toDate != null;

    final visible = state.sales
        .where((sale) {
          switch (_status) {
            case _SalesStatusFilter.all:
              return true;
            case _SalesStatusFilter.unpaid:
              return !sale.isPaid;
            case _SalesStatusFilter.paid:
              return sale.isPaid;
          }
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.sales_title)),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: l10n.sales_newSale,
        onPressed: _openForm,
        icon: const Icon(Icons.add, semanticLabel: ''),
        label: Text(l10n.sales_newSale),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(salesControllerProvider.notifier).refresh();
        },
        child: Builder(
          builder: (context) {
            final children = <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(l10n.sales_filterAll),
                    selected: _status == _SalesStatusFilter.all,
                    onSelected: (_) => _selectStatus(_SalesStatusFilter.all),
                  ),
                  ChoiceChip(
                    label: Text(l10n.sales_filterUnpaid),
                    selected: _status == _SalesStatusFilter.unpaid,
                    onSelected: (_) => _selectStatus(_SalesStatusFilter.unpaid),
                  ),
                  ChoiceChip(
                    label: Text(l10n.sales_filterPaid),
                    selected: _status == _SalesStatusFilter.paid,
                    onSelected: (_) => _selectStatus(_SalesStatusFilter.paid),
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
                            ? l10n.sales_from
                            : l10n.sales_fromDate(_formatShortDate(_fromDate!)),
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
                            ? l10n.sales_to
                            : l10n.sales_toDate(_formatShortDate(_toDate!)),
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
                    label: Text(l10n.sales_clearDates),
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
              if (state.loading && state.sales.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (visible.isEmpty)
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.point_of_sale_outlined),
                    title: Text(
                      state.sales.isEmpty
                          ? l10n.sales_emptyTitle
                          : l10n.sales_emptyFilterTitle,
                    ),
                    subtitle: Text(
                      state.sales.isEmpty
                          ? l10n.sales_emptySubtitle
                          : l10n.sales_emptyFilterSubtitle,
                    ),
                  ),
                )
              else
                for (final sale in visible)
                  _SaleTile(
                    key: ValueKey('sale_${sale.id}'),
                    sale: sale,
                    dateLabel: _dateLabel(sale.date),
                    onTap: () => _openDetail(sale),
                    onLongPress: () => _showActions(sale),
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

class _SaleTile extends StatelessWidget {
  final SaleView sale;
  final String dateLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _SaleTile({
    super.key,
    required this.sale,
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
          backgroundColor: sale.isPaid
              ? scheme.primaryContainer
              : scheme.tertiaryContainer,
          foregroundColor: sale.isPaid
              ? scheme.onPrimaryContainer
              : scheme.onTertiaryContainer,
          child: const Icon(Icons.receipt_long_outlined),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                sale.customerName ?? l10n.sales_noCustomer,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!sale.isPaid)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.error,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  l10n.sales_statusPending,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onError,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          '$dateLabel · ${sale.itemsLabel}',
          style: theme.textTheme.bodySmall,
        ),
        trailing: Text(
          MoneyFormatter.formatCents(
            sale.totalCents,
            currency: sale.bankCurrency,
          ),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

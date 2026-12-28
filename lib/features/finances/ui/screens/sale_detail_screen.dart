import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../state/sales_controller.dart';
import '../widgets/shipment_status_ui.dart';
import 'shipment_detail_screen.dart';
import 'shipment_form_screen.dart';

class SaleDetailScreen extends ConsumerStatefulWidget {
  final int saleId;

  const SaleDetailScreen({super.key, required this.saleId});

  @override
  ConsumerState<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends ConsumerState<SaleDetailScreen> {
  SaleView? _sale;
  List<ShipmentView> _shipments = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final l10n = context.l10n;
    final repo = ref.read(financesRepositoryProvider);
    if (repo == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = l10n.saleDetail_locked;
      });
      return;
    }
    try {
      final sale = await repo.getSale(widget.saleId);
      final shipments = sale == null
          ? const <ShipmentView>[]
          : await repo.shipmentsBySale(widget.saleId);
      if (!mounted) return;
      setState(() {
        _sale = sale;
        _shipments = shipments;
        _loading = false;
        _error = sale == null ? l10n.saleDetail_notFound : null;
      });
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.userMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = l10n.saleDetail_loadError;
      });
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _togglePaid(SaleView sale) async {
    if (_busy) return;
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      final ctrl = ref.read(salesControllerProvider.notifier);
      if (sale.isPaid) {
        await ctrl.markUnpaid(sale.id);
        if (!mounted) return;
        _showSnack(l10n.sales_markedUnpaid);
      } else {
        await ctrl.markPaid(sale.id);
        if (!mounted) return;
        _showSnack('Marcada como pagada (solo informativo)');
      }
      await _load();
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteSale(SaleView sale) async {
    if (_busy) return;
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
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref.read(salesControllerProvider.notifier).deleteSale(sale.id);
      if (!mounted) return;
      navigator.pop(true);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.sales_deleted)));
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showSnack(e.userMessage);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showSnack(l10n.saleDetail_deleteError);
    }
  }

  Future<void> _createShipmentForSale() async {
    await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => ShipmentFormScreen(initialSaleId: widget.saleId),
      ),
    );
    if (!mounted) return;
    await _load();
  }

  Future<void> _openShipment(ShipmentView shipment) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ShipmentDetailScreen(shipmentId: shipment.id),
      ),
    );
    if (!mounted) return;
    await _load();
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    return '$dd/$mm/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sale = _sale;
    final isBusiness = ref.watch(
      profileControllerProvider.select(
        (s) => s.activeProfile?.profileType == 'business',
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.saleDetail_title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : sale == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error ?? l10n.saleDetail_notFound),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                sale.customerName ?? l10n.sales_noCustomer,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: sale.isPaid
                                    ? scheme.primaryContainer
                                    : scheme.error,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                sale.isPaid
                                    ? l10n.sales_statusPaid
                                    : l10n.sales_statusPending,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: sale.isPaid
                                      ? scheme.onPrimaryContainer
                                      : scheme.onError,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(
                          label: l10n.commonDate,
                          value: _formatDate(sale.date),
                        ),
                        _InfoRow(
                          label: l10n.saleDetail_bank,
                          value: sale.bankName,
                        ),
                        if (sale.isPaid && sale.paidDate != null)
                          _InfoRow(
                            label: l10n.sales_paymentDate,
                            value: _formatDate(sale.paidDate!),
                          ),
                        if (!sale.isPaid) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: scheme.onSecondaryContainer,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Pendiente de cobro (informativo). El ingreso ya está registrado.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _togglePaid(sale),
                          icon: Icon(
                            sale.isPaid
                                ? Icons.schedule_outlined
                                : Icons.check_circle_outline,
                          ),
                          label: Text(
                            sale.isPaid
                                ? l10n.sales_markUnpaid
                                : l10n.sales_markPaid,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(l10n.sales_products, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Column(
                    children: [
                      for (var i = 0; i < sale.lines.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      sale.lines[i].productName,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${sale.lines[i].quantity} × '
                                      '${MoneyFormatter.formatCents(sale.lines[i].unitPriceCents, currency: sale.bankCurrency)}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                MoneyFormatter.formatCents(
                                  sale.lines[i].lineTotalCents,
                                  currency: sale.bankCurrency,
                                ),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _TotalRow(
                          label: l10n.sales_subtotal,
                          value: MoneyFormatter.formatCents(
                            sale.subtotalCents,
                            currency: sale.bankCurrency,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _TotalRow(
                          label: l10n.sales_tax,
                          value: MoneyFormatter.formatCents(
                            sale.taxCents,
                            currency: sale.bankCurrency,
                          ),
                        ),
                        const Divider(height: 18),
                        _TotalRow(
                          label: l10n.commonTotal,
                          value: MoneyFormatter.formatCents(
                            sale.totalCents,
                            currency: sale.bankCurrency,
                          ),
                          bold: true,
                        ),
                      ],
                    ),
                  ),
                ),
                if (sale.notes != null && sale.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(l10n.commonNotes, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 0,
                    color: scheme.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(sale.notes!),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _deleteSale(sale),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.error,
                    side: BorderSide(color: scheme.error),
                  ),
                  icon: const Icon(Icons.delete_outline, semanticLabel: ''),
                  label: Text(l10n.sales_deleteSale),
                ),
                if (isBusiness) ...[
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.shipments_title,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _createShipmentForSale,
                        icon: const Icon(
                          Icons.add,
                          size: 18,
                          semanticLabel: '',
                        ),
                        label: Text(l10n.saleDetail_createShipment),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_shipments.isEmpty)
                    Card(
                      elevation: 0,
                      color: scheme.surfaceContainerLow,
                      child: ListTile(
                        leading: const Icon(Icons.local_shipping_outlined),
                        title: Text(l10n.saleDetail_noShipments),
                      ),
                    )
                  else
                    for (final shipment in _shipments)
                      Card(
                        elevation: 0,
                        color: scheme.surfaceContainerLow,
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(Icons.local_shipping_outlined),
                          title: Text(
                            shipment.trackingNumber == null ||
                                    shipment.trackingNumber!.isEmpty
                                ? shipment.carrier
                                : '${shipment.carrier} · ${shipment.trackingNumber}',
                          ),
                          subtitle: Text(
                            '${shipment.recipientName} · '
                            '${shipmentStatusLabel(shipment.status, l10n)}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _openShipment(shipment),
                        ),
                      ),
                ],
              ],
            ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _TotalRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = bold
        ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodyMedium;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(value, style: style),
      ],
    );
  }
}

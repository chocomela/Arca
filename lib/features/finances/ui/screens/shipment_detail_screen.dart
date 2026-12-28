import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../state/shipments_controller.dart';
import '../widgets/shipment_status_ui.dart';
import 'sale_detail_screen.dart';

class ShipmentDetailScreen extends ConsumerStatefulWidget {
  final int shipmentId;

  const ShipmentDetailScreen({super.key, required this.shipmentId});

  @override
  ConsumerState<ShipmentDetailScreen> createState() =>
      _ShipmentDetailScreenState();
}

class _ShipmentDetailScreenState extends ConsumerState<ShipmentDetailScreen> {
  List<({String status, String label})> _transitionsFor(
    String status,
    AppLocalizations l10n,
  ) {
    switch (status) {
      case 'pending':
        return [
          (status: 'picked_up', label: l10n.shipmentDetail_pickUp),
          (status: 'failed', label: l10n.shipments_statusFailed),
        ];
      case 'picked_up':
        return [
          (status: 'in_transit', label: l10n.shipments_statusInTransit),
          (status: 'failed', label: l10n.shipments_statusFailed),
        ];
      case 'in_transit':
        return [
          (status: 'delivered', label: l10n.shipments_statusDelivered),
          (status: 'failed', label: l10n.shipments_statusFailed),
        ];
      case 'failed':
        return [
          (status: 'in_transit', label: l10n.commonRetry),
          (status: 'returned', label: l10n.shipments_statusReturned),
        ];
      default:
        return const [];
    }
  }

  ShipmentView? _shipment;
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
        _error = l10n.shipmentDetail_locked;
      });
      return;
    }
    try {
      final shipment = await repo.getShipment(widget.shipmentId);
      if (!mounted) return;
      setState(() {
        _shipment = shipment;
        _loading = false;
        _error = shipment == null ? l10n.shipmentDetail_notFound : null;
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
        _error = l10n.shipmentDetail_loadError;
      });
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _changeStatus(
    ShipmentView shipment,
    String newStatus,
    String actionLabel,
  ) async {
    if (_busy) return;
    final l10n = context.l10n;
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _StatusNoteDialog(
        message: l10n.shipmentDetail_changeStatus(
          shipmentStatusLabel(newStatus, l10n),
          actionLabel,
        ),
      ),
    );
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(shipmentsControllerProvider.notifier)
          .changeStatus(
            shipment.id,
            newStatus,
            note: note.isEmpty ? null : note,
          );
      await _load();
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _togglePaid(ShipmentView shipment) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(shipmentsControllerProvider.notifier)
          .updateShipment(shipment.id, isPaid: !shipment.isPaid);
      await _load();
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteShipment(ShipmentView shipment) async {
    if (_busy) return;
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.shipments_deleteTitle),
        content: Text(l10n.shipmentDetail_deleteConfirm),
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
      await ref
          .read(shipmentsControllerProvider.notifier)
          .deleteShipment(shipment.id);
      if (!mounted) return;
      navigator.pop(true);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.shipments_deleted)));
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showSnack(e.userMessage);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showSnack(l10n.shipmentDetail_deleteError);
    }
  }

  Future<void> _openSale(ShipmentView shipment) async {
    if (shipment.saleId == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SaleDetailScreen(saleId: shipment.saleId!),
      ),
    );
    if (!mounted) return;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shipment = _shipment;
    final transitions = shipment == null
        ? const <({String status, String label})>[]
        : _transitionsFor(shipment.status, l10n);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.shipmentDetail_title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : shipment == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error ?? l10n.shipmentDetail_notFound),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _buildHeaderCard(context, shipment),
                if (transitions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final transition in transitions)
                        FilledButton.tonalIcon(
                          onPressed: _busy
                              ? null
                              : () => _changeStatus(
                                  shipment,
                                  transition.status,
                                  transition.label,
                                ),
                          icon: const Icon(
                            Icons.arrow_forward,
                            size: 18,
                            semanticLabel: '',
                          ),
                          label: Text(transition.label),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  l10n.shipmentDetail_recipient,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shipment.recipientName,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(shipment.address),
                        if (shipment.notes != null &&
                            shipment.notes!.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            shipment.notes!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.shipmentDetail_dates,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _InfoRow(
                          label: l10n.shipmentDetail_created,
                          value: shipmentDateWithTime(shipment.createdAt),
                        ),
                        _InfoRow(
                          label: l10n.shipmentDetail_shipped,
                          value: shipment.shippedDate == null
                              ? '—'
                              : shipmentDateWithTime(shipment.shippedDate!),
                        ),
                        _InfoRow(
                          label: l10n.shipmentDetail_estimated,
                          value: shipment.estimatedDeliveryDate == null
                              ? '—'
                              : shipmentShortDate(
                                  shipment.estimatedDeliveryDate!,
                                ),
                        ),
                        _InfoRow(
                          label: l10n.shipments_statusDelivered,
                          value: shipment.deliveredDate == null
                              ? '—'
                              : shipmentDateWithTime(shipment.deliveredDate!),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.shipmentDetail_cost,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                MoneyFormatter.formatCents(
                                  shipment.costCents,
                                  currency: 'USD',
                                ),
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
                                color: shipment.isPaid
                                    ? Colors.green.shade700
                                    : scheme.error,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                shipment.isPaid
                                    ? l10n.shipments_paid
                                    : l10n.shipments_unpaid,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _togglePaid(shipment),
                          icon: Icon(
                            shipment.isPaid
                                ? Icons.schedule_outlined
                                : Icons.check_circle_outline,
                          ),
                          label: Text(
                            shipment.isPaid
                                ? l10n.shipmentDetail_markPending
                                : l10n.shipmentDetail_markPaid,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.shipments_costInfo,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (shipment.saleId != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    elevation: 0,
                    color: scheme.surfaceContainerLow,
                    child: ListTile(
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: Text(l10n.shipmentDetail_viewSale),
                      subtitle: Text(
                        shipment.saleShortLabel ??
                            l10n.shipments_associatedSale,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openSale(shipment),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  l10n.shipmentDetail_history,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        for (var i = 0; i < shipment.events.length; i++)
                          _TimelineEventRow(
                            event: shipment.events[i],
                            isLast: i == shipment.events.length - 1,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _deleteShipment(shipment),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.error,
                    side: BorderSide(color: scheme.error),
                  ),
                  icon: const Icon(Icons.delete_outline, semanticLabel: ''),
                  label: Text(l10n.shipments_deleteTitle),
                ),
              ],
            ),
    );
  }

  Widget _buildHeaderCard(BuildContext context, ShipmentView shipment) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColor = shipmentStatusColor(shipment.status, scheme);
    return Card(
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
                    shipment.carrier,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    shipmentStatusLabel(shipment.status, l10n),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              shipment.trackingNumber == null ||
                      shipment.trackingNumber!.isEmpty
                  ? l10n.shipmentDetail_noTracking
                  : l10n.shipmentDetail_tracking(shipment.trackingNumber!),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (shipment.saleShortLabel != null) ...[
              const SizedBox(height: 4),
              Text(
                shipment.saleShortLabel!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusNoteDialog extends StatefulWidget {
  final String message;

  const _StatusNoteDialog({required this.message});

  @override
  State<_StatusNoteDialog> createState() => _StatusNoteDialogState();
}

class _StatusNoteDialogState extends State<_StatusNoteDialog> {
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.shipmentDetail_addNoteTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          const SizedBox(height: 12),
          TextField(
            controller: _noteCtrl,
            maxLines: 2,
            decoration: InputDecoration(labelText: l10n.commonNote),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_noteCtrl.text.trim()),
          child: Text(l10n.commonConfirm),
        ),
      ],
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
      padding: const EdgeInsets.symmetric(vertical: 3),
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

class _TimelineEventRow extends StatelessWidget {
  final ShipmentEventView event;
  final bool isLast;

  const _TimelineEventRow({required this.event, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = shipmentStatusColor(event.status, scheme);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: scheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          shipmentStatusLabel(event.status, l10n),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ),
                      Text(
                        shipmentDateWithTime(event.createdAt),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  if (event.note != null && event.note!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        event.note!,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

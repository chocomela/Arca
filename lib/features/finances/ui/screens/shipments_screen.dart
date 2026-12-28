import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/shipments_controller.dart';
import '../widgets/shipment_status_ui.dart';
import 'shipment_detail_screen.dart';
import 'shipment_form_screen.dart';

class ShipmentsScreen extends ConsumerStatefulWidget {
  const ShipmentsScreen({super.key});

  @override
  ConsumerState<ShipmentsScreen> createState() => _ShipmentsScreenState();
}

class _ShipmentsScreenState extends ConsumerState<ShipmentsScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  String? _statusFilter;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(shipmentsControllerProvider.notifier).loadAll();
    });
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(shipmentsControllerProvider.notifier).loadMore();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm() async {
    await Navigator.of(
      context,
    ).push<int>(MaterialPageRoute(builder: (_) => const ShipmentFormScreen()));
    if (!mounted) return;
    await ref.read(shipmentsControllerProvider.notifier).refresh();
  }

  Future<void> _openDetail(ShipmentView shipment) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ShipmentDetailScreen(shipmentId: shipment.id),
      ),
    );
    if (!mounted) return;
    await ref.read(shipmentsControllerProvider.notifier).refresh();
  }

  Future<void> _grantDelete(ShipmentView shipment) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.shipments_deleteTitle),
        content: Text(
          l10n.shipments_deleteConfirm(
            shipment.carrier,
            shipment.recipientName,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.shipments_deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(shipmentsControllerProvider.notifier)
          .deleteShipment(shipment.id);
      if (!mounted) return;
      _showSnack(l10n.shipments_deleted);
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
    final state = ref.watch(shipmentsControllerProvider);
    final statusChips = <({String? value, String label})>[
      (value: null, label: l10n.shipments_filterAll),
      (value: 'pending', label: l10n.shipments_filterPending),
      (value: 'in_transit', label: l10n.shipments_filterInTransit),
      (value: 'delivered', label: l10n.shipments_filterDelivered),
      (value: 'failed', label: l10n.shipments_filterFailed),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.shipments_title)),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: l10n.shipments_new,
        onPressed: _openForm,
        icon: const Icon(Icons.add, semanticLabel: ''),
        label: Text(l10n.shipments_new),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(shipmentsControllerProvider.notifier).refresh();
        },
        child: Builder(
          builder: (context) {
            final children = <Widget>[
              TextField(
                controller: _searchCtrl,
                onChanged: (value) {
                  setState(() {});
                  ref
                      .read(shipmentsControllerProvider.notifier)
                      .setFilters(
                        search: value.trim().isEmpty ? null : value,
                        clearSearch: value.trim().isEmpty,
                      );
                },
                decoration: InputDecoration(
                  labelText: l10n.shipments_searchLabel,
                  hintText: l10n.shipments_searchHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.commonClearSearch,
                          icon: const Icon(Icons.clear, semanticLabel: ''),
                          onPressed: () {
                            setState(() => _searchCtrl.clear());
                            ref
                                .read(shipmentsControllerProvider.notifier)
                                .setFilters(clearSearch: true);
                          },
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final chip in statusChips)
                    ChoiceChip(
                      label: Text(chip.label),
                      selected: _statusFilter == chip.value,
                      onSelected: (_) {
                        setState(() => _statusFilter = chip.value);
                        ref
                            .read(shipmentsControllerProvider.notifier)
                            .setFilters(
                              status: chip.value,
                              clearStatus: chip.value == null,
                            );
                      },
                    ),
                ],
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
              if (state.loading && state.shipments.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.shipments.isEmpty)
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: Text(
                      _searchCtrl.text.isNotEmpty || _statusFilter != null
                          ? l10n.commonNoResults
                          : l10n.shipments_emptyTitle,
                    ),
                    subtitle: Text(
                      _searchCtrl.text.isNotEmpty || _statusFilter != null
                          ? l10n.shipments_emptyFilteredHint
                          : l10n.shipments_emptyHint,
                    ),
                  ),
                )
              else
                for (final shipment in state.shipments)
                  _ShipmentTile(
                    key: ValueKey('shipment_${shipment.id}'),
                    shipment: shipment,
                    onTap: () => _openDetail(shipment),
                    onLongPress: () => _grantDelete(shipment),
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

class _ShipmentTile extends StatelessWidget {
  final ShipmentView shipment;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ShipmentTile({
    super.key,
    required this.shipment,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColor = shipmentStatusColor(shipment.status, scheme);
    final dateLine = [
      if (shipment.shippedDate != null)
        l10n.shipments_shippedOn(shipmentShortDate(shipment.shippedDate!)),
      if (shipment.estimatedDeliveryDate != null)
        l10n.shipments_estimatedOn(
          shipmentShortDate(shipment.estimatedDeliveryDate!),
        ),
    ].join(' · ');

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        onLongPress: onLongPress,
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.18),
          foregroundColor: statusColor,
          child: const Icon(Icons.local_shipping_outlined),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                shipment.trackingNumber == null ||
                        shipment.trackingNumber!.isEmpty
                    ? shipment.carrier
                    : '${shipment.carrier} · ${shipment.trackingNumber}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                shipmentStatusLabel(shipment.status, l10n),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              shipment.recipientName,
              style: theme.textTheme.bodyMedium,
              overflow: TextOverflow.ellipsis,
            ),
            if (dateLine.isNotEmpty)
              Text(dateLine, style: theme.textTheme.bodySmall),
            if (shipment.saleId != null) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  l10n.shipments_linkedToSale,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        trailing: shipment.costCents > 0
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    MoneyFormatter.formatCents(
                      shipment.costCents,
                      currency: 'USD',
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    shipment.isPaid
                        ? l10n.shipments_paid
                        : l10n.shipments_unpaid,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: shipment.isPaid
                          ? Colors.green.shade700
                          : scheme.error,
                    ),
                  ),
                ],
              )
            : null,
      ),
    );
  }
}

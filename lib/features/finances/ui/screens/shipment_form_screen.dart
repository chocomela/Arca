import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/sales_controller.dart';
import '../../state/shipments_controller.dart';
import '../widgets/amount_field.dart';
import '../widgets/shipment_status_ui.dart';

class ShipmentFormScreen extends ConsumerStatefulWidget {
  final int? initialSaleId;

  const ShipmentFormScreen({super.key, this.initialSaleId});

  @override
  ConsumerState<ShipmentFormScreen> createState() => _ShipmentFormScreenState();
}

class _ShipmentFormScreenState extends ConsumerState<ShipmentFormScreen> {
  final _carrierCtrl = TextEditingController();
  final _trackingCtrl = TextEditingController();
  final _recipientCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _costCtrl = TextEditingController();

  int? _saleId;
  bool _isPaid = false;
  DateTime? _estimatedDate;
  bool _saving = false;
  bool _prefilledSale = false;
  String? _error;

  static const _carrierSuggestions = ['MRW', 'Zoom', 'DHL', 'FedEx'];

  @override
  void initState() {
    super.initState();
    _saleId = widget.initialSaleId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(salesControllerProvider.notifier)
          .loadAll(filters: const SalesFilters());
    });
  }

  @override
  void dispose() {
    _carrierCtrl.dispose();
    _trackingCtrl.dispose();
    _recipientCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  String _saleOptionLabel(SaleView sale, AppLocalizations l10n) {
    final months = [
      l10n.shipments_monthJan,
      l10n.shipments_monthFeb,
      l10n.shipments_monthMar,
      l10n.shipments_monthApr,
      l10n.shipments_monthMay,
      l10n.shipments_monthJun,
      l10n.shipments_monthJul,
      l10n.shipments_monthAug,
      l10n.shipments_monthSep,
      l10n.shipments_monthOct,
      l10n.shipments_monthNov,
      l10n.shipments_monthDec,
    ];
    final local = sale.date.toLocal();
    return l10n.shipments_saleOption(local.day, months[local.month - 1]);
  }

  int? _parseCostCents() {
    final text = _costCtrl.text.trim();
    if (text.isEmpty) return 0;
    return AmountCalculator.evaluateToCents(text);
  }

  Future<void> _pickEstimatedDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _estimatedDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _estimatedDate = DateTime(picked.year, picked.month, picked.day);
    });
  }

  void _selectSale(int? saleId, SalesState salesState) {
    setState(() {
      _saleId = saleId;
      _prefilledSale = true;
      if (saleId != null) {
        final sale = salesState.byId(saleId);
        final customerName = sale?.customerName?.trim();
        if (customerName != null && customerName.isNotEmpty) {
          _recipientCtrl.text = customerName;
        }
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = context.l10n;
    final carrier = _carrierCtrl.text.trim();
    final recipient = _recipientCtrl.text.trim();
    final address = _addressCtrl.text.trim();
    if (carrier.isEmpty) {
      setState(() => _error = l10n.shipments_errorCarrier);
      return;
    }
    if (recipient.isEmpty) {
      setState(() => _error = l10n.shipments_errorRecipient);
      return;
    }
    if (address.isEmpty) {
      setState(() => _error = l10n.shipments_errorAddress);
      return;
    }
    final costCents = _parseCostCents();
    if (costCents == null) {
      setState(() => _error = l10n.shipments_errorInvalidCost);
      return;
    }
    if (costCents < 0) {
      setState(() => _error = l10n.shipments_errorNegativeCost);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final shipmentsCtrl = ref.read(shipmentsControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final tracking = _trackingCtrl.text.trim();
      final notes = _notesCtrl.text.trim();
      final id = await shipmentsCtrl.createShipment(
        saleId: _saleId,
        carrier: carrier,
        trackingNumber: tracking.isEmpty ? null : tracking,
        recipientName: recipient,
        address: address,
        notes: notes.isEmpty ? null : notes,
        costCents: costCents,
        isPaid: _isPaid,
        estimatedDeliveryDate: _estimatedDate,
      );
      if (!mounted) return;
      navigator.pop(id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.shipments_created),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: l10n.shipments_undo,
              onPressed: () {
                shipmentsCtrl.deleteShipment(id);
              },
            ),
          ),
        );
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.userMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = l10n.shipments_errorSave;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final salesState = ref.watch(salesControllerProvider);
    final recentSales = salesState.sales.take(50).toList(growable: false);

    if (_saleId != null && !_prefilledSale) {
      final sale = salesState.byId(_saleId);
      if (sale != null) {
        _prefilledSale = true;
        final customerName = sale.customerName?.trim();
        if (customerName != null && customerName.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _recipientCtrl.text.trim().isEmpty) {
              _recipientCtrl.text = customerName;
            }
          });
        }
      }
    }

    final saleItemsIds = <int>{for (final sale in recentSales) sale.id};
    final selectedSaleValue = _saleId != null && saleItemsIds.contains(_saleId)
        ? _saleId!
        : 0;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.shipments_new)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            DropdownButtonFormField<int>(
              key: ValueKey(
                'shipment_sale_${selectedSaleValue}_${recentSales.length}',
              ),
              initialValue: selectedSaleValue,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.shipments_associatedSale,
                prefixIcon: const Icon(Icons.receipt_long_outlined),
              ),
              items: [
                DropdownMenuItem<int>(
                  value: 0,
                  child: Text(l10n.shipments_noAssociatedSale),
                ),
                for (final sale in recentSales)
                  DropdownMenuItem<int>(
                    value: sale.id,
                    child: Text(
                      '${_saleOptionLabel(sale, l10n)} · '
                      '${sale.customerName ?? l10n.shipments_noCustomer} · '
                      '${MoneyFormatter.formatCents(sale.totalCents, currency: sale.bankCurrency)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => _selectSale(
                      (value == null || value == 0) ? null : value,
                      salesState,
                    ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _carrierCtrl,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.shipments_carrier,
                hintText: l10n.shipments_carrierHint,
                prefixIcon: const Icon(Icons.local_shipping_outlined),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final carrier in _carrierSuggestions)
                  ActionChip(
                    label: Text(carrier),
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                            _carrierCtrl.text = carrier;
                          }),
                  ),
                ActionChip(
                  label: Text(l10n.shipments_other),
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          _carrierCtrl.clear();
                        }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _trackingCtrl,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: l10n.shipments_trackingNumber,
                hintText: l10n.shipments_trackingHint,
                prefixIcon: const Icon(Icons.qr_code_2),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _recipientCtrl,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.shipments_recipientName,
                prefixIcon: const Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addressCtrl,
              enabled: !_saving,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.shipments_address,
                prefixIcon: const Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              enabled: !_saving,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.commonNotes,
                prefixIcon: const Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 12),
            AmountField(
              controller: _costCtrl,
              labelText: l10n.shipments_cost,
              allowZero: true,
              showQuickOperators: false,
              enabled: !_saving,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.shipments_costInfo,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              color: scheme.surfaceContainerLow,
              child: SwitchListTile(
                secondary: const Icon(Icons.payments_outlined),
                title: Text(l10n.shipments_isPaid),
                value: _isPaid,
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _isPaid = value),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : _pickEstimatedDate,
                    icon: const Icon(
                      Icons.event_outlined,
                      size: 18,
                      semanticLabel: '',
                    ),
                    label: Text(
                      _estimatedDate == null
                          ? l10n.shipments_estimatedDateOptional
                          : l10n.shipments_estimatedDate(
                              shipmentShortDate(_estimatedDate!),
                            ),
                    ),
                  ),
                ),
                if (_estimatedDate != null)
                  IconButton(
                    tooltip: l10n.shipments_removeDate,
                    onPressed: _saving
                        ? null
                        : () => setState(() => _estimatedDate = null),
                    icon: const Icon(Icons.clear, semanticLabel: ''),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Guardando...' : 'Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}

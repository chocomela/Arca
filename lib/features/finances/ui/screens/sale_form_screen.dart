import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arca/l10n/l10n.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../state/banks_controller.dart';
import '../../state/customers_controller.dart';
import '../../state/products_controller.dart';
import '../../state/sales_controller.dart';
import '../widgets/amount_field.dart';
import 'customer_form_screen.dart';

class _SaleLineDraft {
  final int id;
  int? productId;
  final TextEditingController quantityCtrl;
  final TextEditingController priceCtrl;

  _SaleLineDraft({required this.id, String quantity = '1', String price = ''})
    : quantityCtrl = TextEditingController(text: quantity),
      priceCtrl = TextEditingController(text: price);

  void dispose() {
    quantityCtrl.dispose();
    priceCtrl.dispose();
  }
}

class SaleFormScreen extends ConsumerStatefulWidget {
  const SaleFormScreen({super.key});

  @override
  ConsumerState<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends ConsumerState<SaleFormScreen> {
  final _taxCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  final List<_SaleLineDraft> _lines = [];
  int _nextLineId = 1;
  int? _customerId;
  int? _bankId;
  DateTime _date = DateTime.now();
  DateTime _paidDate = DateTime.now();
  bool _isPaid = true;
  bool _saving = false;
  bool _autoSelectBankTried = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _taxCtrl.addListener(_onFieldChanged);
    _lines.add(_newLine());
  }

  @override
  void dispose() {
    _taxCtrl.removeListener(_onFieldChanged);
    _taxCtrl.dispose();
    _notesCtrl.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  _SaleLineDraft _newLine() {
    final line = _SaleLineDraft(id: _nextLineId++);
    line.quantityCtrl.addListener(_onFieldChanged);
    line.priceCtrl.addListener(_onFieldChanged);
    return line;
  }

  void _addLine() {
    setState(() => _lines.add(_newLine()));
  }

  void _removeLine(_SaleLineDraft line) {
    if (_lines.length <= 1) return;
    setState(() {
      _lines.remove(line);
      line.dispose();
    });
  }

  void _selectProduct(_SaleLineDraft line, int? productId) {
    final products = ref.read(productsControllerProvider).products;
    line.productId = productId;
    if (productId != null) {
      for (final product in products) {
        if (product.id == productId) {
          line.priceCtrl.text = AmountCalculator.formatPlainDecimal(
            product.priceCents,
          );
          break;
        }
      }
    }
    if (mounted) setState(() {});
  }

  int? _parsePriceCents(_SaleLineDraft line) {
    final text = line.priceCtrl.text.trim();
    if (text.isEmpty) return 0;
    return AmountCalculator.evaluateToCents(text);
  }

  int _subtotalCents() {
    var total = 0;
    for (final line in _lines) {
      final qty = int.tryParse(line.quantityCtrl.text.trim()) ?? 0;
      final price = _parsePriceCents(line) ?? 0;
      if (qty > 0 && price > 0) {
        total += qty * price;
      }
    }
    return total;
  }

  int _taxCents() {
    final text = _taxCtrl.text.trim();
    if (text.isEmpty) return 0;
    final cents = AmountCalculator.evaluateToCents(text);
    if (cents == null || cents < 0) return 0;
    return cents;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _pickPaidDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _paidDate = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _addCustomerInline() async {
    final createdId = await Navigator.of(
      context,
    ).push<int>(MaterialPageRoute(builder: (_) => const CustomerFormScreen()));
    if (!mounted) return;
    await ref.read(customersControllerProvider.notifier).refresh();
    if (!mounted) return;
    if (createdId != null) {
      setState(() => _customerId = createdId);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = context.l10n;
    final bankId = _bankId;
    if (bankId == null) {
      setState(() => _error = l10n.sales_errorSelectBank);
      return;
    }
    if (_lines.isEmpty) {
      setState(() => _error = l10n.sales_errorAddProduct);
      return;
    }

    final resolvedLines =
        <({int productId, int quantity, int unitPriceCents})>[];
    for (final line in _lines) {
      if (line.productId == null) {
        setState(() => _error = l10n.sales_errorSelectLineProduct);
        return;
      }
      final qty = int.tryParse(line.quantityCtrl.text.trim());
      if (qty == null || qty <= 0) {
        setState(() => _error = l10n.sales_errorQuantity);
        return;
      }
      final price = _parsePriceCents(line);
      if (price == null) {
        setState(() => _error = l10n.sales_errorUnitPrice);
        return;
      }
      if (price < 0) {
        setState(() => _error = l10n.sales_errorNegativePrice);
        return;
      }
      resolvedLines.add((
        productId: line.productId!,
        quantity: qty,
        unitPriceCents: price,
      ));
    }

    final taxText = _taxCtrl.text.trim();
    int taxCents = 0;
    if (taxText.isNotEmpty) {
      final parsed = AmountCalculator.evaluateToCents(taxText);
      if (parsed == null || parsed < 0) {
        setState(() => _error = l10n.sales_errorTax);
        return;
      }
      taxCents = parsed;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final salesCtrl = ref.read(salesControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final notes = _notesCtrl.text.trim();
      final result = await salesCtrl.createSale(
        bankId: bankId,
        customerId: _customerId,
        date: _date,
        lines: resolvedLines,
        taxCents: taxCents,
        isPaid: _isPaid,
        paidDate: _isPaid ? _paidDate : null,
        notes: notes.isEmpty ? null : notes,
      );
      if (!mounted) return;
      navigator.pop(result.saleId);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.sales_created),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: l10n.sales_undo,
              onPressed: () {
                salesCtrl.deleteSale(result.saleId);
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
        _error = l10n.sales_errorSave;
      });
    }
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
    final banksState = ref.watch(banksControllerProvider);
    final customersState = ref.watch(customersControllerProvider);
    final productsState = ref.watch(productsControllerProvider);

    final activeBanks = banksState.activeBanks;
    if (_bankId == null && activeBanks.length == 1 && !_autoSelectBankTried) {
      _autoSelectBankTried = true;
      final id = activeBanks.single.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _bankId == null) {
          setState(() => _bankId = id);
        }
      });
    }

    final activeCustomers = customersState.activeCustomers;
    final selectedBank = banksState.byId(_bankId);
    final currency = selectedBank?.currency ?? 'USD';
    final subtotalCents = _subtotalCents();
    final taxCents = _taxCents();
    final totalCents = subtotalCents + taxCents;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.sales_newSale)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            OutlinedButton.icon(
              onPressed: _saving ? null : _pickDate,
              icon: const Icon(
                Icons.event_outlined,
                size: 18,
                semanticLabel: '',
              ),
              label: Text(l10n.sales_dateLabel(_formatDate(_date))),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('sale_customer_${_customerId ?? 0}'),
                    initialValue: _customerId ?? 0,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.sales_customer,
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                    items: [
                      DropdownMenuItem<int>(
                        value: 0,
                        child: Text(l10n.sales_noCustomer),
                      ),
                      for (final customer in activeCustomers)
                        DropdownMenuItem<int>(
                          value: customer.id,
                          child: Text(
                            customer.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) {
                            setState(() {
                              _customerId = (value == null || value == 0)
                                  ? null
                                  : value;
                            });
                          },
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: TextButton.icon(
                      onPressed: _saving ? null : _addCustomerInline,
                      icon: const Icon(
                        Icons.person_add_alt_1_outlined,
                        size: 18,
                        semanticLabel: '',
                      ),
                      label: Text(
                        l10n.customers_newCustomer,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: ValueKey('sale_bank_${_bankId ?? 0}'),
              initialValue: _bankId ?? 0,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.sales_bank,
                prefixIcon: const Icon(Icons.account_balance_outlined),
              ),
              items: [
                DropdownMenuItem<int>(
                  value: 0,
                  child: Text(l10n.sales_selectBank),
                ),
                for (final bank in activeBanks)
                  DropdownMenuItem<int>(
                    value: bank.id,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            bank.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          bank.currency,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) {
                      setState(() {
                        _bankId = (value == null || value == 0) ? null : value;
                      });
                    },
            ),
            const SizedBox(height: 16),
            Text(l10n.sales_products, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (var i = 0; i < _lines.length; i++)
              _buildLineCard(
                context,
                index: i,
                line: _lines[i],
                productsState: productsState,
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _saving ? null : _addLine,
                icon: const Icon(Icons.add, semanticLabel: ''),
                label: Text(l10n.sales_addProduct),
              ),
            ),
            const SizedBox(height: 8),
            AmountField(
              controller: _taxCtrl,
              currency: currency,
              labelText: l10n.sales_tax,
              allowZero: true,
              showQuickOperators: false,
              enabled: !_saving,
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              color: scheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.sales_subtotal),
                        Text(
                          MoneyFormatter.formatCents(
                            subtotalCents,
                            currency: currency,
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.commonTotal),
                        Text(
                          MoneyFormatter.formatCents(
                            totalCents,
                            currency: currency,
                          ),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              color: scheme.surfaceContainerLow,
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.payments_outlined),
                    title: Text(l10n.sales_statusPaid),
                    value: _isPaid,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _isPaid = value),
                  ),
                  if (_isPaid) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.event_available_outlined),
                      title: Text(l10n.sales_paymentDate),
                      subtitle: Text(_formatDate(_paidDate)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _saving ? null : _pickPaidDate,
                    ),
                  ],
                ],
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
              label: Text(_saving ? l10n.commonSaving : l10n.commonSave),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLineCard(
    BuildContext context, {
    required int index,
    required _SaleLineDraft line,
    required ProductsState productsState,
  }) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = line.productId == null
        ? null
        : productsState.byId(line.productId);
    final qty = int.tryParse(line.quantityCtrl.text.trim()) ?? 0;
    final lowStock = selected != null && qty > selected.currentStock;

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('sale_line_product_${line.id}'),
                    initialValue: line.productId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: index == 0
                          ? l10n.sales_product
                          : l10n.sales_productNumber(index + 1),
                      prefixIcon: const Icon(Icons.inventory_2_outlined),
                    ),
                    items: [
                      for (final product in productsState.products.where(
                        (p) => p.isActive || p.id == line.productId,
                      ))
                        DropdownMenuItem<int>(
                          value: product.id,
                          child: Text(
                            product.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) => _selectProduct(line, value),
                  ),
                ),
                IconButton(
                  tooltip: l10n.sales_removeLine,
                  onPressed: _lines.length <= 1 || _saving
                      ? null
                      : () => _removeLine(line),
                  icon: const Icon(Icons.close, semanticLabel: ''),
                ),
              ],
            ),
            if (selected != null) ...[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  l10n.sales_stockAvailable(
                    selected.currentStock,
                    selected.unitLabel,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: lowStock
                        ? Colors.orange.shade800
                        : scheme.onSurfaceVariant,
                    fontWeight: lowStock ? FontWeight.w600 : null,
                  ),
                ),
              ),
              if (lowStock)
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 2),
                  child: Text(
                    l10n.sales_insufficientStock(selected.currentStock, qty),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.orange.shade800,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: line.quantityCtrl,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: l10n.sales_quantity,
                      prefixIcon: const Icon(Icons.numbers),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AmountField(
                    controller: line.priceCtrl,
                    labelText: l10n.sales_unitPrice,
                    allowZero: true,
                    showQuickOperators: false,
                    enabled: !_saving,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

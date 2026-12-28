import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/inventory_controller.dart';
import '../../state/products_controller.dart';
import 'amount_field.dart';

Future<bool?> showAddStockMovementSheet(
  BuildContext context, {
  ProductView? product,
  String initialType = 'in',
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        AddStockMovementSheet(product: product, initialType: initialType),
  );
}

class AddStockMovementSheet extends ConsumerStatefulWidget {
  final ProductView? product;
  final String initialType;

  const AddStockMovementSheet({
    super.key,
    this.product,
    this.initialType = 'in',
  });

  @override
  ConsumerState<AddStockMovementSheet> createState() =>
      _AddStockMovementSheetState();
}

class _AddStockMovementSheetState extends ConsumerState<AddStockMovementSheet> {
  final _formKey = GlobalKey<FormState>();
  final _quantityCtrl = TextEditingController();
  final _unitCostCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late String _type;
  int? _productId;
  DateTime _date = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType == 'out' || widget.initialType == 'adjust'
        ? widget.initialType
        : 'in';
    _productId = widget.product?.id;
  }

  @override
  void dispose() {
    _quantityCtrl.dispose();
    _unitCostCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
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

  Future<void> _submit() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final l10n = context.l10n;
    final productId = _productId;
    if (productId == null) {
      setState(() => _error = l10n.stock_selectProduct);
      return;
    }

    final rawQuantity = _quantityCtrl.text.trim();
    final parsedQuantity = int.tryParse(rawQuantity);
    if (_type == 'adjust') {
      if (parsedQuantity == null || parsedQuantity == 0) {
        setState(() => _error = l10n.stock_adjustNotZero);
        return;
      }
    } else if (parsedQuantity == null || parsedQuantity <= 0) {
      setState(() => _error = l10n.stock_qtyPositiveError);
      return;
    }

    int? unitCostCents;
    if (_type == 'in') {
      final rawCost = _unitCostCtrl.text.trim();
      if (rawCost.isNotEmpty) {
        final cents = AmountCalculator.evaluateToCents(rawCost);
        if (cents == null || cents < 0) {
          setState(() => _error = l10n.stock_invalidUnitCost);
          return;
        }
        unitCostCents = cents;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final inventoryCtrl = ref.read(inventoryControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final note = _noteCtrl.text.trim();
      final id = await inventoryCtrl.addMovement(
        productId: productId,
        type: _type,
        quantity: parsedQuantity,
        unitCostCents: unitCostCents,
        date: _date,
        referenceType: _type == 'adjust' ? 'adjust' : 'manual',
        note: note.isEmpty ? null : note,
      );
      if (!mounted) return;
      navigator.pop(true);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.stock_movementRegistered),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: l10n.commonUndo,
              onPressed: () {
                inventoryCtrl.deleteMovement(id);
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
        _error = l10n.stock_movementSaveError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final productsState = ref.watch(productsControllerProvider);
    final products = productsState.products
        .where((p) => p.isActive || p.id == _productId)
        .toList(growable: false);
    final hasSelected =
        _productId == null || products.any((p) => p.id == _productId);
    final quantityLabel = _type == 'adjust'
        ? l10n.stock_adjustQtyLabel
        : l10n.purchases_quantity;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.stock_title,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment<String>(
                      value: 'in',
                      icon: const Icon(Icons.add, semanticLabel: ''),
                      label: Text(l10n.products_movementIn),
                    ),
                    ButtonSegment<String>(
                      value: 'out',
                      icon: const Icon(Icons.remove, semanticLabel: ''),
                      label: Text(l10n.products_movementOut),
                    ),
                    ButtonSegment<String>(
                      value: 'adjust',
                      icon: const Icon(Icons.tune, semanticLabel: ''),
                      label: Text(l10n.stock_adjust),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: _saving
                      ? null
                      : (selection) {
                          setState(() {
                            _type = selection.first;
                            _error = null;
                          });
                        },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: hasSelected ? _productId : null,
                  decoration: InputDecoration(
                    labelText: l10n.commonProduct,
                    prefixIcon: const Icon(Icons.inventory_2_outlined),
                  ),
                  items: [
                    for (final product in products)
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
                      : (value) => setState(() => _productId = value),
                  validator: (value) =>
                      value == null ? l10n.stock_selectProduct : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _quantityCtrl,
                  enabled: !_saving,
                  keyboardType: TextInputType.numberWithOptions(
                    signed: _type == 'adjust',
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(_type == 'adjust' ? r'^-?\d*' : r'^\d*'),
                    ),
                  ],
                  decoration: InputDecoration(
                    labelText: quantityLabel,
                    prefixIcon: const Icon(Icons.numbers),
                  ),
                  validator: (value) {
                    final parsed = int.tryParse((value ?? '').trim());
                    if (_type == 'adjust') {
                      if (parsed == null || parsed == 0) {
                        return l10n.stock_enterNonZeroQty;
                      }
                    } else {
                      if (parsed == null || parsed <= 0) {
                        return l10n.stock_enterPositiveQty;
                      }
                    }
                    return null;
                  },
                ),
                if (_type == 'in') ...[
                  const SizedBox(height: 12),
                  AmountField(
                    controller: _unitCostCtrl,
                    labelText: l10n.purchases_unitCost,
                    allowZero: true,
                    showQuickOperators: false,
                    enabled: !_saving,
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) return null;
                      final cents = AmountCalculator.evaluateToCents(text);
                      if (cents == null) {
                        return l10n.products_errInvalidExpression;
                      }
                      if (cents < 0) return l10n.products_errNonNegative;
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickDate,
                  icon: const Icon(
                    Icons.event_outlined,
                    size: 18,
                    semanticLabel: '',
                  ),
                  label: Text(
                    l10n.purchases_dateWithValue(
                      '${_date.day.toString().padLeft(2, '0')}/'
                      '${_date.month.toString().padLeft(2, '0')}/${_date.year}',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _noteCtrl,
                  enabled: !_saving,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: l10n.commonNote,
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
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: Text(
                    _saving ? l10n.commonRegistering : l10n.commonConfirm,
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

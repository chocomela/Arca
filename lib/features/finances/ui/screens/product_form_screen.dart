import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/categories_controller.dart';
import '../../state/products_controller.dart';
import '../widgets/amount_field.dart';

class ProductFormScreen extends ConsumerStatefulWidget {
  final ProductView? product;

  const ProductFormScreen({super.key, this.product});

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  final _barcodeCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _minStockCtrl = TextEditingController(text: '0');

  int _categoryId = 0; // 0 = sin categoría
  String _unit = 'unit';
  bool _active = true;
  bool _saving = false;
  String? _error;

  static const _unitValues = <String>{'unit', 'kg', 'l', 'box'};

  static List<({String value, String label})> _unitOptions(
    AppLocalizations l10n,
  ) => [
    (value: 'unit', label: l10n.products_unitUnit),
    (value: 'kg', label: l10n.products_unitKg),
    (value: 'l', label: l10n.products_unitL),
    (value: 'box', label: l10n.products_unitBox),
  ];

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    if (product != null) {
      _nameCtrl.text = product.name;
      _descriptionCtrl.text = product.description ?? '';
      _skuCtrl.text = product.sku ?? '';
      _barcodeCtrl.text = product.barcode ?? '';
      _costCtrl.text = AmountCalculator.formatPlainDecimal(product.costCents);
      _priceCtrl.text = AmountCalculator.formatPlainDecimal(product.priceCents);
      _minStockCtrl.text = product.minStock.toString();
      _categoryId = product.categoryId ?? 0;
      _unit = _unitValues.contains(product.unit) ? product.unit : 'unit';
      _active = product.isActive;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descriptionCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _costCtrl.dispose();
    _priceCtrl.dispose();
    _minStockCtrl.dispose();
    super.dispose();
  }

  int? _parseOptionalCents(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return 0;
    return AmountCalculator.evaluateToCents(text);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final costCents = _parseOptionalCents(_costCtrl.text);
    final priceCents = _parseOptionalCents(_priceCtrl.text);
    if (costCents == null || priceCents == null) {
      setState(() => _error = context.l10n.products_errReviewCostPrice);
      return;
    }
    if (costCents < 0 || priceCents < 0) {
      setState(() => _error = context.l10n.products_errCostPriceNonNegative);
      return;
    }
    final minStock = int.tryParse(_minStockCtrl.text.trim()) ?? 0;
    if (minStock < 0) {
      setState(() => _error = context.l10n.products_errMinStockNegative);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final ctrl = ref.read(productsControllerProvider.notifier);
      final name = _nameCtrl.text.trim();
      final description = _descriptionCtrl.text.trim();
      final sku = _skuCtrl.text.trim();
      final barcode = _barcodeCtrl.text.trim();
      final categoryId = _categoryId == 0 ? null : _categoryId;

      int resultId;
      final existing = widget.product;
      if (existing == null) {
        resultId = await ctrl.create(
          name: name,
          description: description.isEmpty ? null : description,
          sku: sku.isEmpty ? null : sku,
          barcode: barcode.isEmpty ? null : barcode,
          categoryId: categoryId,
          costCents: costCents,
          priceCents: priceCents,
          minStock: minStock,
          unit: _unit,
        );
      } else {
        resultId = existing.id;
        await ctrl.update(
          existing.id,
          name: name,
          description: description.isEmpty ? null : description,
          clearDescription: description.isEmpty,
          sku: sku.isEmpty ? null : sku,
          clearSku: sku.isEmpty,
          barcode: barcode.isEmpty ? null : barcode,
          clearBarcode: barcode.isEmpty,
          categoryId: categoryId,
          clearCategoryId: categoryId == null,
          costCents: costCents,
          priceCents: priceCents,
          minStock: minStock,
          unit: _unit,
          isActive: _active,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(resultId);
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
        _error = context.l10n.products_errSaveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final unitOptions = _unitOptions(l10n);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final expenseCategories = categoriesState.items
        .where((c) => c.direction == 'expense')
        .toList(growable: false);
    final hasSelectedCategory =
        _categoryId == 0 || expenseCategories.any((c) => c.id == _categoryId);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.product == null ? l10n.products_new : l10n.products_editTitle,
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.commonName,
                  prefixIcon: const Icon(Icons.inventory_2_outlined),
                ),
                validator: (value) {
                  if ((value?.trim() ?? '').isEmpty) {
                    return l10n.products_errNameRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionCtrl,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.commonDescription,
                  prefixIcon: const Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _skuCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'SKU',
                        prefixIcon: Icon(Icons.tag),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _barcodeCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: l10n.products_barcode,
                        prefixIcon: const Icon(Icons.qr_code_2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: hasSelectedCategory ? _categoryId : 0,
                decoration: InputDecoration(
                  labelText: l10n.products_category,
                  prefixIcon: const Icon(Icons.category_outlined),
                ),
                items: [
                  DropdownMenuItem<int>(
                    value: 0,
                    child: Text(l10n.products_uncategorized),
                  ),
                  for (final category in expenseCategories)
                    DropdownMenuItem<int>(
                      value: category.id,
                      child: Text(
                        categoriesState.fullName(category.id),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _categoryId = value ?? 0),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AmountField(
                      controller: _costCtrl,
                      labelText: l10n.products_cost,
                      allowZero: true,
                      showQuickOperators: false,
                      validator: _moneyValidator,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AmountField(
                      controller: _priceCtrl,
                      labelText: l10n.products_salePriceLabel,
                      allowZero: true,
                      showQuickOperators: false,
                      validator: _moneyValidator,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _minStockCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: l10n.products_minStock,
                        prefixIcon: const Icon(Icons.low_priority),
                      ),
                      validator: (value) {
                        final parsed = int.tryParse((value ?? '').trim());
                        if (parsed != null && parsed < 0) {
                          return l10n.products_errNonNegative;
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _unit,
                      decoration: InputDecoration(
                        labelText: l10n.products_unit,
                        prefixIcon: const Icon(Icons.straighten),
                      ),
                      items: [
                        for (final option in unitOptions)
                          DropdownMenuItem<String>(
                            value: option.value,
                            child: Text(option.label),
                          ),
                      ],
                      onChanged: _saving
                          ? null
                          : (value) => setState(() => _unit = value ?? 'unit'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: scheme.surfaceContainerLow,
                child: SwitchListTile(
                  secondary: const Icon(Icons.visibility_outlined),
                  title: Text(l10n.products_active),
                  subtitle: Text(l10n.products_activeSubtitle),
                  value: _active,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _active = value),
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
      ),
    );
  }

  String? _moneyValidator(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final cents = AmountCalculator.evaluateToCents(text);
    if (cents == null) return context.l10n.products_errInvalidExpression;
    if (cents < 0) return context.l10n.products_errNonNegative;
    return null;
  }
}

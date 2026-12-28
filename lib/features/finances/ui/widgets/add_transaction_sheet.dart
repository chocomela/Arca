import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/banks_controller.dart';
import '../../state/categories_controller.dart';
import '../../state/templates_controller.dart';
import '../../state/transactions_controller.dart';
import 'amount_field.dart';
import 'template_chips.dart';

Future<void> showAddTransactionSheet(
  BuildContext context, {
  String initialDirection = 'expense',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => AddTransactionSheet(initialDirection: initialDirection),
  );
}

class AddTransactionSheet extends ConsumerStatefulWidget {
  final String initialDirection;

  const AddTransactionSheet({super.key, this.initialDirection = 'expense'});

  @override
  ConsumerState<AddTransactionSheet> createState() =>
      _AddTransactionSheetState();
}

class _AddTransactionSheetState extends ConsumerState<AddTransactionSheet> {
  static final DateFormat _dateFormat = DateFormat('EEE d MMM yyyy', 'es_VE');

  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _templateNameCtrl = TextEditingController();

  late String _direction;
  int? _bankId;
  int? _categoryId;
  late DateTime _date;
  bool _isAntExpense = false;
  bool _saveAsTemplate = false;
  int? _selectedTemplateId;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _direction = widget.initialDirection;
    _date = DateTime.now();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _noteCtrl.dispose();
    _templateNameCtrl.dispose();
    super.dispose();
  }

  void _applyTemplate(
    TransactionTemplate tpl,
    List<BankAccount> activeBanks,
    CategoriesState catState,
  ) {
    setState(() {
      _selectedTemplateId = tpl.id;
      _direction = tpl.direction;

      if (tpl.bankId != null && activeBanks.any((b) => b.id == tpl.bankId)) {
        _bankId = tpl.bankId;
      }
      final cat = catState.byId(tpl.categoryId);
      if (cat != null && cat.direction == tpl.direction) {
        _categoryId = cat.id;
      } else {
        _categoryId = null;
      }

      if (tpl.amountCents != null) {
        _amountCtrl.text = AmountCalculator.formatPlainDecimal(
          tpl.amountCents!,
        );
      }
      _descCtrl.text = tpl.description ?? tpl.name;
      _noteCtrl.text = tpl.note ?? '';
      _isAntExpense = tpl.direction == 'expense' && tpl.isAntExpense;
      _errorMessage = null;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
      locale: const Locale('es', 'VE'),
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  Future<void> _submit(List<BankAccount> activeBanks) async {
    if (_submitting) return;
    final l10n = context.l10n;

    // Resolver la expresión matemática antes de validar el formulario.
    final resolvedCents = AmountField.resolveCents(_amountCtrl.text);
    if (resolvedCents != null && resolvedCents > 0) {
      final formatted = AmountCalculator.formatPlainDecimal(resolvedCents);
      if (_amountCtrl.text != formatted) {
        _amountCtrl.text = formatted;
      }
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final bankId =
        _bankId ?? (activeBanks.isNotEmpty ? activeBanks.first.id : null);
    if (bankId == null) {
      setState(() {
        _errorMessage = l10n.txErrorNoAccount;
      });
      return;
    }

    final amountCents = AmountField.resolveCents(_amountCtrl.text);
    if (amountCents == null || amountCents <= 0) {
      setState(() {
        _errorMessage = l10n.txErrorInvalidAmount;
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final desc = _descCtrl.text.trim();
      final note = _noteCtrl.text.trim();
      final isAnt = _direction == 'expense' && _isAntExpense;

      await ref
          .read(transactionsControllerProvider.notifier)
          .createTransaction(
            direction: _direction,
            bankId: bankId,
            categoryId: _categoryId,
            amountCents: amountCents,
            date: _date,
            description: desc.isEmpty ? null : desc,
            note: note.isEmpty ? null : note,
            isAntExpense: isAnt,
          );

      if (_selectedTemplateId != null) {
        await ref
            .read(templatesControllerProvider.notifier)
            .incrementUsage(_selectedTemplateId!);
      }

      if (_saveAsTemplate) {
        final categories = ref.read(categoriesControllerProvider);
        final tplNameRaw = _templateNameCtrl.text.trim();
        final fallbackName = desc.isNotEmpty
            ? desc
            : (_categoryId != null
                  ? categories.fullName(_categoryId)
                  : (_direction == 'income'
                        ? l10n.txQuickIncome
                        : l10n.txQuickExpense));

        await ref
            .read(templatesControllerProvider.notifier)
            .createTemplate(
              name: tplNameRaw.isEmpty ? fallbackName : tplNameRaw,
              direction: _direction,
              bankId: bankId,
              categoryId: _categoryId,
              amountCents: amountCents,
              description: desc.isEmpty ? null : desc,
              note: note.isEmpty ? null : note,
              isAntExpense: isAnt,
            );
      }

      HapticFeedback.lightImpact();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _direction == 'income' ? l10n.txIncomeSaved : l10n.txExpenseSaved,
            ),
          ),
        );
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.userMessage);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = l10n.txSaveFailed;
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  List<_CategoryDropdownOption> _buildCategoryOptions(
    CategoriesState catState,
    String direction,
  ) {
    final filtered = catState.byDirection(direction);
    final byParent = <int?, List<FinanceCategory>>{};
    for (final cat in filtered) {
      byParent.putIfAbsent(cat.parentId, () => []).add(cat);
    }
    final result = <_CategoryDropdownOption>[];
    void visit(int? parentId, String prefix) {
      final list = byParent[parentId];
      if (list == null) return;
      for (final item in list) {
        final label = prefix.isEmpty ? item.name : '$prefix > ${item.name}';
        result.add(_CategoryDropdownOption(id: item.id, label: label));
        visit(item.id, label);
      }
    }

    visit(null, '');
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final banksState = ref.watch(banksControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final templatesState = ref.watch(templatesControllerProvider);

    final activeBanks = banksState.activeBanks;
    final banksById = {for (final b in banksState.items) b.id: b};
    final effectiveBankId =
        (_bankId != null && activeBanks.any((b) => b.id == _bankId))
        ? _bankId
        : (activeBanks.isNotEmpty ? activeBanks.first.id : null);
    final selectedBank = effectiveBankId != null
        ? banksById[effectiveBankId]
        : null;
    final currency = selectedBank?.currency ?? 'USD';

    final categoryOptions = _buildCategoryOptions(categoriesState, _direction);
    final validCategoryId = categoryOptions.any((o) => o.id == _categoryId)
        ? _categoryId
        : null;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _direction == 'income' ? l10n.txNewIncome : l10n.txNewExpense,
                style: theme.textTheme.titleLarge,
              ),
              if (templatesState.items.isNotEmpty) ...[
                const SizedBox(height: 12),
                TemplateChips(
                  templates: templatesState.items,
                  banksById: banksById,
                  selectedTemplateId: _selectedTemplateId,
                  onSelected: (tpl) =>
                      _applyTemplate(tpl, activeBanks, categoriesState),
                ),
              ],
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'expense',
                    icon: const Icon(
                      Icons.arrow_upward_rounded,
                      semanticLabel: '',
                    ),
                    label: Text(l10n.txExpense),
                  ),
                  ButtonSegment(
                    value: 'income',
                    icon: const Icon(
                      Icons.arrow_downward_rounded,
                      semanticLabel: '',
                    ),
                    label: Text(l10n.txIncome),
                  ),
                ],
                selected: {_direction},
                onSelectionChanged: _submitting
                    ? null
                    : (selection) {
                        final next = selection.first;
                        setState(() {
                          _direction = next;
                          _categoryId = null;
                          if (next == 'income') {
                            _isAntExpense = false;
                          }
                        });
                      },
              ),
              const SizedBox(height: 16),
              AmountField(
                controller: _amountCtrl,
                currency: currency,
                enabled: !_submitting,
              ),
              const SizedBox(height: 14),
              if (activeBanks.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    l10n.txNoActiveAccounts,
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                )
              else
                DropdownButtonFormField<int>(
                  key: ValueKey('bank_$effectiveBankId'),
                  initialValue: effectiveBankId,
                  decoration: InputDecoration(
                    labelText: l10n.txAccountBankLabel,
                    prefixIcon: const Icon(Icons.account_balance_outlined),
                  ),
                  items: [
                    for (final bank in activeBanks)
                      DropdownMenuItem(
                        value: bank.id,
                        child: Text(bank.displayLabel),
                      ),
                  ],
                  onChanged: _submitting
                      ? null
                      : (val) => setState(() => _bankId = val),
                  validator: (val) => val == null ? l10n.txSelectAccount : null,
                ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int?>(
                key: ValueKey('cat_${_direction}_$validCategoryId'),
                initialValue: validCategoryId,
                decoration: InputDecoration(
                  labelText: l10n.txCategoryOptional,
                  prefixIcon: const Icon(Icons.category_outlined),
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(l10n.txNoCategory),
                  ),
                  for (final opt in categoryOptions)
                    DropdownMenuItem<int?>(
                      value: opt.id,
                      child: Text(opt.label),
                    ),
                ],
                onChanged: _submitting
                    ? null
                    : (val) => setState(() => _categoryId = val),
              ),
              const SizedBox(height: 14),
              Semantics(
                button: true,
                label: '${l10n.commonDate}: ${_dateFormat.format(_date)}',
                child: InkWell(
                  onTap: _submitting ? null : _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: l10n.commonDate,
                      prefixIcon: const Icon(Icons.calendar_today_outlined),
                    ),
                    child: Text(_dateFormat.format(_date)),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descCtrl,
                enabled: !_submitting,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.commonDescription,
                  hintText: l10n.txDescriptionHint,
                  prefixIcon: const Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteCtrl,
                enabled: !_submitting,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: l10n.txNoteOptional,
                  prefixIcon: const Icon(Icons.sticky_note_2_outlined),
                ),
              ),
              if (_direction == 'expense') ...[
                const SizedBox(height: 6),
                CheckboxListTile(
                  value: _isAntExpense,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(l10n.txAntExpense),
                  subtitle: Text(l10n.txAntExpenseSubtitle),
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _isAntExpense = v ?? false),
                ),
              ],
              SwitchListTile(
                value: _saveAsTemplate,
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.txSaveAsTemplate),
                subtitle: Text(l10n.txSaveAsTemplateSubtitle),
                onChanged: _submitting
                    ? null
                    : (v) => setState(() => _saveAsTemplate = v),
              ),
              if (_saveAsTemplate) ...[
                const SizedBox(height: 8),
                TextFormField(
                  controller: _templateNameCtrl,
                  enabled: !_submitting,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l10n.txTemplateNameOptional,
                    hintText: l10n.txTemplateNameHint,
                    prefixIcon: const Icon(Icons.bookmark_add_outlined),
                  ),
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: (_submitting || activeBanks.isEmpty)
                    ? null
                    : () => _submit(activeBanks),
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(
                  _submitting ? l10n.commonSaving : l10n.txSaveTransaction,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryDropdownOption {
  final int id;
  final String label;

  const _CategoryDropdownOption({required this.id, required this.label});
}

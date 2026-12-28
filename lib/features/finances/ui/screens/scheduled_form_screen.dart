import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:arca/l10n/l10n.dart';

import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/banks_controller.dart';
import '../../state/categories_controller.dart';
import '../../state/scheduled_controller.dart';
import '../widgets/amount_field.dart';

class ScheduledFormScreen extends ConsumerStatefulWidget {
  final String kind;
  final ScheduledItemView? existing;

  const ScheduledFormScreen({super.key, required this.kind, this.existing});

  @override
  ConsumerState<ScheduledFormScreen> createState() =>
      _ScheduledFormScreenState();
}

class _ScheduledFormScreenState extends ConsumerState<ScheduledFormScreen> {
  static final DateFormat _dateFormat = DateFormat('EEE d MMM yyyy', 'es_VE');

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _dayCtrl = TextEditingController();
  final _totalCtrl = TextEditingController();
  final _cardCtrl = TextEditingController();

  late String _kind;
  late bool _isActive;
  late DateTime _startDate;
  int? _bankId;
  bool _bankResolved = false;
  int? _categoryId;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _kind = existing?.kind ?? widget.kind;
    _isActive = existing?.isActive ?? true;
    _startDate = existing?.startDate?.toLocal() ?? DateTime.now();
    _bankId = existing?.bankId;
    _bankResolved = existing != null;
    _categoryId = existing?.categoryId;

    if (existing != null) {
      _nameCtrl.text = existing.name;
      _amountCtrl.text = AmountCalculator.formatPlainDecimal(
        existing.amountCents,
      );
      if (existing.dayOfMonth != null) {
        _dayCtrl.text = existing.dayOfMonth.toString();
      }
      if (existing.totalInstallments != null) {
        _totalCtrl.text = existing.totalInstallments.toString();
      }
      _cardCtrl.text = existing.cardLast4 ?? '';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _dayCtrl.dispose();
    _totalCtrl.dispose();
    _cardCtrl.dispose();
    super.dispose();
  }

  String get _direction => _kind == 'income' ? 'income' : 'expense';

  String _title(AppLocalizations l10n) {
    if (widget.existing != null) return l10n.scheduled_editTitle;
    switch (_kind) {
      case 'income':
        return l10n.scheduled_newIncomeTitle;
      case 'installment':
        return l10n.scheduled_newInstallmentTitle;
      default:
        return l10n.scheduled_newFixedExpenseTitle;
    }
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10, 12, 31),
      locale: const Locale('es', 'VE'),
    );
    if (picked != null && mounted) {
      setState(() => _startDate = picked);
    }
  }

  List<({int id, String label})> _categoryOptions(
    CategoriesState catState,
    String direction,
  ) {
    final filtered = catState.byDirection(direction);
    final byParent = <int?, List<FinanceCategory>>{};
    for (final cat in filtered) {
      byParent.putIfAbsent(cat.parentId, () => []).add(cat);
    }
    final result = <({int id, String label})>[];
    void visit(int? parentId, String prefix) {
      final list = byParent[parentId];
      if (list == null) return;
      for (final item in list) {
        final label = prefix.isEmpty ? item.name : '$prefix > ${item.name}';
        result.add((id: item.id, label: label));
        visit(item.id, label);
      }
    }

    visit(null, '');
    return result;
  }

  Future<void> _submit({required int? effectiveBankId}) async {
    if (_submitting) return;
    final l10n = context.l10n;

    final resolvedCents = AmountField.resolveCents(_amountCtrl.text);
    if (resolvedCents != null && resolvedCents > 0) {
      final formatted = AmountCalculator.formatPlainDecimal(resolvedCents);
      if (_amountCtrl.text != formatted) {
        _amountCtrl.text = formatted;
      }
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amountCents = AmountField.resolveCents(_amountCtrl.text);
    if (amountCents == null || amountCents <= 0) {
      setState(() {
        _errorMessage = l10n.scheduled_invalidAmount;
      });
      return;
    }

    int? dayOfMonth;
    int? totalInstallments;
    if (_kind == 'installment') {
      totalInstallments = int.tryParse(_totalCtrl.text.trim());
      if (totalInstallments == null || totalInstallments <= 0) {
        setState(() {
          _errorMessage = l10n.scheduled_invalidInstallments;
        });
        return;
      }
    } else {
      dayOfMonth = int.tryParse(_dayCtrl.text.trim());
      if (dayOfMonth == null || dayOfMonth < 1 || dayOfMonth > 31) {
        setState(() {
          _errorMessage = l10n.scheduled_invalidDay;
        });
        return;
      }
    }

    final card = _cardCtrl.text.trim();
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final ctrl = ref.read(scheduledControllerProvider.notifier);
      final existing = widget.existing;
      if (existing == null) {
        await ctrl.createScheduledItem(
          kind: _kind,
          bankId: effectiveBankId,
          categoryId: _categoryId,
          name: _nameCtrl.text.trim(),
          amountCents: amountCents,
          dayOfMonth: dayOfMonth,
          totalInstallments: totalInstallments,
          startDate: _kind == 'installment' ? _startDate : null,
          cardLast4: _kind == 'installment' && card.isNotEmpty ? card : null,
          isActive: _isActive,
        );
      } else {
        await ctrl.updateScheduledItem(
          existing.id,
          kind: _kind,
          bankId: effectiveBankId,
          clearBankId: effectiveBankId == null,
          categoryId: _categoryId,
          clearCategoryId: _categoryId == null,
          name: _nameCtrl.text.trim(),
          amountCents: amountCents,
          dayOfMonth: dayOfMonth,
          clearDayOfMonth: _kind == 'installment',
          totalInstallments: totalInstallments,
          clearTotalInstallments: _kind != 'installment',
          startDate: _kind == 'installment' ? _startDate : null,
          clearStartDate: _kind != 'installment',
          cardLast4: _kind == 'installment' && card.isNotEmpty ? card : null,
          clearCardLast4: _kind != 'installment' || card.isEmpty,
          isActive: _isActive,
        );
      }

      HapticFeedback.lightImpact();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              existing == null
                  ? l10n.scheduled_created
                  : l10n.scheduled_updated,
            ),
          ),
        );
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.userMessage);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = l10n.scheduled_saveError;
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final banksState = ref.watch(banksControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final banks = banksState.items;
    final activeBanks = banksState.activeBanks;
    final banksById = {for (final bank in banks) bank.id: bank};

    final int? effectiveBankId;
    if (_bankResolved) {
      effectiveBankId = _bankId != null && banksById.containsKey(_bankId)
          ? _bankId
          : null;
    } else {
      effectiveBankId = activeBanks.isNotEmpty ? activeBanks.first.id : null;
    }
    final selectedBank = effectiveBankId != null
        ? banksById[effectiveBankId]
        : null;
    final currency = selectedBank?.currency ?? 'USD';

    final categoryOptions = _categoryOptions(categoriesState, _direction);
    final validCategoryId = categoryOptions.any((o) => o.id == _categoryId)
        ? _categoryId
        : null;

    final isInstallment = _kind == 'installment';
    final amountLabel = isInstallment
        ? l10n.scheduled_amountPerInstallment
        : l10n.commonAmount;

    return Scaffold(
      appBar: AppBar(title: Text(_title(l10n))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            TextFormField(
              key: const ValueKey('scheduled_name_field'),
              controller: _nameCtrl,
              enabled: !_submitting,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.commonName,
                hintText: l10n.scheduled_nameHint,
                prefixIcon: const Icon(Icons.label_outline),
              ),
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return l10n.scheduled_nameRequired;
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            AmountField(
              controller: _amountCtrl,
              currency: currency,
              labelText: amountLabel,
              enabled: !_submitting,
            ),
            const SizedBox(height: 14),
            if (!isInstallment) ...[
              TextFormField(
                key: const ValueKey('scheduled_day_field'),
                controller: _dayCtrl,
                enabled: !_submitting,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                decoration: InputDecoration(
                  labelText: l10n.scheduled_dayLabel,
                  hintText: '1-31',
                  helperText: l10n.scheduled_dayHelper,
                  prefixIcon: const Icon(Icons.calendar_today_outlined),
                ),
                validator: (value) {
                  final day = int.tryParse((value ?? '').trim());
                  if (day == null || day < 1 || day > 31) {
                    return l10n.scheduled_dayRangeError;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
            ] else ...[
              TextFormField(
                key: const ValueKey('scheduled_total_field'),
                controller: _totalCtrl,
                enabled: !_submitting,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: InputDecoration(
                  labelText: l10n.scheduled_totalInstallmentsLabel,
                  hintText: l10n.scheduled_totalInstallmentsHint,
                  prefixIcon: const Icon(Icons.pin_outlined),
                ),
                validator: (value) {
                  final total = int.tryParse((value ?? '').trim());
                  if (total == null || total <= 0) {
                    return l10n.scheduled_invalidInstallments;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              Semantics(
                button: true,
                label: '${l10n.commonDate}: ${_dateFormat.format(_startDate)}',
                child: InkWell(
                  onTap: _submitting ? null : _pickStartDate,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: l10n.scheduled_startDate,
                      prefixIcon: const Icon(Icons.event_outlined),
                    ),
                    child: Text(_dateFormat.format(_startDate)),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('scheduled_card_field'),
                controller: _cardCtrl,
                enabled: !_submitting,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: InputDecoration(
                  labelText: l10n.scheduled_cardLast4Label,
                  hintText: l10n.scheduled_cardLast4Hint,
                  prefixIcon: const Icon(Icons.credit_card_outlined),
                ),
              ),
              const SizedBox(height: 14),
            ],
            DropdownButtonFormField<int?>(
              key: ValueKey('scheduled_bank_$effectiveBankId'),
              initialValue: effectiveBankId,
              decoration: InputDecoration(
                labelText: l10n.scheduled_bankLabel,
                prefixIcon: const Icon(Icons.account_balance_outlined),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(l10n.scheduled_noAccount),
                ),
                for (final bank in banks)
                  DropdownMenuItem<int?>(
                    value: bank.id,
                    child: Text(
                      bank.isActive
                          ? bank.displayLabel
                          : l10n.scheduled_bankLabelInactive(bank.displayLabel),
                    ),
                  ),
              ],
              onChanged: _submitting
                  ? null
                  : (value) => setState(() {
                      _bankId = value;
                      _bankResolved = true;
                    }),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int?>(
              key: ValueKey('scheduled_category_${_kind}_$validCategoryId'),
              initialValue: validCategoryId,
              decoration: InputDecoration(
                labelText: l10n.scheduled_categoryLabel,
                prefixIcon: const Icon(Icons.category_outlined),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(l10n.scheduled_noCategory),
                ),
                for (final option in categoryOptions)
                  DropdownMenuItem<int?>(
                    value: option.id,
                    child: Text(option.label),
                  ),
              ],
              onChanged: _submitting
                  ? null
                  : (value) => setState(() => _categoryId = value),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              value: _isActive,
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.scheduled_active),
              subtitle: Text(l10n.scheduled_activeHelper),
              onChanged: _submitting
                  ? null
                  : (value) => setState(() => _isActive = value),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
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
              const SizedBox(height: 8),
            ],
            FilledButton.icon(
              onPressed: _submitting
                  ? null
                  : () => _submit(effectiveBankId: effectiveBankId),
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_submitting ? l10n.commonSaving : l10n.commonSave),
            ),
          ],
        ),
      ),
    );
  }
}

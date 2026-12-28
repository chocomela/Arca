import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../l10n/l10n.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../domain/finances_models.dart';
import '../../state/banks_controller.dart';
import '../../state/savings_controller.dart';
import '../widgets/amount_field.dart';

class SavingsGoalFormScreen extends ConsumerStatefulWidget {
  final SavingsGoalView? goal;

  const SavingsGoalFormScreen({super.key, this.goal});

  @override
  ConsumerState<SavingsGoalFormScreen> createState() =>
      _SavingsGoalFormScreenState();
}

class _SavingsGoalFormScreenState extends ConsumerState<SavingsGoalFormScreen> {
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  int _bankId = 0; // 0 = sin cuenta asociada
  DateTime? _deadline;
  bool _active = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final goal = widget.goal;
    if (goal != null) {
      _nameCtrl.text = goal.name;
      _targetCtrl.text = AmountCalculator.formatPlainDecimal(goal.targetCents);
      _notesCtrl.text = goal.notes ?? '';
      _bankId = goal.bankId ?? 0;
      _deadline = goal.deadline;
      _active = goal.isActive;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _currencyFor(BanksState banksState) {
    if (_bankId == 0) return 'USD';
    return banksState.byId(_bankId)?.currency ?? 'USD';
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final initial = _deadline ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime(2000))
          ? now
          : (initial.isAfter(DateTime(2100)) ? now : initial),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _deadline = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final targetCents = AmountCalculator.evaluateToCents(
      _targetCtrl.text.trim(),
    );
    if (targetCents == null || targetCents <= 0) {
      setState(() => _error = context.l10n.savings_invalidTargetAmount);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final ctrl = ref.read(savingsControllerProvider.notifier);
    final name = _nameCtrl.text.trim();
    final notes = _notesCtrl.text.trim();
    final bankId = _bankId == 0 ? null : _bankId;
    try {
      int resultId;
      final existing = widget.goal;
      if (existing == null) {
        resultId = await ctrl.create(
          name: name,
          notes: notes.isEmpty ? null : notes,
          targetCents: targetCents,
          bankId: bankId,
          deadline: _deadline,
        );
      } else {
        resultId = existing.id;
        await ctrl.update(
          existing.id,
          name: name,
          notes: notes.isEmpty ? null : notes,
          clearNotes: notes.isEmpty,
          targetCents: targetCents,
          bankId: bankId,
          clearBankId: bankId == null,
          deadline: _deadline,
          clearDeadline: _deadline == null,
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
        _error = context.l10n.savings_saveError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final banksState = ref.watch(banksControllerProvider);
    final banks = banksState.items;
    final hasSelectedBank =
        _bankId == 0 || banks.any((bank) => bank.id == _bankId);
    final selectedBankId = hasSelectedBank ? _bankId : 0;
    final currency = _currencyFor(banksState);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.goal == null
              ? l10n.savings_newGoalTitle
              : l10n.savings_editGoalTitle,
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
                  labelText: l10n.savings_goalNameLabel,
                  prefixIcon: const Icon(Icons.savings_outlined),
                ),
                validator: (value) {
                  if ((value?.trim() ?? '').isEmpty) {
                    return l10n.savings_goalNameRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              AmountField(
                controller: _targetCtrl,
                labelText: l10n.savings_targetAmountLabel,
                currency: currency,
                showQuickOperators: true,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                key: ValueKey('savings_goal_bank_$selectedBankId'),
                initialValue: selectedBankId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.savings_linkedAccountLabel,
                  prefixIcon: const Icon(Icons.account_balance_outlined),
                ),
                items: [
                  DropdownMenuItem<int>(
                    value: 0,
                    child: Text(l10n.savings_noLinkedAccount),
                  ),
                  for (final bank in banks)
                    DropdownMenuItem<int>(
                      value: bank.id,
                      child: Text(
                        bank.displayLabel,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _bankId = value ?? 0),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: scheme.surfaceContainerLow,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.event_outlined),
                      title: Text(l10n.savings_deadlineLabel),
                      subtitle: Text(
                        _deadline == null
                            ? l10n.savings_noDeadline
                            : _dateFormat.format(_deadline!),
                      ),
                      trailing: _deadline == null
                          ? TextButton(
                              onPressed: _saving ? null : _pickDeadline,
                              child: Text(l10n.savings_pickDate),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  onPressed: _saving ? null : _pickDeadline,
                                  child: Text(l10n.commonChange),
                                ),
                                IconButton(
                                  tooltip: l10n.savings_clearDeadline,
                                  onPressed: _saving
                                      ? null
                                      : () => setState(() => _deadline = null),
                                  icon: const Icon(
                                    Icons.close,
                                    semanticLabel: '',
                                  ),
                                ),
                              ],
                            ),
                      onTap: _saving ? null : _pickDeadline,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.commonNotes,
                  prefixIcon: const Icon(Icons.notes_outlined),
                ),
              ),
              if (widget.goal != null) ...[
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: SwitchListTile(
                    secondary: const Icon(Icons.flag_outlined),
                    title: Text(l10n.savings_goalActiveStatus),
                    subtitle: Text(l10n.savings_inactiveGoalsHint),
                    value: _active,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _active = value),
                  ),
                ),
              ],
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
}

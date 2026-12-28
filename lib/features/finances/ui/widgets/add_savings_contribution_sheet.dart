import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/savings_controller.dart';
import 'amount_field.dart';

Future<bool?> showAddSavingsContributionSheet(
  BuildContext context, {
  required SavingsGoalView goal,
  required String currency,
  String initialType = 'contribution',
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddSavingsContributionSheet(
      goal: goal,
      currency: currency,
      initialType: initialType,
    ),
  );
}

class AddSavingsContributionSheet extends ConsumerStatefulWidget {
  final SavingsGoalView goal;
  final String currency;
  final String initialType;

  const AddSavingsContributionSheet({
    super.key,
    required this.goal,
    required this.currency,
    this.initialType = 'contribution',
  });

  @override
  ConsumerState<AddSavingsContributionSheet> createState() =>
      _AddSavingsContributionSheetState();
}

class _AddSavingsContributionSheetState
    extends ConsumerState<AddSavingsContributionSheet> {
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late String _type;
  DateTime _date = DateTime.now();
  bool _saving = false;
  String? _error;

  bool get _isWithdrawal => _type == 'withdrawal';

  @override
  void initState() {
    super.initState();
    _type = widget.initialType == 'withdrawal' ? 'withdrawal' : 'contribution';
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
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
    final amount = AmountCalculator.evaluateToCents(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = l10n.savingsSheet_invalidAmount);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final ctrl = ref.read(savingsControllerProvider.notifier);
    final note = _noteCtrl.text.trim();
    try {
      await ctrl.addContribution(
        goalId: widget.goal.id,
        amountCents: _isWithdrawal ? -amount : amount,
        date: _date,
        note: note.isEmpty ? null : note,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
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
        _error = l10n.savingsSheet_saveError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _isWithdrawal
                      ? l10n.savingsSheet_newWithdrawal
                      : l10n.savingsSheet_newContribution,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.goal.name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'contribution',
                      label: Text(l10n.savingsSheet_contribution),
                      icon: const Icon(Icons.add, semanticLabel: ''),
                    ),
                    ButtonSegment(
                      value: 'withdrawal',
                      label: Text(l10n.savingsSheet_withdrawal),
                      icon: const Icon(Icons.remove, semanticLabel: ''),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: _saving
                      ? null
                      : (selection) => setState(() => _type = selection.first),
                ),
                const SizedBox(height: 14),
                AmountField(
                  controller: _amountCtrl,
                  labelText: _isWithdrawal
                      ? l10n.savingsSheet_amountWithdraw
                      : l10n.savingsSheet_amountContribution,
                  currency: widget.currency,
                  showQuickOperators: true,
                ),
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.event_outlined),
                    title: Text(l10n.commonDate),
                    subtitle: Text(_dateFormat.format(_date)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _saving ? null : _pickDate,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l10n.commonNoteOptional,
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
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(_isWithdrawal ? Icons.remove : Icons.add),
                  label: Text(
                    _saving
                        ? l10n.commonSaving
                        : (_isWithdrawal
                              ? l10n.savingsSheet_registerWithdrawal
                              : l10n.savingsSheet_registerContribution),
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

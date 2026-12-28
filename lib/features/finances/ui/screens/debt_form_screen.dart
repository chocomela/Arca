import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../domain/finances_models.dart';
import '../../state/debts_controller.dart';
import '../widgets/amount_field.dart';

class DebtFormScreen extends ConsumerStatefulWidget {
  final DebtView? debt;

  const DebtFormScreen({super.key, this.debt});

  @override
  ConsumerState<DebtFormScreen> createState() => _DebtFormScreenState();
}

class _DebtFormScreenState extends ConsumerState<DebtFormScreen> {
  static const String _currency = 'USD';
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  final _formKey = GlobalKey<FormState>();
  final _counterpartyCtrl = TextEditingController();
  final _principalCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _direction = 'i_owe';
  DateTime _date = DateTime.now();
  DateTime? _dueDate;
  bool _active = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final debt = widget.debt;
    if (debt != null) {
      _counterpartyCtrl.text = debt.counterparty;
      _principalCtrl.text = AmountCalculator.formatPlainDecimal(
        debt.principalCents,
      );
      _notesCtrl.text = debt.notes ?? '';
      _direction = debt.direction;
      _date = debt.date;
      _dueDate = debt.dueDate;
      _active = debt.isActive;
    }
  }

  @override
  void dispose() {
    _counterpartyCtrl.dispose();
    _principalCtrl.dispose();
    _notesCtrl.dispose();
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

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final initial = _dueDate ?? now;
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
      _dueDate = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final l10n = context.l10n;

    final principalCents = AmountCalculator.evaluateToCents(
      _principalCtrl.text.trim(),
    );
    if (principalCents == null || principalCents <= 0) {
      setState(() => _error = l10n.debtForm_invalidAmount);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final ctrl = ref.read(debtsControllerProvider.notifier);
    final counterparty = _counterpartyCtrl.text.trim();
    final notes = _notesCtrl.text.trim();
    try {
      int resultId;
      final existing = widget.debt;
      if (existing == null) {
        resultId = await ctrl.create(
          counterparty: counterparty,
          notes: notes.isEmpty ? null : notes,
          direction: _direction,
          principalCents: principalCents,
          date: _date,
          dueDate: _dueDate,
        );
      } else {
        resultId = existing.id;
        await ctrl.update(
          existing.id,
          counterparty: counterparty,
          notes: notes.isEmpty ? null : notes,
          clearNotes: notes.isEmpty,
          direction: _direction,
          principalCents: principalCents,
          date: _date,
          dueDate: _dueDate,
          clearDueDate: _dueDate == null,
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
        _error = l10n.debtForm_saveError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.debt == null
              ? l10n.debtForm_newTitle
              : l10n.debtForm_editTitle,
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              TextFormField(
                controller: _counterpartyCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.debtForm_counterparty,
                  hintText: l10n.debtForm_counterpartyHint,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                validator: (value) {
                  if ((value?.trim() ?? '').isEmpty) {
                    return l10n.debtForm_counterpartyRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'owed_to_me',
                    label: Text(l10n.debts_owedToMe),
                    icon: const Icon(Icons.call_received, semanticLabel: ''),
                  ),
                  ButtonSegment(
                    value: 'i_owe',
                    label: Text(l10n.debts_iOwe),
                    icon: const Icon(Icons.call_made, semanticLabel: ''),
                  ),
                ],
                selected: {_direction},
                onSelectionChanged: _saving
                    ? null
                    : (selection) =>
                          setState(() => _direction = selection.first),
              ),
              const SizedBox(height: 12),
              AmountField(
                controller: _principalCtrl,
                labelText: l10n.debtForm_principalLabel,
                currency: _currency,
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
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: _saving ? null : _pickDate,
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: scheme.surfaceContainerLow,
                child: ListTile(
                  leading: const Icon(Icons.event_busy_outlined),
                  title: Text(l10n.debtForm_dueDateLabel),
                  subtitle: Text(
                    _dueDate == null
                        ? l10n.debtForm_noDueDate
                        : _dateFormat.format(_dueDate!),
                  ),
                  trailing: _dueDate == null
                      ? TextButton(
                          onPressed: _saving ? null : _pickDueDate,
                          child: Text(l10n.debtForm_pickDate),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: _saving ? null : _pickDueDate,
                              child: Text(l10n.commonChange),
                            ),
                            IconButton(
                              tooltip: l10n.debtForm_removeDueDate,
                              onPressed: _saving
                                  ? null
                                  : () => setState(() => _dueDate = null),
                              icon: const Icon(Icons.close, semanticLabel: ''),
                            ),
                          ],
                        ),
                  onTap: _saving ? null : _pickDueDate,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.debtForm_notesOptional,
                  prefixIcon: const Icon(Icons.notes_outlined),
                ),
              ),
              if (widget.debt != null) ...[
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: SwitchListTile(
                    secondary: const Icon(Icons.flag_outlined),
                    title: Text(l10n.debtForm_active),
                    subtitle: Text(l10n.debtForm_activeHelper),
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

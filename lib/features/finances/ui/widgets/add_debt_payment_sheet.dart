import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../state/debts_controller.dart';
import 'amount_field.dart';

Future<bool?> showAddDebtPaymentSheet(
  BuildContext context, {
  required DebtView debt,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddDebtPaymentSheet(debt: debt),
  );
}

class AddDebtPaymentSheet extends ConsumerStatefulWidget {
  final DebtView debt;

  const AddDebtPaymentSheet({super.key, required this.debt});

  @override
  ConsumerState<AddDebtPaymentSheet> createState() =>
      _AddDebtPaymentSheetState();
}

class _AddDebtPaymentSheetState extends ConsumerState<AddDebtPaymentSheet> {
  static const String _currency = 'USD';
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  DateTime _date = DateTime.now();
  int _transactionId = 0; // 0 = sin movimiento vinculado
  List<FinanceTransaction> _transactions = const [];
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTransactions());
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTransactions() async {
    final repo = ref.read(financesRepositoryProvider);
    if (repo == null) return;
    try {
      final direction = widget.debt.direction == 'i_owe' ? 'expense' : 'income';
      final items = await repo.listTransactions(
        filters: TransactionFilters(direction: direction),
        limit: 30,
      );
      if (!mounted) return;
      setState(() => _transactions = items);
    } catch (_) {
      // El vínculo con un movimiento es opcional; si falla no bloquea el pago.
    }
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
      setState(() => _error = l10n.debtPayment_invalidAmount);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final ctrl = ref.read(debtsControllerProvider.notifier);
    final note = _noteCtrl.text.trim();
    try {
      await ctrl.addPayment(
        debtId: widget.debt.id,
        amountCents: amount,
        date: _date,
        note: note.isEmpty ? null : note,
        transactionId: _transactionId == 0 ? null : _transactionId,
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
        _error = l10n.debtPayment_saveError;
      });
    }
  }

  String _transactionLabel(FinanceTransaction tx, AppLocalizations l10n) {
    final label = tx.description?.trim().isNotEmpty == true
        ? tx.description!.trim()
        : (tx.isIncome ? l10n.txIncome : l10n.txExpense);
    return '${_dateFormat.format(tx.date)} · $label · '
        '${MoneyFormatter.formatCents(tx.amountCents, currency: _currency)}';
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
                  l10n.debtPayment_newTitle,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.debt.counterparty,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                AmountField(
                  controller: _amountCtrl,
                  labelText: l10n.debtPayment_amountLabel,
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
                if (_transactions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _transactionId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.debtPayment_linkLabel,
                      prefixIcon: const Icon(Icons.link_outlined),
                    ),
                    items: [
                      DropdownMenuItem<int>(
                        value: 0,
                        child: Text(l10n.debtPayment_noLink),
                      ),
                      for (final tx in _transactions)
                        DropdownMenuItem<int>(
                          value: tx.id,
                          child: Text(
                            _transactionLabel(tx, l10n),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) =>
                              setState(() => _transactionId = value ?? 0),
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
                const SizedBox(height: 18),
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
                    _saving ? l10n.commonSaving : l10n.debtPayment_saveButton,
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

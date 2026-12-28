import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../../l10n/l10n.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../state/purchases_controller.dart';

class PurchaseDetailScreen extends ConsumerStatefulWidget {
  final int purchaseId;

  const PurchaseDetailScreen({super.key, required this.purchaseId});

  @override
  ConsumerState<PurchaseDetailScreen> createState() =>
      _PurchaseDetailScreenState();
}

class _PurchaseDetailScreenState extends ConsumerState<PurchaseDetailScreen> {
  PurchaseView? _purchase;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final l10n = context.l10n;
    final repo = ref.read(financesRepositoryProvider);
    if (repo == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = l10n.purchases_errorLocked;
      });
      return;
    }
    try {
      final purchase = await repo.getPurchase(widget.purchaseId);
      if (!mounted) return;
      setState(() {
        _purchase = purchase;
        _loading = false;
        _error = purchase == null ? l10n.purchases_notFound : null;
      });
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.userMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = l10n.purchases_loadFailed;
      });
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _togglePaid(PurchaseView purchase) async {
    if (_busy) return;
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      final ctrl = ref.read(purchasesControllerProvider.notifier);
      if (purchase.isPaid) {
        await ctrl.markUnpaid(purchase.id);
        if (!mounted) return;
        _showSnack(l10n.purchases_markedUnpaid);
      } else {
        await ctrl.markPaid(purchase.id);
        if (!mounted) return;
        _showSnack('Marcada como pagada (solo informativo)');
      }
      await _load();
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePurchase(PurchaseView purchase) async {
    if (_busy) return;
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.purchases_deleteTitle),
        content: Text(l10n.purchases_deleteMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.purchases_deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(purchasesControllerProvider.notifier)
          .deletePurchase(purchase.id);
      if (!mounted) return;
      navigator.pop(true);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.purchases_deleted)));
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showSnack(e.userMessage);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showSnack(l10n.purchases_deleteFailed);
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
    final purchase = _purchase;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.purchases_detailTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : purchase == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error ?? l10n.purchases_notFound),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                purchase.supplierName ??
                                    l10n.purchases_noSupplier,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: purchase.isPaid
                                    ? scheme.primaryContainer
                                    : scheme.error,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                purchase.isPaid
                                    ? l10n.purchases_statusPaid
                                    : l10n.purchases_statusPending,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: purchase.isPaid
                                      ? scheme.onPrimaryContainer
                                      : scheme.onError,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(
                          label: l10n.commonDate,
                          value: _formatDate(purchase.date),
                        ),
                        _InfoRow(
                          label: l10n.purchases_bank,
                          value: purchase.bankName,
                        ),
                        if (purchase.isPaid && purchase.paidDate != null)
                          _InfoRow(
                            label: l10n.purchases_paidDate,
                            value: _formatDate(purchase.paidDate!),
                          ),
                        if (!purchase.isPaid) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: scheme.onSecondaryContainer,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Pendiente de pago (informativo). El egreso ya está registrado.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _togglePaid(purchase),
                          icon: Icon(
                            purchase.isPaid
                                ? Icons.schedule_outlined
                                : Icons.check_circle_outline,
                          ),
                          label: Text(
                            purchase.isPaid
                                ? l10n.purchases_markUnpaid
                                : l10n.purchases_markPaid,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.purchases_products,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Column(
                    children: [
                      for (var i = 0; i < purchase.lines.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      purchase.lines[i].productName,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${purchase.lines[i].quantity} × '
                                      '${MoneyFormatter.formatCents(purchase.lines[i].unitCostCents, currency: purchase.bankCurrency)}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '-${MoneyFormatter.formatCents(purchase.lines[i].lineTotalCents, currency: purchase.bankCurrency)}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _TotalRow(
                          label: l10n.purchases_subtotal,
                          value: MoneyFormatter.formatCents(
                            purchase.subtotalCents,
                            currency: purchase.bankCurrency,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _TotalRow(
                          label: l10n.purchases_tax,
                          value: MoneyFormatter.formatCents(
                            purchase.taxCents,
                            currency: purchase.bankCurrency,
                          ),
                        ),
                        const Divider(height: 18),
                        _TotalRow(
                          label: l10n.commonTotal,
                          value:
                              '-${MoneyFormatter.formatCents(purchase.totalCents, currency: purchase.bankCurrency)}',
                          bold: true,
                        ),
                      ],
                    ),
                  ),
                ),
                if (purchase.notes != null &&
                    purchase.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(l10n.commonNotes, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 0,
                    color: scheme.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(purchase.notes!),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _deletePurchase(purchase),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.error,
                    side: BorderSide(color: scheme.error),
                  ),
                  icon: const Icon(Icons.delete_outline, semanticLabel: ''),
                  label: Text(l10n.purchases_deleteTitle),
                ),
              ],
            ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _TotalRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = bold
        ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodyMedium;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(value, style: style),
      ],
    );
  }
}

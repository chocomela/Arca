import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/currency/currency.dart';
import '../../../../core/formatters/money_formatter.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/widgets/app_card.dart';
import '../../../../core/theme/widgets/app_logo.dart';
import '../../../../core/theme/widgets/section_header.dart';
import '../../../../core/notifications/notification_service.dart';
import '../../../profiles/profile_controller.dart';
import '../../data/finances_repository.dart';
import '../../state/alerts_controller.dart';
import '../../state/banks_controller.dart';
import '../../state/categories_controller.dart';
import '../../state/charts_controller.dart';
import '../../state/currency_controller.dart';
import '../../state/inventory_controller.dart';
import '../../state/products_controller.dart';
import '../../state/scheduled_controller.dart';
import '../../state/templates_controller.dart';
import '../../state/transactions_controller.dart';
import '../widgets/amount_field.dart';
import '../widgets/category_visuals.dart';
import 'business_reports_screen.dart';
import 'customers_screen.dart';
import 'debts_screen.dart';
import 'lan_receive_screen.dart';
import 'lan_send_screen.dart';
import 'purchases_screen.dart';
import 'sales_screen.dart';
import 'savings_goals_screen.dart';
import 'scheduled_screen.dart';
import 'shipments_screen.dart';
import 'suppliers_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _categoryDirection = 'expense';
  int? _editingBudgetCategoryId;
  final _inlineBudgetCtrl = TextEditingController();
  bool _syncBusy = false;
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  bool _biometricBusy = false;
  int? _biometricProfileIdChecked;

  Future<void> _refreshBiometricStatus() async {
    final profileId = ref.read(profileControllerProvider).unlockedProfileId;
    final ctrl = ref.read(profileControllerProvider.notifier);
    final supported = await ctrl.isBiometricAvailable();
    final enabled = profileId == null
        ? false
        : await ctrl.hasBiometricEnabled(profileId);
    if (!mounted) return;
    setState(() {
      _biometricAvailable = supported;
      _biometricEnabled = enabled;
    });
  }

  Future<void> _toggleBiometric(bool value) async {
    if (_biometricBusy) return;
    setState(() => _biometricBusy = true);
    final ctrl = ref.read(profileControllerProvider.notifier);
    try {
      if (value) {
        await ctrl.enableBiometric();
        if (!mounted) return;
        _showSnack(L10n.current.settings_desbloqueoBiometricoActivado);
      } else {
        await ctrl.disableBiometric();
        if (!mounted) return;
        _showSnack(L10n.current.settings_desbloqueoBiometricoDesactivado);
      }
      await _refreshBiometricStatus();
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
      await _refreshBiometricStatus();
    } finally {
      if (mounted) setState(() => _biometricBusy = false);
    }
  }

  @override
  void dispose() {
    _inlineBudgetCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirmDelete({
    required String title,
    required String body,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(L10n.current.settings_cancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(L10n.current.settings_eliminar),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  // ---------------------------------------------------------------------------
  // DATOS Y SINCRONIZACIÓN (.finanzas)
  // ---------------------------------------------------------------------------

  String _safeFileSegment(String value) {
    final cleaned = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'perfil' : cleaned;
  }

  Future<void> _refreshAfterImport() async {
    final refreshers = <Future<void> Function()>[
      () => ref.read(banksControllerProvider.notifier).refresh(),
      () => ref.read(categoriesControllerProvider.notifier).refresh(),
      () => ref.read(transactionsControllerProvider.notifier).refresh(),
      () => ref
          .read(transactionsControllerProvider.notifier)
          .refreshHomeSummary(),
      () => ref.read(templatesControllerProvider.notifier).refresh(),
      () => ref.read(scheduledControllerProvider.notifier).refresh(),
      () => ref.read(chartsControllerProvider.notifier).refresh(),
      () => ref.read(alertsProvider.notifier).refresh(),
      () => ref.read(productsControllerProvider.notifier).refresh(),
      () => ref.read(inventoryControllerProvider.notifier).refresh(),
    ];
    for (final refresh in refreshers) {
      try {
        await refresh();
      } catch (_) {
        // Un controlador puede no estar montado; continuamos con los demás.
      }
    }
  }

  Future<void> _exportData() async {
    if (_syncBusy) return;
    setState(() => _syncBusy = true);
    try {
      final repo = ref.read(financesRepositoryProvider);
      if (repo == null) {
        throw ProfileException(
          L10n.current.settings_debesDesbloquearUnPerfilParaExportarTusDatos,
        );
      }
      final bytes = await repo.exportToEncryptedBytes();
      final profile = ref.read(profileControllerProvider).activeProfile;
      final safeName = _safeFileSegment(profile?.name ?? 'perfil');
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final fileName = 'finanzas_${safeName}_$stamp.finanzas';

      Directory? downloads;
      try {
        downloads = await getDownloadsDirectory();
      } catch (_) {
        downloads = null;
      }

      if (downloads != null) {
        final file = File(
          '${downloads.path}${Platform.pathSeparator}$fileName',
        );
        await file.writeAsBytes(bytes, flush: true);
        _showSnack(L10n.current.settings_exportedAt(file.path));
      } else {
        final xFile = XFile.fromData(
          bytes,
          name: fileName,
          mimeType: 'application/octet-stream',
        );
        await Share.shareXFiles(
          [xFile],
          subject: L10n.current.settings_copiaDeSeguridadArca,
          text: L10n.current.settings_backupShareText(fileName),
        );
        _showSnack(L10n.current.settings_archivoFinanzasListoParaCompartir);
      }
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    } catch (_) {
      _showSnack(L10n.current.settings_noSePudoExportarElArchivoFinanzas);
    } finally {
      if (mounted) {
        setState(() => _syncBusy = false);
      }
    }
  }

  Future<void> _importData() async {
    if (_syncBusy) return;
    setState(() => _syncBusy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(withData: true);
      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.single;
      Uint8List? bytes = file.bytes;
      if (bytes == null && file.path != null) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (bytes == null) {
        _showSnack(L10n.current.settings_noSePudoLeerElArchivoSeleccionado);
        return;
      }
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(L10n.current.settings_importarFinanzas),
          content: Text(L10n.current.settings_importMergeConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(L10n.current.settings_cancelar),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(L10n.current.settings_importar),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      final repo = ref.read(financesRepositoryProvider);
      if (repo == null) {
        throw ProfileException(
          L10n.current.settings_debesDesbloquearUnPerfilParaImportarDatos,
        );
      }
      final report = await repo.importFromEncryptedBytes(bytes);
      await _refreshAfterImport();
      if (!mounted) return;

      final summary = L10n.current.settings_importSummary(
        report.inserted,
        report.updated,
        report.skipped,
      );
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(L10n.current.settings_importacionCompletada),
          content: Text(
            report.errors.isEmpty
                ? summary
                : L10n.current.settings_importWarnings(
                    summary,
                    report.errors.take(5).join('\n'),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(L10n.current.settings_aceptar),
            ),
          ],
        ),
      );
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    } catch (_) {
      _showSnack(L10n.current.settings_noSePudoImportarElArchivoFinanzas);
    } finally {
      if (mounted) {
        setState(() => _syncBusy = false);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // EXCEL / CSV
  // ---------------------------------------------------------------------------

  Future<void> _shareBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String subject,
    required String text,
  }) async {
    final xFile = XFile.fromData(bytes, name: fileName, mimeType: mimeType);
    await Share.shareXFiles([xFile], subject: subject, text: text);
  }

  Future<void> _exportExcel() async {
    if (_syncBusy) return;
    setState(() => _syncBusy = true);
    try {
      final repo = ref.read(financesRepositoryProvider);
      if (repo == null) {
        throw ProfileException(
          L10n.current.settings_debesDesbloquearUnPerfilParaExportarTusDatos,
        );
      }
      final bytes = await repo.exportToExcelBytes();
      final profile = ref.read(profileControllerProvider).activeProfile;
      final safeName = _safeFileSegment(profile?.name ?? 'perfil');
      final stamp = DateFormat('yyyyMMdd').format(DateTime.now());
      final fileName = 'finanzas_${safeName}_$stamp.xlsx';
      await _shareBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        subject: L10n.current.settings_finanzasEnExcel,
        text: L10n.current.settings_excelShareText(fileName),
      );
      _showSnack(L10n.current.settings_archivoExcelListoParaCompartir);
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    } catch (_) {
      _showSnack(L10n.current.settings_noSePudoCompartirElArchivoExcel);
    } finally {
      if (mounted) {
        setState(() => _syncBusy = false);
      }
    }
  }

  Future<void> _exportCsv() async {
    if (_syncBusy) return;
    setState(() => _syncBusy = true);
    try {
      final repo = ref.read(financesRepositoryProvider);
      if (repo == null) {
        throw ProfileException(
          L10n.current.settings_debesDesbloquearUnPerfilParaExportarTusDatos,
        );
      }
      final csv = await repo.exportTransactionsToCsv();
      final bytes = Uint8List.fromList(utf8.encode(csv));
      final profile = ref.read(profileControllerProvider).activeProfile;
      final safeName = _safeFileSegment(profile?.name ?? 'perfil');
      final stamp = DateFormat('yyyyMMdd').format(DateTime.now());
      final fileName = 'finanzas_${safeName}_$stamp.csv';
      await _shareBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: 'text/csv',
        subject: L10n.current.settings_movimientosEnCsv,
        text: L10n.current.settings_csvShareText(fileName),
      );
      _showSnack(L10n.current.settings_archivoCsvListoParaCompartir);
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    } catch (_) {
      _showSnack(L10n.current.settings_noSePudoCompartirElArchivoCsv);
    } finally {
      if (mounted) {
        setState(() => _syncBusy = false);
      }
    }
  }

  Future<void> _importCsv() async {
    if (_syncBusy) return;
    setState(() => _syncBusy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        withData: true,
        type: FileType.custom,
        allowedExtensions: const ['csv'],
      );
      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.single;
      Uint8List? bytes = file.bytes;
      if (bytes == null && file.path != null) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (bytes == null) {
        _showSnack(L10n.current.settings_noSePudoLeerElArchivoSeleccionado);
        return;
      }
      final csvText = utf8.decode(bytes, allowMalformed: true);

      final repo = ref.read(financesRepositoryProvider);
      if (repo == null) {
        throw ProfileException(
          L10n.current.settings_debesDesbloquearUnPerfilParaImportarDatos,
        );
      }
      final banks = await repo.listBanks(activeOnly: true);
      if (banks.isEmpty) {
        _showSnack(
          L10n.current.settings_creaAlMenosUnaCuentaActivaAntesDeImportarUnCsv,
        );
        return;
      }
      if (!mounted) return;

      final selectedBankId = await showDialog<int>(
        context: context,
        builder: (ctx) => _CsvBankPickerDialog(banks: banks),
      );
      if (selectedBankId == null || !mounted) return;

      // QA-1 I4: parsear/validar el CSV antes de importar y pedir confirmación
      // explícita indicando cuántas filas se crearán (la importación no es
      // idempotente: reimportar duplica movimientos).
      final rowCount = await repo.countCsvImportRows(csvText);
      if (!mounted) return;
      if (rowCount == 0) {
        _showSnack(L10n.current.settings_csvSinFilas);
        return;
      }
      final selectedBank = banks.firstWhere(
        (b) => b.id == selectedBankId,
        orElse: () => banks.first,
      );
      var skipDuplicates = true;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text(L10n.current.settings_importarCsv),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L10n.current.settings_importarCsvConfirmacion(
                    rowCount,
                    selectedBank.name,
                  ),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: skipDuplicates,
                  title: const Text('Omitir duplicados'),
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (v) =>
                      setDialogState(() => skipDuplicates = v ?? true),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(L10n.current.settings_cancelar),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(L10n.current.settings_importar),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) return;

      final report = await repo.importTransactionsFromCsv(
        csvText,
        bankId: selectedBankId,
        skipDuplicates: skipDuplicates,
      );
      await _refreshAfterImport();
      if (!mounted) return;

      final summary =
          '${report.inserted} nuevas, '
          '${report.duplicateSkipped} duplicadas omitidas, '
          '${report.errors.length} errores';
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(L10n.current.settings_importacionCsvCompletada),
          content: Text(
            report.errors.isEmpty
                ? summary
                : L10n.current.settings_importWarnings(
                    summary,
                    report.errors.take(8).join('\n'),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(L10n.current.settings_aceptar),
            ),
          ],
        ),
      );
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    } catch (_) {
      _showSnack(L10n.current.settings_noSePudoImportarElArchivoCsv);
    } finally {
      if (mounted) {
        setState(() => _syncBusy = false);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // BANCOS CRUD
  // ---------------------------------------------------------------------------

  Future<void> _showBankDialog({BankAccount? existing}) async {
    final result = await showDialog<_BankFormResult>(
      context: context,
      builder: (_) => _BankFormDialog(existing: existing),
    );
    if (result == null) return;

    try {
      final ctrl = ref.read(banksControllerProvider.notifier);
      if (existing == null) {
        await ctrl.createBank(
          name: result.name,
          currency: result.currency,
          initialBalanceCents: result.initialBalanceCents,
          isActive: result.isActive,
        );
        HapticFeedback.lightImpact();
        _showSnack(L10n.current.settings_cuentaCreada);
      } else {
        await ctrl.updateBank(
          id: existing.id,
          name: result.name,
          currency: result.currency,
          initialBalanceCents: result.initialBalanceCents,
          isActive: result.isActive,
        );
        _showSnack(L10n.current.settings_cuentaActualizada);
      }
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _showReconcileDialog(BankAccount bank) async {
    final ctrl = TextEditingController(
      text: AmountCalculator.formatPlainDecimal(bank.currentBalanceCents),
    );
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L10n.current.settings_reconciliarCuenta),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              L10n.current.settings_reconcileMessage(
                bank.name,
                MoneyFormatter.formatCents(
                  bank.currentBalanceCents,
                  currency: bank.currency,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(
                labelText: L10n.current.settings_saldoReal,
                hintText: L10n.current.settings_ej15000,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(L10n.current.settings_cancelar),
          ),
          FilledButton(
            onPressed: () {
              final cents = MoneyFormatter.parseToCents(ctrl.text);
              if (cents == null) return;
              Navigator.of(ctx).pop(cents);
            },
            child: Text(L10n.current.settings_reconciliar),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null) return;

    final previousReconciliationDate = bank.lastReconciliationDate;
    final previousReconciliationBalanceCents =
        bank.lastReconciliationBalanceCents;
    try {
      final report = await ref
          .read(banksControllerProvider.notifier)
          .reconcileBank(bankId: bank.id, realBalanceCents: result);
      HapticFeedback.lightImpact();
      if (!mounted) return;
      if (report.adjustmentCents == 0) {
        _showSnack(L10n.current.settings_reconciliacionSinAjuste);
        return;
      }
      final sign = report.adjustmentCents > 0 ? '+' : '-';
      final formatted = MoneyFormatter.formatCents(
        report.adjustmentCents.abs(),
        currency: bank.currency,
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              L10n.current.settings_reconciliacionConAjuste('$sign$formatted'),
            ),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: L10n.current.commonUndo,
              onPressed: () async {
                try {
                  await ref
                      .read(banksControllerProvider.notifier)
                      .undoReconciliation(
                        bankId: bank.id,
                        transactionId: report.transactionId,
                        previousReconciliationDate: previousReconciliationDate,
                        previousReconciliationBalanceCents:
                            previousReconciliationBalanceCents,
                      );
                } on ProfileException catch (e) {
                  _showSnack(e.userMessage);
                }
              },
            ),
          ),
        );
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _showManualRateDialog(String currencyCode) async {
    final currencyState = ref.read(currencyControllerProvider);
    final existingRate = currencyState.rateFor(currencyCode);
    final isEur = currencyCode == 'EUR';
    final ctrl = TextEditingController(
      text: existingRate != null && existingRate != 1.0
          ? (isEur
                ? existingRate.toStringAsFixed(4)
                : existingRate.toStringAsFixed(2))
          : '',
    );
    final result = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L10n.current.settings_manualRateTitle(currencyCode)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(L10n.current.settings_manualRatePrompt(currencyCode)),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: L10n.current.settings_unidadesPor1Usd,
                hintText: isEur
                    ? L10n.current.settings_ej092
                    : L10n.current.settings_ej3650,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(L10n.current.settings_cancelar),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(
                ctrl.text.trim().replaceAll(',', '.'),
              );
              if (parsed == null || parsed <= 0) return;
              Navigator.of(ctx).pop(parsed);
            },
            child: Text(L10n.current.settings_guardar),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null) return;

    try {
      await ref
          .read(currencyControllerProvider.notifier)
          .saveManualRate(currency: currencyCode, rateToBase: result);
      _showSnack(L10n.current.settings_manualRateSaved(currencyCode));
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _changePreferredCurrency(Currency? currency) async {
    if (currency == null) return;
    try {
      await ref
          .read(currencyControllerProvider.notifier)
          .setPreferredCurrency(currency);
      _showSnack(
        L10n.current.settings_preferredCurrencyChanged(currency.displayName),
      );
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _refreshRates() async {
    final ok = await ref
        .read(currencyControllerProvider.notifier)
        .refreshRates();
    if (!mounted) return;
    if (ok) {
      _showSnack(L10n.current.settings_tasasActualizadas);
    } else {
      final error = ref.read(currencyControllerProvider).errorMessage;
      _showSnack(error ?? L10n.current.settings_noSePudieronActualizarLasTasas);
    }
  }

  Future<void> _deleteBank(BankAccount bank) async {
    final confirmed = await _confirmDelete(
      title: L10n.current.settings_deleteBankTitle(bank.name),
      body: L10n
          .current
          .settings_losMovimientosHistoricosSeConservaranSinCuentaAs,
    );
    if (!confirmed) return;
    try {
      await ref.read(banksControllerProvider.notifier).deleteBank(bank.id);
      HapticFeedback.mediumImpact();
      _showSnack(L10n.current.settings_cuentaEliminada);
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  // ---------------------------------------------------------------------------
  // CATEGORÍAS CRUD (ÁRBOL PADRE / HIJO)
  // ---------------------------------------------------------------------------

  Future<void> _showCategoryDialog({
    FinanceCategory? existing,
    int? initialParentId,
    String? initialDirection,
  }) async {
    final catState = ref.read(categoriesControllerProvider);
    final result = await showDialog<_CategoryFormResult>(
      context: context,
      builder: (_) => _CategoryFormDialog(
        categoriesState: catState,
        existing: existing,
        initialParentId: initialParentId,
        initialDirection: initialDirection ?? _categoryDirection,
      ),
    );
    if (result == null) return;

    try {
      final ctrl = ref.read(categoriesControllerProvider.notifier);
      if (existing == null) {
        await ctrl.createCategory(
          name: result.name,
          direction: result.direction,
          parentId: result.parentId,
          monthlyBudgetCents: result.monthlyBudgetCents,
          colorHex: result.colorHex,
          iconName: result.iconName,
        );
        HapticFeedback.lightImpact();
        _showSnack(L10n.current.settings_categoriaCreada);
      } else {
        await ctrl.updateCategory(
          id: existing.id,
          name: result.name,
          parentId: result.parentId,
          clearParentId: result.parentId == null,
          monthlyBudgetCents: result.monthlyBudgetCents,
          clearMonthlyBudget: result.monthlyBudgetCents == null,
          colorHex: result.colorHex,
          iconName: result.iconName,
        );
        _showSnack(L10n.current.settings_categoriaActualizada);
      }
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _deleteCategory(FinanceCategory cat) async {
    final confirmed = await _confirmDelete(
      title: L10n.current.settings_deleteCategoryTitle(cat.name),
      body: L10n
          .current
          .settings_lasSubcategoriasPasaranASerPrincipalesYLosMovimi,
    );
    if (!confirmed) return;
    try {
      await ref
          .read(categoriesControllerProvider.notifier)
          .deleteCategory(cat.id);
      HapticFeedback.mediumImpact();
      _showSnack(L10n.current.settings_categoriaEliminada);
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  // ---------------------------------------------------------------------------
  // PLANTILLAS CRUD
  // ---------------------------------------------------------------------------

  Future<void> _showTemplateDialog({TransactionTemplate? existing}) async {
    final banks = ref.read(banksControllerProvider).activeBanks;
    final catState = ref.read(categoriesControllerProvider);
    final result = await showDialog<_TemplateFormResult>(
      context: context,
      builder: (_) => _TemplateFormDialog(
        activeBanks: banks,
        categoriesState: catState,
        existing: existing,
      ),
    );
    if (result == null) return;

    try {
      final ctrl = ref.read(templatesControllerProvider.notifier);
      if (existing == null) {
        await ctrl.createTemplate(
          name: result.name,
          direction: result.direction,
          bankId: result.bankId,
          categoryId: result.categoryId,
          amountCents: result.amountCents,
          description: result.description,
          note: result.note,
          isAntExpense: result.isAntExpense,
        );
        HapticFeedback.lightImpact();
        _showSnack(L10n.current.settings_plantillaCreada);
      } else {
        await ctrl.updateTemplate(
          id: existing.id,
          name: result.name,
          direction: result.direction,
          bankId: result.bankId,
          clearBankId: result.bankId == null,
          categoryId: result.categoryId,
          clearCategoryId: result.categoryId == null,
          amountCents: result.amountCents,
          clearAmountCents: result.amountCents == null,
          description: result.description,
          clearDescription: result.description.trim().isEmpty,
          note: result.note,
          clearNote: result.note.trim().isEmpty,
          isAntExpense: result.isAntExpense,
        );
        _showSnack(L10n.current.settings_plantillaActualizada);
      }
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _deleteTemplate(TransactionTemplate tpl) async {
    final confirmed = await _confirmDelete(
      title: L10n.current.settings_deleteTemplateTitle(tpl.name),
      body:
          L10n.current.settings_estaAccionNoEliminaLosMovimientosYaRegistrados,
    );
    if (!confirmed) return;
    try {
      await ref
          .read(templatesControllerProvider.notifier)
          .deleteTemplate(tpl.id);
      HapticFeedback.mediumImpact();
      _showSnack(L10n.current.settings_plantillaEliminada);
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  // ---------------------------------------------------------------------------
  // PRESUPUESTO INLINE
  // ---------------------------------------------------------------------------

  void _startInlineBudgetEdit(FinanceCategory cat) {
    setState(() {
      _editingBudgetCategoryId = cat.id;
      _inlineBudgetCtrl.text = cat.monthlyBudgetCents != null
          ? AmountCalculator.formatPlainDecimal(cat.monthlyBudgetCents!)
          : '';
    });
  }

  Future<void> _saveInlineBudget(FinanceCategory cat) async {
    final text = _inlineBudgetCtrl.text.trim();
    int? cents;
    if (text.isNotEmpty) {
      cents = AmountField.resolveCents(text);
      if (cents == null || cents <= 0) {
        _showSnack(
          L10n.current.settings_ingresaUnPresupuestoValidoMayorQueCero,
        );
        return;
      }
    }

    try {
      await ref
          .read(categoriesControllerProvider.notifier)
          .setCategoryBudget(categoryId: cat.id, monthlyBudgetCents: cents);
      HapticFeedback.lightImpact();
      if (!mounted) return;
      setState(() => _editingBudgetCategoryId = null);
      _showSnack(
        cents == null
            ? L10n.current.settings_budgetRemoved(cat.name)
            : L10n.current.settings_budgetUpdated(cat.name),
      );
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _clearInlineBudget(FinanceCategory cat) async {
    try {
      await ref
          .read(categoriesControllerProvider.notifier)
          .setCategoryBudget(categoryId: cat.id, monthlyBudgetCents: null);
      if (!mounted) return;
      setState(() => _editingBudgetCategoryId = null);
      _showSnack(L10n.current.settings_budgetRemoved(cat.name));
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  // ---------------------------------------------------------------------------
  // ALERTAS Y NOTIFICACIONES
  // ---------------------------------------------------------------------------

  Future<void> _toggleSmartAlerts(bool value) async {
    final repo = ref.read(financesRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.setSmartAlertsEnabled(value);
      await ref.read(profileControllerProvider.notifier).refreshProfiles();
      ref.invalidate(alertsProvider);
      if (!mounted) return;
      _showSnack(
        value
            ? L10n.current.settings_alertasInteligentesActivadas
            : L10n.current.settings_alertasInteligentesDesactivadas,
      );
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  Future<void> _toggleNotifications(bool value) async {
    final profileId = ref.read(profileControllerProvider).unlockedProfileId;
    if (profileId == null) return;
    try {
      final applied = await ref
          .read(notificationsEnabledProvider.notifier)
          .setEnabled(value, profileId: profileId);
      if (!mounted) return;
      if (value && !applied) {
        _showSnack(
          L10n
              .current
              .settings_noSeConcedioElPermisoDeNotificacionesActivaloEnL,
        );
      } else {
        _showSnack(
          applied
              ? L10n.current.settings_notificacionesDeVencimientoActivadas
              : L10n.current.settings_notificacionesDeVencimientoDesactivadas,
        );
      }
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    } catch (_) {
      _showSnack(
        L10n.current.settings_noSePudoActualizarLaPreferenciaDeNotificaciones,
      );
    }
  }

  Future<void> _showBusinessInfoDialog({
    String? businessName,
    String? taxId,
  }) async {
    final nameCtrl = TextEditingController(text: businessName ?? '');
    final taxCtrl = TextEditingController(text: taxId ?? '');
    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(L10n.current.settings_datosDelNegocio),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: L10n.current.settings_nombreComercial,
                  helperText: L10n.current.commonOptional,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: taxCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'RIF/NIT',
                  helperText: L10n.current.commonOptional,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(L10n.current.settings_cancelar),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(L10n.current.settings_guardar),
            ),
          ],
        ),
      );
      if (result != true || !mounted) return;
      await ref
          .read(profileControllerProvider.notifier)
          .updateBusinessInfo(businessName: nameCtrl.text, taxId: taxCtrl.text);
      if (!mounted) return;
      _showSnack(L10n.current.settings_datosDelNegocioActualizados);
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    } finally {
      nameCtrl.dispose();
      taxCtrl.dispose();
    }
  }

  Future<void> _showRecoveryCode() async {
    try {
      final code = await ref
          .read(profileControllerProvider.notifier)
          .viewRecoveryCode();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(L10n.current.settings_codigoDeRecuperacion),
          content: SelectableText(
            code,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code));
                Navigator.of(ctx).pop();
                _showSnack(L10n.current.settings_codigoCopiadoAlPortapapeles);
              },
              child: Text(L10n.current.settings_copiar),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(L10n.current.settings_cerrar),
            ),
          ],
        ),
      );
    } on ProfileException catch (e) {
      _showSnack(e.userMessage);
    }
  }

  List<({FinanceCategory category, int depth})> _buildCategoryTree(
    CategoriesState catState,
    String direction,
  ) {
    final source = catState.byDirection(direction);
    final byParent = <int?, List<FinanceCategory>>{};
    for (final cat in source) {
      byParent.putIfAbsent(cat.parentId, () => []).add(cat);
    }
    final result = <({FinanceCategory category, int depth})>[];
    void visit(int? parentId, int depth) {
      final children = byParent[parentId];
      if (children == null) return;
      for (final cat in children) {
        result.add((category: cat, depth: depth));
        visit(cat.id, depth + 1);
      }
    }

    visit(null, 0);
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(profileControllerProvider);
    final banksState = ref.watch(banksControllerProvider);
    final categoriesState = ref.watch(categoriesControllerProvider);
    final templatesState = ref.watch(templatesControllerProvider);
    final currencyState = ref.watch(currencyControllerProvider);
    final notificationsEnabled =
        ref.watch(notificationsEnabledProvider).valueOrNull ?? true;

    final activeProfile = profileState.activeProfile;
    final isBusiness = activeProfile?.profileType == 'business';
    if (activeProfile?.id != _biometricProfileIdChecked) {
      _biometricProfileIdChecked = activeProfile?.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshBiometricStatus();
      });
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final categoryTree = _buildCategoryTree(
      categoriesState,
      _categoryDirection,
    );
    final expenseTree = _buildCategoryTree(categoriesState, 'expense');
    final banksById = {for (final b in banksState.items) b.id: b};

    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.current.settings_ajustes),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const ScheduledScreen()),
            ),
            icon: const Icon(
              Icons.event_repeat_outlined,
              size: 18,
              semanticLabel: '',
            ),
            label: Text(L10n.current.settings_programados),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // 1. Perfil activo y bloqueo
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: scheme.primaryContainer,
                        foregroundColor: scheme.onPrimaryContainer,
                        child: Text(
                          (activeProfile?.name.trim().isNotEmpty ?? false)
                              ? activeProfile!.name.trim()[0].toUpperCase()
                              : 'P',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeProfile?.name ??
                                  L10n.current.settings_perfilActivo,
                              style: theme.textTheme.titleMedium,
                            ),
                            Text(
                              L10n.current.settings_sesionDesbloqueada,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showRecoveryCode,
                          icon: const Icon(
                            Icons.key_outlined,
                            semanticLabel: '',
                          ),
                          label: Text(L10n.current.settings_verRecuperacion),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => ref
                              .read(profileControllerProvider.notifier)
                              .lock(),
                          icon: const Icon(
                            Icons.lock_outline,
                            semanticLabel: '',
                          ),
                          label: Text(L10n.current.settings_bloquearPerfil),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          if (isBusiness) ...[
            Text(
              L10n.current.settings_negocio,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              color: scheme.surfaceContainerLow,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.storefront_outlined),
                    title: Text(L10n.current.settings_tipoEmpresa),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: Text(L10n.current.settings_datosDelNegocio),
                    subtitle: Text(
                      [
                        if ((activeProfile?.businessName ?? '')
                            .trim()
                            .isNotEmpty)
                          activeProfile!.businessName!.trim(),
                        if ((activeProfile?.taxId ?? '').trim().isNotEmpty)
                          L10n.current.settings_taxIdValue(
                            activeProfile!.taxId!.trim(),
                          ),
                        if ((activeProfile?.businessName ?? '')
                                .trim()
                                .isEmpty &&
                            (activeProfile?.taxId ?? '').trim().isEmpty)
                          L10n.current.settings_sinNombreComercialNiRifNit,
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showBusinessInfoDialog(
                      businessName: activeProfile?.businessName,
                      taxId: activeProfile?.taxId,
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.people_outline),
                    title: Text(L10n.current.customers_title),
                    subtitle: Text(
                      L10n.current.settings_gestionaLosClientesDeTuNegocio,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => const CustomersScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.point_of_sale_outlined),
                    title: Text(L10n.current.sales_title),
                    subtitle: Text(
                      L10n.current.settings_registraVentasYConsultaTuHistorial,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(builder: (_) => const SalesScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: Text(L10n.current.suppliers_title),
                    subtitle: Text(
                      L10n.current.settings_gestionaLosProveedoresDeTuNegocio,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => const SuppliersScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.shopping_cart_outlined),
                    title: Text(L10n.current.purchases_title),
                    subtitle: Text(
                      L10n.current.settings_registraComprasYConsultaTuHistorial,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => const PurchasesScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: Text(L10n.current.settings_envios),
                    subtitle: Text(
                      L10n.current.settings_gestionaEnviosYSuEstadoDeEntrega,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => const ShipmentsScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.bar_chart_outlined),
                    title: Text(L10n.current.settings_reportesDeNegocio),
                    subtitle: Text(
                      L10n
                          .current
                          .settings_utilidadProductosTopMargenesYClientes,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => const BusinessReportsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // 2. Cuentas / Bancos (CRUD)
          _SectionHeader(
            title: L10n.current.settings_cuentasYBancos,
            actionLabel: L10n.current.settings_agregar,
            onAction: () => _showBankDialog(),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: banksState.items.isEmpty
                ? ListTile(
                    title: Text(L10n.current.settings_sinCuentasRegistradas),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < banksState.items.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: scheme.secondaryContainer,
                            foregroundColor: scheme.onSecondaryContainer,
                            child: Text(banksState.items[i].currency),
                          ),
                          title: Text(banksState.items[i].name),
                          subtitle: Text(
                            [
                              L10n.current.settings_bankBalance(
                                MoneyFormatter.formatCents(
                                  banksState.items[i].currentBalanceCents,
                                  currency: banksState.items[i].currency,
                                ),
                              ),
                              if (!banksState.items[i].isActive)
                                L10n.current.settings_inactiva,
                              if (banksState.items[i].lastReconciliationDate !=
                                  null)
                                L10n.current.settings_conciliada(
                                  DateFormat('dd/MM/yyyy').format(
                                    banksState.items[i].lastReconciliationDate!,
                                  ),
                                ),
                            ].join(' · '),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip:
                                    L10n.current.settings_reconciliarCuenta,
                                onPressed: () =>
                                    _showReconcileDialog(banksState.items[i]),
                                icon: const Icon(
                                  Icons.balance_outlined,
                                  semanticLabel: '',
                                ),
                              ),
                              IconButton(
                                tooltip: L10n.current.settings_editarCuenta,
                                onPressed: () => _showBankDialog(
                                  existing: banksState.items[i],
                                ),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  semanticLabel: '',
                                ),
                              ),
                              IconButton(
                                tooltip: L10n.current.settings_eliminarCuenta,
                                onPressed: () =>
                                    _deleteBank(banksState.items[i]),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  semanticLabel: '',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 20),

          // 3. Categorías (CRUD árbol padre/hijo)
          _SectionHeader(
            title: L10n.current.settings_categorias,
            actionLabel: L10n.current.settings_agregar,
            onAction: () => _showCategoryDialog(),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'expense',
                label: Text(L10n.current.settings_gastos),
              ),
              ButtonSegment(
                value: 'income',
                label: Text(L10n.current.settings_ingresos),
              ),
            ],
            selected: {_categoryDirection},
            onSelectionChanged: (sel) =>
                setState(() => _categoryDirection = sel.first),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: categoryTree.isEmpty
                ? ListTile(
                    title: Text(
                      L10n.current.settings_sinCategoriasEnEstaSeccion,
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < categoryTree.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _CategoryTreeTile(
                          category: categoryTree[i].category,
                          depth: categoryTree[i].depth,
                          onAddSubcategory: categoryTree[i].depth == 0
                              ? () => _showCategoryDialog(
                                  initialParentId: categoryTree[i].category.id,
                                  initialDirection:
                                      categoryTree[i].category.direction,
                                )
                              : null,
                          onEdit: () => _showCategoryDialog(
                            existing: categoryTree[i].category,
                          ),
                          onDelete: () =>
                              _deleteCategory(categoryTree[i].category),
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 20),

          // 4. Plantillas (CRUD)
          _SectionHeader(
            title: L10n.current.settings_plantillas,
            actionLabel: L10n.current.settings_agregar,
            onAction: () => _showTemplateDialog(),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: templatesState.items.isEmpty
                ? ListTile(
                    title: Text(L10n.current.settings_sinPlantillasGuardadas),
                    subtitle: Text(
                      L10n
                          .current
                          .settings_creaPlantillasAquiOAlRegistrarUnMovimiento,
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < templatesState.items.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        Builder(
                          builder: (context) {
                            final tpl = templatesState.items[i];
                            final bank = tpl.bankId != null
                                ? banksById[tpl.bankId!]
                                : null;
                            final currency = bank?.currency ?? 'USD';
                            final amountText = tpl.amountCents != null
                                ? MoneyFormatter.formatCents(
                                    tpl.amountCents!,
                                    currency: currency,
                                  )
                                : L10n.current.settings_montoLibre;
                            return ListTile(
                              leading: Icon(
                                tpl.direction == 'income'
                                    ? Icons.arrow_downward_rounded
                                    : Icons.bolt_outlined,
                                color: tpl.direction == 'income'
                                    ? scheme.primary
                                    : scheme.tertiary,
                              ),
                              title: Text(tpl.name),
                              subtitle: Text(
                                L10n.current.settings_templateUsage(
                                  amountText,
                                  tpl.usageCount,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip:
                                        L10n.current.settings_editarPlantilla,
                                    onPressed: () =>
                                        _showTemplateDialog(existing: tpl),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      semanticLabel: '',
                                    ),
                                  ),
                                  IconButton(
                                    tooltip:
                                        L10n.current.settings_eliminarPlantilla,
                                    onPressed: () => _deleteTemplate(tpl),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      semanticLabel: '',
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 20),

          // 5. Presupuestos por categoría (edit inline)
          Text(
            L10n.current.settings_presupuestosMensuales,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: expenseTree.isEmpty
                ? ListTile(
                    title: Text(L10n.current.settings_sinCategoriasDeGasto),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < expenseTree.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _InlineBudgetTile(
                          category: expenseTree[i].category,
                          depth: expenseTree[i].depth,
                          isEditing:
                              _editingBudgetCategoryId ==
                              expenseTree[i].category.id,
                          controller: _inlineBudgetCtrl,
                          onStartEdit: () =>
                              _startInlineBudgetEdit(expenseTree[i].category),
                          onSave: () =>
                              _saveInlineBudget(expenseTree[i].category),
                          onClearBudget: () =>
                              _clearInlineBudget(expenseTree[i].category),
                          onCancel: () =>
                              setState(() => _editingBudgetCategoryId = null),
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 20),

          // 6. Alertas y notificaciones
          Text(
            L10n.current.settings_alertasYNotificaciones,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: Text(L10n.current.settings_alertasInteligentes),
                  subtitle: Text(
                    L10n
                        .current
                        .settings_avisosDeAumentoDeGastoYPresupuestosExcedidos,
                  ),
                  value: activeProfile?.smartAlertsEnabled ?? true,
                  onChanged: _toggleSmartAlerts,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.event_note_outlined),
                  title: Text(
                    L10n.current.settings_notificacionesDeVencimiento,
                  ),
                  subtitle: Text(
                    L10n.current.settings_recordatoriosElDiaProgramadoALas900,
                  ),
                  value: notificationsEnabled,
                  onChanged: _toggleNotifications,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 6.1 Seguridad / biometría
          Text(
            L10n.current.settings_seguridad,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: SwitchListTile(
              secondary: const Icon(Icons.fingerprint),
              title: Text(L10n.current.settings_desbloqueoBiometrico),
              subtitle: Text(
                !_biometricAvailable
                    ? L10n.current.settings_noDisponibleEnEsteDispositivo
                    : (_biometricEnabled
                          ? L10n
                                .current
                                .settings_usaTuHuellaOFaceIdParaDesbloquear
                          : L10n
                                .current
                                .settings_desbloqueaTuPerfilConHuellaOFaceId),
              ),
              value: _biometricEnabled,
              onChanged: (!_biometricAvailable || _biometricBusy)
                  ? null
                  : _toggleBiometric,
            ),
          ),
          const SizedBox(height: 20),

          // 7. Moneda preferida y tasas de cambio (BCV)
          Text(
            L10n.current.settings_monedaYTasas,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.currency_exchange),
                  title: Text(L10n.current.settings_monedaPreferida),
                  subtitle: Text(
                    L10n.current.settings_currencySubtitle(
                      currencyState.preferredCurrency.displayName,
                      currencyState.preferredCurrency.code,
                    ),
                  ),
                  trailing: DropdownButton<Currency>(
                    value: currencyState.preferredCurrency,
                    underline: const SizedBox.shrink(),
                    onChanged: _changePreferredCurrency,
                    items: [
                      for (final currency in Currency.values)
                        DropdownMenuItem(
                          value: currency,
                          child: Text(
                            L10n.current.settings_currencyOption(
                              currency.code,
                              currency.symbol,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                _RateTile(
                  currencyCode: 'VES',
                  label: L10n.current.settings_bolivarVes,
                  state: currencyState,
                  onEditManual: () => _showManualRateDialog('VES'),
                ),
                const Divider(height: 1),
                _RateTile(
                  currencyCode: 'EUR',
                  label: L10n.current.settings_euroEur,
                  state: currencyState,
                  onEditManual: () => _showManualRateDialog('EUR'),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          currencyState.errorMessage ??
                              (currencyState.lastUpdatedAt != null
                                  ? L10n.current.settings_rateUpdatedAt(
                                      DateFormat('dd/MM/yyyy HH:mm')
                                          .format(currencyState.lastUpdatedAt!),
                                    )
                                  : L10n.current.settings_tasasDelBcv1UsdTasa),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: currencyState.errorMessage != null
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: currencyState.refreshing
                            ? null
                            : _refreshRates,
                        icon: currencyState.refreshing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh, size: 18),
                        label: Text(L10n.current.settings_actualizarBcv),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 8. Datos y sincronización (.finanzas)
          Text(
            L10n.current.settings_datosYSincronizacion,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.file_upload_outlined),
                  title: Text(L10n.current.settings_exportarFinanzas),
                  subtitle: Text(
                    L10n
                        .current
                        .settings_copiaCifradaDeTodasTusCuentasCategoriasYMovimien,
                  ),
                  trailing: _syncBusy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: _syncBusy ? null : _exportData,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.file_download_outlined),
                  title: Text(L10n.current.settings_importarFinanzas),
                  subtitle: Text(
                    L10n
                        .current
                        .settings_fusionaLosDatosDelArchivoConLosActualesPorUuid,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _syncBusy ? null : _importData,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.send_to_mobile_outlined),
                  title: Text(L10n.current.settings_enviarPorLan),
                  subtitle: Text(
                    L10n
                        .current
                        .settings_transfiereTusDatosAOtroDispositivoEnLaMismaWifi,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _syncBusy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const LanSendScreen(),
                          ),
                        ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.qr_code_2_outlined),
                  title: Text(L10n.current.settings_recibirPorLan),
                  subtitle: Text(
                    L10n
                        .current
                        .settings_muestraUnCodigoQrParaRecibirDatosDeOtroDispositi,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _syncBusy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const LanReceiveScreen(),
                          ),
                        ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.table_chart_outlined),
                  title: Text(L10n.current.settings_exportarExcelXlsx),
                  subtitle: Text(
                    L10n
                        .current
                        .settings_movimientosResumenPorBancoPorCategoriaYMensual,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _syncBusy ? null : _exportExcel,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(L10n.current.settings_exportarCsv),
                  subtitle: Text(
                    L10n
                        .current
                        .settings_listaDeMovimientosCompatibleConHojasDeCalculo,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _syncBusy ? null : _exportCsv,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.file_download_outlined),
                  title: Text(L10n.current.settings_importarCsv),
                  subtitle: Text(
                    L10n
                        .current
                        .settings_creaMovimientosDesdeUnCsvEnLaCuentaQueElijas,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _syncBusy ? null : _importCsv,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Ahorro: metas
          Text(
            L10n.current.settings_ahorro,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: ListTile(
              leading: const Icon(Icons.savings_outlined),
              title: Text(L10n.current.settings_metasDeAhorro),
              subtitle: Text(
                L10n.current.settings_ahorraParaTusObjetivosYSigueTuAvance,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const SavingsGoalsScreen()),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Deudas y préstamos
          Text(
            L10n.current.settings_deudas,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: ListTile(
              leading: const Icon(Icons.handshake_outlined),
              title: Text(L10n.current.settings_deudasYPrestamos),
              subtitle: Text(
                L10n.current.settings_controlaLoQueTeDebenYLoQueDebes,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const DebtsScreen()),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(title: context.l10n.appTitle),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Row(
              children: [
                const AppLogo(size: 48),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.appTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'v1.0.0',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CsvBankPickerDialog extends StatefulWidget {
  final List<BankAccount> banks;

  const _CsvBankPickerDialog({required this.banks});

  @override
  State<_CsvBankPickerDialog> createState() => _CsvBankPickerDialogState();
}

class _CsvBankPickerDialogState extends State<_CsvBankPickerDialog> {
  int? _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.banks.length == 1 ? widget.banks.first.id : null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(L10n.current.settings_importarCsv),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(L10n.current.settings_csvBankPickerMessage),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: _selectedId,
            decoration: InputDecoration(
              labelText: L10n.current.settings_cuentaDestino,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (final bank in widget.banks)
                DropdownMenuItem<int>(
                  value: bank.id,
                  child: Text(bank.displayLabel),
                ),
            ],
            onChanged: (value) => setState(() => _selectedId = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(L10n.current.settings_cancelar),
        ),
        FilledButton(
          onPressed: _selectedId == null
              ? null
              : () => Navigator.of(context).pop(_selectedId),
          child: Text(L10n.current.settings_importar),
        ),
      ],
    );
  }
}

class _RateTile extends StatelessWidget {
  final String currencyCode;
  final String label;
  final CurrencyState state;
  final VoidCallback onEditManual;

  const _RateTile({
    required this.currencyCode,
    required this.label,
    required this.state,
    required this.onEditManual,
  });

  String _formatRate(double rate) {
    final digits = currencyCode == 'EUR' ? 4 : 2;
    return NumberFormat.decimalPatternDigits(
      locale: MoneyFormatter.locale,
      decimalDigits: digits,
    ).format(rate);
  }

  String _sourceLabel(String? source) {
    switch (source) {
      case 'dolarapi':
        return 'DolarAPI';
      case 'pydolarve':
        return 'PyDolarVE';
      case 'manual':
        return L10n.current.settings_manual;
      default:
        return source ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final row = state.rates[currencyCode];
    final rate = row?.rateToBase;
    final hasValidRate = rate != null && rate.isFinite && rate > 0;
    final subtitle = !hasValidRate
        ? L10n.current.settings_sinTasaConfigurada
        : row != null
        ? L10n.current.settings_rateLineWithSource(
            _formatRate(rate),
            currencyCode,
            _sourceLabel(row.source),
          )
        : L10n.current.settings_rateLine(_formatRate(rate), currencyCode);
    return ListTile(
      leading: const Icon(Icons.sync_alt),
      title: Text(label),
      subtitle: hasValidRate
          ? Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          : Tooltip(
              message: L10n.current.home_sinTasaTooltip,
              child: Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
      trailing: IconButton(
        tooltip: L10n.current.settings_editManualRateTitle(currencyCode),
        onPressed: onEditManual,
        icon: const Icon(Icons.edit_outlined, size: 20, semanticLabel: ''),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(width: 8),
        FilledButton.tonalIcon(
          onPressed: onAction,
          icon: const Icon(Icons.add, size: 18, semanticLabel: ''),
          label: Text(actionLabel),
        ),
      ],
    );
  }
}

class _CategoryTreeTile extends StatelessWidget {
  final FinanceCategory category;
  final int depth;
  final VoidCallback? onAddSubcategory;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CategoryTreeTile({
    required this.category,
    required this.depth,
    this.onAddSubcategory,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color =
        CategoryVisuals.colorFromHex(category.colorHex) ?? scheme.primary;
    final icon = CategoryVisuals.iconFor(
      category.iconName,
      direction: category.direction,
    );

    return ListTile(
      contentPadding: EdgeInsets.only(left: 16.0 + depth * 22.0, right: 8),
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (depth > 0)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(
                Icons.subdirectory_arrow_right,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ),
          CircleAvatar(
            radius: 16,
            backgroundColor: color.withValues(alpha: 0.15),
            foregroundColor: color,
            child: Icon(icon, size: 18),
          ),
        ],
      ),
      title: Text(category.name),
      subtitle: category.monthlyBudgetCents != null
          ? Text(
              L10n.current.settings_categoryBudgetValue(
                MoneyFormatter.formatCents(category.monthlyBudgetCents!),
              ),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onAddSubcategory != null)
            IconButton(
              tooltip: L10n.current.settings_agregarSubcategoria,
              onPressed: onAddSubcategory,
              icon: const Icon(
                Icons.create_new_folder_outlined,
                size: 20,
                semanticLabel: '',
              ),
            ),
          IconButton(
            tooltip: L10n.current.settings_editarCategoria,
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 20, semanticLabel: ''),
          ),
          IconButton(
            tooltip: L10n.current.settings_eliminarCategoria,
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, size: 20, semanticLabel: ''),
          ),
        ],
      ),
    );
  }
}

class _InlineBudgetTile extends StatelessWidget {
  final FinanceCategory category;
  final int depth;
  final bool isEditing;
  final TextEditingController controller;
  final VoidCallback onStartEdit;
  final VoidCallback onSave;
  final VoidCallback onClearBudget;
  final VoidCallback onCancel;

  const _InlineBudgetTile({
    required this.category,
    required this.depth,
    required this.isEditing,
    required this.controller,
    required this.onStartEdit,
    required this.onSave,
    required this.onClearBudget,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = CategoryVisuals.iconFor(
      category.iconName,
      direction: category.direction,
    );

    if (isEditing) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16.0 + depth * 18.0, 8, 12, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [AmountCalculatorFormatter()],
                onSubmitted: (_) => onSave(),
                decoration: InputDecoration(
                  isDense: true,
                  labelText: L10n.current.settings_budgetDialogTitle(
                    category.name,
                  ),
                  hintText: L10n.current.settings_ej15000,
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: L10n.current.settings_guardarPresupuesto,
              onPressed: onSave,
              icon: Icon(
                Icons.check_circle,
                color: scheme.primary,
                semanticLabel: '',
              ),
            ),
            if (category.monthlyBudgetCents != null)
              IconButton(
                tooltip: L10n.current.settings_quitarPresupuesto,
                onPressed: onClearBudget,
                icon: Icon(
                  Icons.delete_outline,
                  color: scheme.error,
                  semanticLabel: '',
                ),
              ),
            IconButton(
              tooltip: L10n.current.settings_cancelar,
              onPressed: onCancel,
              icon: const Icon(Icons.close, semanticLabel: ''),
            ),
          ],
        ),
      );
    }

    return ListTile(
      contentPadding: EdgeInsets.only(left: 16.0 + depth * 18.0, right: 12),
      leading: Icon(icon, size: 20),
      title: Text(category.name),
      trailing: TextButton.icon(
        onPressed: onStartEdit,
        icon: const Icon(Icons.edit_outlined, size: 16, semanticLabel: ''),
        label: Text(
          category.monthlyBudgetCents != null
              ? MoneyFormatter.formatCents(category.monthlyBudgetCents!)
              : L10n.current.settings_definir,
        ),
      ),
      onTap: onStartEdit,
    );
  }
}

class _BankFormResult {
  final String name;
  final String currency;
  final int initialBalanceCents;
  final bool isActive;

  const _BankFormResult({
    required this.name,
    required this.currency,
    required this.initialBalanceCents,
    required this.isActive,
  });
}

class _BankFormDialog extends StatefulWidget {
  final BankAccount? existing;

  const _BankFormDialog({this.existing});

  @override
  State<_BankFormDialog> createState() => _BankFormDialogState();
}

class _BankFormDialogState extends State<_BankFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _balanceCtrl;
  late String _currency;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _balanceCtrl = TextEditingController(
      text: widget.existing != null
          ? AmountCalculator.formatPlainDecimal(
              widget.existing!.initialBalanceCents,
            )
          : '0.00',
    );
    _currency = widget.existing?.currency ?? 'USD';
    _isActive = widget.existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? L10n.current.settings_nuevaCuenta
            : L10n.current.settings_editarCuenta,
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: L10n.current.settings_nombre,
                  hintText: L10n.current.settings_ejEfectivoBanescoMercantil,
                ),
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? L10n.current.settings_ingresaUnNombre
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('bank_currency_$_currency'),
                initialValue: _currency,
                decoration: InputDecoration(
                  labelText: L10n.current.settings_moneda,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'USD',
                    child: Text(L10n.current.settings_usdOption),
                  ),
                  DropdownMenuItem(
                    value: 'VES',
                    child: Text(L10n.current.settings_vesBs),
                  ),
                  DropdownMenuItem(
                    value: 'EUR',
                    child: Text(L10n.current.settings_eur),
                  ),
                  DropdownMenuItem(
                    value: 'COP',
                    child: Text(L10n.current.settings_copOption),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _currency = v);
                },
              ),
              const SizedBox(height: 12),
              AmountField(
                controller: _balanceCtrl,
                currency: _currency,
                labelText: L10n.current.settings_saldoInicial,
                allowZero: true,
                showQuickOperators: false,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(L10n.current.settings_cuentaActiva),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(L10n.current.settings_cancelar),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.of(context).pop(
              _BankFormResult(
                name: _nameCtrl.text,
                currency: _currency,
                initialBalanceCents:
                    AmountField.resolveCents(_balanceCtrl.text) ?? 0,
                isActive: _isActive,
              ),
            );
          },
          child: Text(L10n.current.settings_guardar),
        ),
      ],
    );
  }
}

class _CategoryFormResult {
  final String name;
  final String direction;
  final int? parentId;
  final int? monthlyBudgetCents;
  final String colorHex;
  final String iconName;

  const _CategoryFormResult({
    required this.name,
    required this.direction,
    this.parentId,
    this.monthlyBudgetCents,
    required this.colorHex,
    required this.iconName,
  });
}

class _CategoryFormDialog extends StatefulWidget {
  final CategoriesState categoriesState;
  final FinanceCategory? existing;
  final int? initialParentId;
  final String initialDirection;

  const _CategoryFormDialog({
    required this.categoriesState,
    this.existing,
    this.initialParentId,
    required this.initialDirection,
  });

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _budgetCtrl;
  late String _direction;
  int? _parentId;
  late String _iconName;
  late String _colorHex;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _budgetCtrl = TextEditingController(
      text: widget.existing?.monthlyBudgetCents != null
          ? AmountCalculator.formatPlainDecimal(
              widget.existing!.monthlyBudgetCents!,
            )
          : '',
    );
    _direction = widget.existing?.direction ?? widget.initialDirection;
    _parentId = widget.existing?.parentId ?? widget.initialParentId;
    _iconName =
        widget.existing?.iconName ??
        (_direction == 'income' ? 'payments' : 'category');
    _colorHex = widget.existing?.colorHex ?? CategoryVisuals.colorPalette.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _budgetCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final validParents = widget.categoriesState
        .roots(direction: _direction)
        .where((c) => c.id != widget.existing?.id)
        .toList();
    final effectiveParentId = validParents.any((c) => c.id == _parentId)
        ? _parentId
        : null;

    return AlertDialog(
      title: Text(
        widget.existing == null
            ? (widget.initialParentId != null
                  ? L10n.current.settings_nuevaSubcategoria
                  : L10n.current.settings_nuevaCategoria)
            : L10n.current.settings_editarCategoria,
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: L10n.current.settings_nombre,
                  hintText: L10n.current.settings_ejRestaurantes,
                ),
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? L10n.current.settings_ingresaUnNombre
                    : null,
              ),
              const SizedBox(height: 12),
              if (widget.existing == null &&
                  widget.initialParentId == null) ...[
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'expense',
                      label: Text(L10n.current.txExpense),
                    ),
                    ButtonSegment(
                      value: 'income',
                      label: Text(L10n.current.txIncome),
                    ),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (sel) {
                    setState(() {
                      _direction = sel.first;
                      _parentId = null;
                    });
                  },
                ),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<int?>(
                key: ValueKey('cat_parent_${_direction}_$effectiveParentId'),
                initialValue: effectiveParentId,
                decoration: InputDecoration(
                  labelText: L10n.current.settings_categoriaPadreOpcional,
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(
                      L10n.current.settings_ningunaCategoriaPrincipal,
                    ),
                  ),
                  for (final p in validParents)
                    DropdownMenuItem<int?>(value: p.id, child: Text(p.name)),
                ],
                onChanged: (v) => setState(() => _parentId = v),
              ),
              if (_direction == 'expense') ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _budgetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: L10n.current.settings_presupuestoMensualOpcional,
                    hintText: L10n.current.settings_ej20000,
                  ),
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final cents = AmountField.resolveCents(text);
                    if (cents == null || cents <= 0) {
                      return L10n
                          .current
                          .settings_ingresaUnMontoValidoMayorACero;
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 12),
              Text(
                L10n.current.settings_icono,
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final entry in CategoryVisuals.icons.entries)
                    ChoiceChip(
                      label: Icon(entry.value, size: 18),
                      selected: _iconName == entry.key,
                      onSelected: (_) => setState(() => _iconName = entry.key),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                L10n.current.settings_color,
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hex in CategoryVisuals.colorPalette)
                    Semantics(
                      button: true,
                      label: '${L10n.current.a11y_color_option} $hex',
                      child: GestureDetector(
                        onTap: () => setState(() => _colorHex = hex),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: CategoryVisuals.colorFromHex(hex),
                            shape: BoxShape.circle,
                            border: _colorHex == hex
                                ? Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                    width: 2.5,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(L10n.current.settings_cancelar),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final budgetText = _budgetCtrl.text.trim();
            final budgetCents = budgetText.isEmpty
                ? null
                : AmountField.resolveCents(budgetText);
            Navigator.of(context).pop(
              _CategoryFormResult(
                name: _nameCtrl.text,
                direction: _direction,
                parentId: effectiveParentId,
                monthlyBudgetCents: budgetCents,
                colorHex: _colorHex,
                iconName: _iconName,
              ),
            );
          },
          child: Text(L10n.current.settings_guardar),
        ),
      ],
    );
  }
}

class _TemplateFormResult {
  final String name;
  final String direction;
  final int? bankId;
  final int? categoryId;
  final int? amountCents;
  final String description;
  final String note;
  final bool isAntExpense;

  const _TemplateFormResult({
    required this.name,
    required this.direction,
    this.bankId,
    this.categoryId,
    this.amountCents,
    required this.description,
    required this.note,
    required this.isAntExpense,
  });
}

class _TemplateFormDialog extends StatefulWidget {
  final List<BankAccount> activeBanks;
  final CategoriesState categoriesState;
  final TransactionTemplate? existing;

  const _TemplateFormDialog({
    required this.activeBanks,
    required this.categoriesState,
    this.existing,
  });

  @override
  State<_TemplateFormDialog> createState() => _TemplateFormDialogState();
}

class _TemplateFormDialogState extends State<_TemplateFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _noteCtrl;
  late String _direction;
  int? _bankId;
  int? _categoryId;
  late bool _isAnt;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _amountCtrl = TextEditingController(
      text: widget.existing?.amountCents != null
          ? AmountCalculator.formatPlainDecimal(widget.existing!.amountCents!)
          : '',
    );
    _descCtrl = TextEditingController(text: widget.existing?.description ?? '');
    _noteCtrl = TextEditingController(text: widget.existing?.note ?? '');
    _direction = widget.existing?.direction ?? 'expense';
    _bankId =
        widget.existing?.bankId ??
        (widget.activeBanks.isNotEmpty ? widget.activeBanks.first.id : null);
    _categoryId = widget.existing?.categoryId;
    _isAnt = widget.existing?.isAntExpense ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dirCats = widget.categoriesState.byDirection(_direction);
    final validCatId = dirCats.any((c) => c.id == _categoryId)
        ? _categoryId
        : null;
    final validBankId = widget.activeBanks.any((b) => b.id == _bankId)
        ? _bankId
        : null;

    return AlertDialog(
      title: Text(
        widget.existing == null
            ? L10n.current.settings_nuevaPlantilla
            : L10n.current.settings_editarPlantilla,
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: L10n.current.settings_nombreDeLaPlantilla,
                  hintText: L10n.current.settings_ejCafePasaje,
                ),
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? L10n.current.settings_ingresaUnNombre
                    : null,
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'expense',
                    label: Text(L10n.current.txExpense),
                  ),
                  ButtonSegment(
                    value: 'income',
                    label: Text(L10n.current.txIncome),
                  ),
                ],
                selected: {_direction},
                onSelectionChanged: (sel) {
                  setState(() {
                    _direction = sel.first;
                    _categoryId = null;
                    if (_direction == 'income') _isAnt = false;
                  });
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: L10n.current.settings_montoSugeridoOpcional,
                  hintText: L10n.current.settings_ej350,
                ),
                validator: (v) {
                  final text = v?.trim() ?? '';
                  if (text.isEmpty) return null;
                  final cents = AmountField.resolveCents(text);
                  if (cents == null || cents <= 0) {
                    return L10n.current.settings_ingresaUnMontoValidoMayorACero;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                key: ValueKey('tpl_bank_$validBankId'),
                initialValue: validBankId,
                decoration: InputDecoration(
                  labelText: L10n.current.settings_cuentaOpcional,
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(L10n.current.settings_sinCuentaFija),
                  ),
                  for (final b in widget.activeBanks)
                    DropdownMenuItem<int?>(
                      value: b.id,
                      child: Text(b.displayLabel),
                    ),
                ],
                onChanged: (v) => setState(() => _bankId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                key: ValueKey('tpl_cat_${_direction}_$validCatId'),
                initialValue: validCatId,
                decoration: InputDecoration(
                  labelText: L10n.current.settings_categoriaOpcional,
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(L10n.current.settings_sinCategoria),
                  ),
                  for (final c in dirCats)
                    DropdownMenuItem<int?>(
                      value: c.id,
                      child: Text(widget.categoriesState.fullName(c.id)),
                    ),
                ],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText:
                      L10n.current.settings_descripcionPrellenadaOpcional,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: L10n.current.settings_notaOpcional,
                ),
              ),
              if (_direction == 'expense')
                CheckboxListTile(
                  value: _isAnt,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(L10n.current.settings_gastoHormiga),
                  onChanged: (v) => setState(() => _isAnt = v ?? false),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(L10n.current.settings_cancelar),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final amountText = _amountCtrl.text.trim();
            final amountCents = amountText.isEmpty
                ? null
                : AmountField.resolveCents(amountText);
            Navigator.of(context).pop(
              _TemplateFormResult(
                name: _nameCtrl.text,
                direction: _direction,
                bankId: validBankId,
                categoryId: validCatId,
                amountCents: amountCents,
                description: _descCtrl.text,
                note: _noteCtrl.text,
                isAntExpense: _isAnt,
              ),
            );
          },
          child: Text(L10n.current.settings_guardar),
        ),
      ],
    );
  }
}

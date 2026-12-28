import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_zxing/scanner.dart';

import '../../../../core/sync/sync_payload.dart';
import '../../state/sync_controller.dart';

/// Pantalla para enviar los datos del perfil actual a otro dispositivo en la
/// misma red WiFi/LAN, escaneando el QR del receptor o tecleando sus datos.
class LanSendScreen extends ConsumerStatefulWidget {
  const LanSendScreen({super.key});

  @override
  ConsumerState<LanSendScreen> createState() => _LanSendScreenState();
}

class _LanSendScreenState extends ConsumerState<LanSendScreen> {
  final _hostCtrl = TextEditingController();
  final _portCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(syncControllerProvider.notifier).clearError();
      }
    });
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanQr() async {
    final result = await Navigator.of(context).push<LanQrPayload>(
      MaterialPageRoute(builder: (_) => const _QrScannerScreen()),
    );
    if (result == null || !mounted) return;
    setState(() {
      _hostCtrl.text = result.host;
      _portCtrl.text = result.port.toString();
      _tokenCtrl.text = result.token;
    });
    ref.read(syncControllerProvider.notifier).clearError();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.lan_qrRead)));
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    await ref
        .read(syncControllerProvider.notifier)
        .sendTo(
          host: _hostCtrl.text,
          port: int.tryParse(_portCtrl.text.trim()) ?? -1,
          token: _tokenCtrl.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(syncControllerProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final report = state.lastReport;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.lan_sendTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.lan_sendIntro, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: state.clientSending ? null : _scanQr,
                icon: const Icon(Icons.qr_code_scanner, semanticLabel: ''),
                label: Text(l10n.lan_scanQr),
              ),
              const SizedBox(height: 20),
              Text(
                l10n.lan_connectionDetails,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _hostCtrl,
                enabled: !state.clientSending,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.lan_ipAddress,
                  hintText: '192.168.1.42',
                  prefixIcon: const Icon(Icons.lan_outlined),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) =>
                    ref.read(syncControllerProvider.notifier).clearError(),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _portCtrl,
                      enabled: !state.clientSending,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(5),
                      ],
                      decoration: InputDecoration(
                        labelText: l10n.lan_port,
                        hintText: '54321',
                        prefixIcon: const Icon(Icons.settings_ethernet),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => ref
                          .read(syncControllerProvider.notifier)
                          .clearError(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _tokenCtrl,
                      enabled: !state.clientSending,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: InputDecoration(
                        labelText: l10n.lan_code,
                        hintText: '482917',
                        prefixIcon: const Icon(Icons.password_outlined),
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: (_) {
                        if (!state.clientSending) _send();
                      },
                      onChanged: (_) => ref
                          .read(syncControllerProvider.notifier)
                          .clearError(),
                    ),
                  ),
                ],
              ),
              if (state.errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: scheme.onErrorContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.errorMessage!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: state.clientSending ? null : _send,
                icon: state.clientSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                label: Text(
                  state.clientSending ? l10n.lan_sending : l10n.lan_sendButton,
                ),
              ),
              if (report != null) ...[
                const SizedBox(height: 24),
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
                            Icon(Icons.check_circle, color: scheme.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.lan_sendComplete,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.lan_importSummary(
                            report.inserted,
                            report.updated,
                            report.skipped,
                          ),
                        ),
                        if (report.errors.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          for (final error in report.errors.take(5))
                            Text(
                              '• $error',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.error,
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Escáner de QR que devuelve un [LanQrPayload] válido o `null` al cancelar.
class _QrScannerScreen extends StatefulWidget {
  const _QrScannerScreen();

  @override
  State<_QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<_QrScannerScreen> {
  final ScannerController _controller = ScannerController(
    formats: {BarcodeFormat.qrCode},
  );
  bool _handled = false;
  String? _error;
  String? _lastRaw;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    String? raw;
    for (final barcode in capture.barcodes) {
      final value = barcode.text;
      if (value.isNotEmpty) {
        raw = value;
        break;
      }
    }
    if (raw == null) return;
    if (raw == _lastRaw && _error != null) return;
    _lastRaw = raw;

    final parsed = LanQrPayload.tryParse(raw);
    if (parsed == null) {
      if (mounted) {
        setState(() => _error = context.l10n.lan_invalidQr);
      }
      return;
    }
    _handled = true;
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.lan_scanQr)),
      body: Stack(
        fit: StackFit.expand,
        children: [
          BarcodeScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.no_photography_outlined, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      l10n.lan_cameraUnavailable,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Column(
              children: [
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    l10n.lan_pointCamera,
                    textAlign: TextAlign.center,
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

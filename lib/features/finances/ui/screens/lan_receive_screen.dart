import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/sync/sync_payload.dart';
import '../../../sync/sync_service.dart' show ImportReport;
import '../../state/sync_controller.dart';

/// Pantalla que inicia el servidor de recepción LAN y muestra el QR de
/// emparejamiento con la IP, el puerto y el token de esta sesión.
class LanReceiveScreen extends ConsumerStatefulWidget {
  const LanReceiveScreen({super.key});

  @override
  ConsumerState<LanReceiveScreen> createState() => _LanReceiveScreenState();
}

class _LanReceiveScreenState extends ConsumerState<LanReceiveScreen> {
  SyncController? _sync;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sync == null) {
      _sync = ref.read(syncControllerProvider.notifier);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sync?.startServer();
      });
    }
  }

  @override
  void dispose() {
    _sync?.stopServer();
    super.dispose();
  }

  Future<void> _finish() async {
    await _sync?.stopServer();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(syncControllerProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final report = state.lastReport;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.lan_receiveTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: report != null
              ? _buildReport(context, report)
              : _buildPairing(context, state, theme, scheme),
        ),
      ),
    );
  }

  Widget _buildReport(BuildContext context, ImportReport report) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Icon(Icons.check_circle_outline, size: 64, color: scheme.primary),
        const SizedBox(height: 12),
        Text(
          l10n.lan_receiveComplete,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          l10n.lan_importSummary(
            report.inserted,
            report.updated,
            report.skipped,
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        if (report.errors.isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.lan_warnings, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  for (final error in report.errors.take(5))
                    Text(
                      '• $error',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _finish,
          icon: const Icon(Icons.check, semanticLabel: ''),
          label: Text(l10n.lan_done),
        ),
      ],
    );
  }

  Widget _buildPairing(
    BuildContext context,
    SyncState state,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final l10n = context.l10n;
    final port = int.tryParse(state.serverPort ?? '');
    final host = state.serverIp;
    final token = state.serverToken;
    final canShowQr =
        state.serverRunning && host != null && port != null && token != null;

    if (!canShowQr) {
      return Column(
        children: [
          const SizedBox(height: 48),
          if (state.errorMessage == null) ...[
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l10n.lan_startingServer),
          ] else ...[
            Icon(Icons.error_outline, size: 48, color: scheme.error),
            const SizedBox(height: 12),
            Text(
              state.errorMessage!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: () => _sync?.startServer(),
              icon: const Icon(Icons.refresh, semanticLabel: ''),
              label: Text(l10n.commonRetry),
            ),
          ],
        ],
      );
    }

    final qr = LanQrPayload(host: host, port: port, token: token);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: QrImageView(
              data: qr.encode(),
              version: QrVersions.auto,
              size: 260,
              backgroundColor: Colors.white,
              errorCorrectionLevel: QrErrorCorrectLevel.M,
              padding: const EdgeInsets.all(16),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.lan_scanThisCode,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          l10n.lan_ipPort(host, port),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.lan_codeValue(token),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            letterSpacing: 4,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.lan_orEnterManually,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        if (state.errorMessage != null) ...[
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
          const SizedBox(height: 12),
        ],
        if (state.receiving)
          Column(
            children: [
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(l10n.lan_receivingData),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text(l10n.lan_waitingConnection),
            ],
          ),
      ],
    );
  }
}

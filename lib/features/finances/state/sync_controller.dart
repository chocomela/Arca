import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/device_id.dart';
import '../../../core/sync/lan_sync_client.dart';
import '../../../core/sync/lan_sync_server.dart';
import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';
import 'alerts_controller.dart';
import 'banks_controller.dart';
import 'categories_controller.dart';
import 'charts_controller.dart';
import 'inventory_controller.dart';
import 'products_controller.dart';
import 'scheduled_controller.dart';
import 'templates_controller.dart';
import 'transactions_controller.dart';

typedef LocalLanIpResolver = Future<String?> Function();
typedef LanSyncServerFactory = LanSyncServer Function(String? bindAddress);

/// Detecta la IP local del dispositivo en la red WiFi/LAN actual usando solo
/// `dart:io` (`NetworkInterface.list`), sin dependencias nativas.
Future<String?> detectLocalLanIp() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
      includeLinkLocal: false,
    );
    for (final iface in interfaces) {
      for (final address in iface.addresses) {
        if (!address.isLoopback && !address.isLinkLocal) {
          return address.address;
        }
      }
    }
  } catch (_) {
    // Sin interfaces disponibles.
  }
  return null;
}

final localLanIpResolverProvider = Provider<LocalLanIpResolver>(
  (ref) => detectLocalLanIp,
);

final lanSyncServerFactoryProvider = Provider<LanSyncServerFactory>(
  (ref) =>
      (bindAddress) => LanSyncServer(bindAddress: bindAddress),
);

final lanSyncClientProvider = Provider<LanSyncClient>((ref) => LanSyncClient());

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(
  SyncController.new,
);

@immutable
class SyncState {
  final bool serverRunning;
  final String? serverPort;
  final String? serverToken;
  final String? serverIp;
  final bool clientSending;
  final bool receiving;
  final ImportReport? lastReport;
  final String? errorMessage;

  const SyncState({
    this.serverRunning = false,
    this.serverPort,
    this.serverToken,
    this.serverIp,
    this.clientSending = false,
    this.receiving = false,
    this.lastReport,
    this.errorMessage,
  });

  SyncState copyWith({
    bool? serverRunning,
    String? serverPort,
    String? serverToken,
    String? serverIp,
    bool? clientSending,
    bool? receiving,
    ImportReport? lastReport,
    String? errorMessage,
    bool clearError = false,
    bool clearServer = false,
    bool clearReport = false,
  }) {
    return SyncState(
      serverRunning: clearServer
          ? false
          : (serverRunning ?? this.serverRunning),
      serverPort: clearServer ? null : (serverPort ?? this.serverPort),
      serverToken: clearServer ? null : (serverToken ?? this.serverToken),
      serverIp: clearServer ? null : (serverIp ?? this.serverIp),
      clientSending: clientSending ?? this.clientSending,
      receiving: receiving ?? this.receiving,
      lastReport: clearReport ? null : (lastReport ?? this.lastReport),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SyncController extends Notifier<SyncState> {
  LanSyncServer? _server;
  StreamSubscription<SyncPayload>? _incomingSub;
  StreamSubscription<void>? _stoppedSub;
  bool _starting = false;
  bool _transferInProgress = false;

  @override
  SyncState build() {
    ref.onDispose(() {
      final incoming = _incomingSub;
      _incomingSub = null;
      final stopped = _stoppedSub;
      _stoppedSub = null;
      unawaited(incoming?.cancel());
      unawaited(stopped?.cancel());
      final server = _server;
      _server = null;
      if (server != null) unawaited(server.stop());
    });
    return const SyncState();
  }

  /// Inicia el servidor de recepción y publica IP, puerto y token en el estado.
  Future<void> startServer() async {
    if (_server != null || _starting) return;
    _starting = true;
    state = state.copyWith(clearError: true, clearReport: true);
    try {
      final resolver = ref.read(localLanIpResolverProvider);
      final rawIp = await resolver();
      final ip = rawIp?.trim();
      if (ip == null || ip.isEmpty) {
        throw const SyncException(
          'No se pudo detectar la red WiFi local. '
          'Conéctate a una red WiFi e inténtalo de nuevo.',
        );
      }

      final factory = ref.read(lanSyncServerFactoryProvider);
      final server = factory(ip);
      await server.start();

      _server = server;
      _incomingSub = server.incoming.listen(_handleIncoming);
      _stoppedSub = server.onStopped.listen((_) {
        if (!identical(_server, server)) return;
        _server = null;
        final incoming = _incomingSub;
        _incomingSub = null;
        unawaited(incoming?.cancel());
        _stoppedSub = null;
        final stoppedByAttempts = server.exceededFailedAttempts;
        _transferInProgress = false;
        state = state.copyWith(
          clearServer: true,
          receiving: false,
          clearError: !stoppedByAttempts,
          errorMessage: stoppedByAttempts
              ? 'Demasiados intentos fallidos. La recepción se detuvo.'
              : null,
        );
      });

      state = state.copyWith(
        serverRunning: true,
        serverPort: server.currentPort?.toString(),
        serverToken: server.token,
        serverIp: ip,
        clearError: true,
        clearReport: true,
      );
    } on SyncException catch (e) {
      state = state.copyWith(clearServer: true, errorMessage: e.userMessage);
    } on ProfileException catch (e) {
      state = state.copyWith(clearServer: true, errorMessage: e.userMessage);
    } catch (_) {
      state = state.copyWith(
        clearServer: true,
        errorMessage: 'No se pudo iniciar la recepción por LAN.',
      );
    } finally {
      _starting = false;
    }
  }

  /// Detiene el servidor y limpia los datos de la sesión de recepción.
  Future<void> stopServer() async {
    final server = _server;
    _server = null;
    final incoming = _incomingSub;
    _incomingSub = null;
    final stopped = _stoppedSub;
    _stoppedSub = null;
    await incoming?.cancel();
    await stopped?.cancel();
    if (server != null) {
      await server.stop();
    }
    _transferInProgress = false;
    state = state.copyWith(
      clearServer: true,
      receiving: false,
      clearError: true,
    );
  }

  Future<void> _handleIncoming(SyncPayload payload) async {
    final server = _server;
    if (server == null) return;
    if (_transferInProgress) {
      server.failCurrent('Ya hay una transferencia en curso.');
      return;
    }
    _transferInProgress = true;
    state = state.copyWith(receiving: true, clearError: true);
    try {
      final repo = ref.read(financesRepositoryProvider);
      if (repo == null) {
        throw const ProfileException(
          'Debes desbloquear un perfil para recibir datos.',
        );
      }
      final report = await repo.importMerge(payload.json);
      server.completeCurrent(report);
      state = state.copyWith(
        lastReport: report,
        receiving: false,
        clearError: true,
      );
      await _refreshAfterImport();
    } on ProfileException catch (e) {
      server.failCurrent(e.userMessage);
      state = state.copyWith(receiving: false, errorMessage: e.userMessage);
    } on SyncException catch (e) {
      server.failCurrent(e.userMessage);
      state = state.copyWith(receiving: false, errorMessage: e.userMessage);
    } catch (_) {
      const message = 'No se pudieron fusionar los datos recibidos.';
      server.failCurrent(message);
      state = state.copyWith(receiving: false, errorMessage: message);
    } finally {
      _transferInProgress = false;
    }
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

  /// Exporta el perfil actual y lo envía por LAN al dispositivo receptor.
  Future<void> sendTo({
    required String host,
    required int port,
    required String token,
  }) async {
    if (state.clientSending) return;

    final trimmedHost = host.trim();
    final trimmedToken = token.trim();
    if (trimmedHost.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Ingresa la dirección IP del otro dispositivo.',
      );
      return;
    }
    if (port <= 0 || port > 65535) {
      state = state.copyWith(
        errorMessage: 'El puerto debe estar entre 1 y 65535.',
      );
      return;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(trimmedToken)) {
      state = state.copyWith(errorMessage: 'El código debe tener 6 dígitos.');
      return;
    }

    final repo = ref.read(financesRepositoryProvider);
    if (repo == null) {
      state = state.copyWith(
        errorMessage: 'Debes desbloquear un perfil para enviar datos.',
      );
      return;
    }

    state = state.copyWith(clientSending: true, clearError: true);
    try {
      // TODO(sync): el JSON viaja en claro por la LAN; los blobs internos ya
      // van cifrados con la master key del perfil. Si se quiere cifrar todo
      // el payload, derivar una clave efímera del token + DH (fuera de
      // alcance por ahora).
      final json = await repo.exportAll();
      final deviceId = await getOrCreateDeviceId();
      final payload = SyncPayload(
        json: json,
        deviceId: deviceId,
        exportedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      final client = ref.read(lanSyncClientProvider);
      final report = await client.send(
        host: trimmedHost,
        port: port,
        token: trimmedToken,
        payload: payload,
      );
      state = state.copyWith(
        clientSending: false,
        lastReport: report,
        clearError: true,
      );
    } on SyncException catch (e) {
      state = state.copyWith(clientSending: false, errorMessage: e.userMessage);
    } on ProfileException catch (e) {
      state = state.copyWith(clientSending: false, errorMessage: e.userMessage);
    } catch (_) {
      state = state.copyWith(
        clientSending: false,
        errorMessage: 'No se pudo enviar la información al otro dispositivo.',
      );
    }
  }

  void clearError() {
    if (state.errorMessage == null) return;
    state = state.copyWith(clearError: true);
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../../features/sync/sync_service.dart' show ImportReport;
import 'lan_sync_protocol.dart';
import 'sync_payload.dart';

/// Servidor WebSocket para recibir datos de otro dispositivo en la misma LAN.
///
/// Protocolo (JSON sobre WebSocket):
/// - C→S `{"type":"hello","protocol":1,"token":"<6 dígitos>"}`
/// - S→C `{"type":"ok","protocol":1}` o `{"type":"denied"}`
/// - C→S `{"type":"payload","json":"<exportAll>","deviceId":"...","exportedAtMs":123}`
/// - S→C `{"type":"ack","report":{"inserted":X,"updated":Y,"skipped":Z}}`
/// - Error: `{"type":"error","message":"..."}`
///
/// El servidor no fusiona datos por sí mismo: emite cada [SyncPayload] por
/// [incoming] y espera que el consumidor llame a [completeCurrent] o
/// [failCurrent] para responder al cliente.
class LanSyncServer {
  static const int protocolVersion = lanSyncProtocolVersion;
  static const int maxFailedAttempts = 3;
  static const Duration defaultMessageTimeout = Duration(seconds: 30);

  /// Token de 6 dígitos de esta sesión del servidor.
  final String token;

  /// Dirección local a la que se ata el socket. En producción es la IP LAN
  /// detectada; en pruebas puede ser `127.0.0.1`.
  final String? bindAddress;

  /// Tiempo máximo sin mensajes antes de cerrar una conexión.
  final Duration messageTimeout;

  HttpServer? _server;
  int? _port;
  WebSocket? _activeSocket;
  Completer<ImportReport>? _pendingReport;
  int _failedAttempts = 0;
  bool _isStopped = false;
  Future<void>? _stopFuture;

  final StreamController<ImportReport> _reports =
      StreamController<ImportReport>.broadcast();
  final StreamController<SyncPayload> _incoming =
      StreamController<SyncPayload>.broadcast();
  final StreamController<void> _onStopped = StreamController<void>.broadcast();

  LanSyncServer({
    String? token,
    this.bindAddress,
    this.messageTimeout = defaultMessageTimeout,
  }) : token = token ?? generateToken();

  /// Genera un token numérico de 6 dígitos con aleatoriedad criptográfica.
  static String generateToken() {
    final random = Random.secure();
    return random.nextInt(1000000).toString().padLeft(6, '0');
  }

  bool get isRunning => _server != null && !_isStopped;

  int? get currentPort => _port;

  int get failedAttempts => _failedAttempts;

  bool get exceededFailedAttempts => _failedAttempts >= maxFailedAttempts;

  Stream<ImportReport> get reports => _reports.stream;

  Stream<SyncPayload> get incoming => _incoming.stream;

  /// Se emite cuando el servidor deja de escuchar (incluidos 3 fallos).
  Stream<void> get onStopped => _onStopped.stream;

  Future<void> start() async {
    if (_server != null || _isStopped) return;

    final raw = bindAddress?.trim();
    final InternetAddress address;
    if (raw == null || raw.isEmpty) {
      address = InternetAddress.anyIPv4;
    } else {
      final parsed = InternetAddress.tryParse(raw);
      if (parsed == null) {
        throw const SyncException('La dirección de red local no es válida.');
      }
      address = parsed;
    }

    final HttpServer server;
    try {
      // Puerto 0: el sistema operativo asigna un puerto efímero libre.
      server = await HttpServer.bind(address, 0, shared: false);
    } on SocketException {
      throw const SyncException(
        'No se pudo abrir el puerto de recepción en la red local.',
      );
    }
    _server = server;
    _port = server.port;
    unawaited(_acceptLoop(server));
  }

  Future<void> stop() => _stopFuture ??= _doStop();

  Future<void> _doStop() async {
    _isStopped = true;
    final server = _server;
    _server = null;
    _port = null;
    _failPending(const SyncException('Recepción detenida.'));
    final socket = _activeSocket;
    _activeSocket = null;
    try {
      await socket?.close(WebSocketStatus.goingAway);
    } catch (_) {
      // Socket ya cerrado.
    }
    try {
      await server?.close(force: true);
    } catch (_) {
      // Servidor ya cerrado.
    }
    if (!_onStopped.isClosed) {
      _onStopped.add(null);
      await _onStopped.close();
    }
    if (!_reports.isClosed) await _reports.close();
    if (!_incoming.isClosed) await _incoming.close();
  }

  /// El consumidor de [incoming] llama a este método con el resultado del merge.
  void completeCurrent(ImportReport report) {
    final pending = _pendingReport;
    if (pending != null && !pending.isCompleted) {
      pending.complete(report);
    }
  }

  /// El consumidor de [incoming] llama a este método si el merge falla.
  void failCurrent(String message) {
    final pending = _pendingReport;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(SyncException(message));
    }
  }

  Future<void> _acceptLoop(HttpServer server) async {
    try {
      await for (final request in server) {
        if (_isStopped) {
          try {
            request.response.statusCode = HttpStatus.serviceUnavailable;
            await request.response.close();
          } catch (_) {}
          continue;
        }
        unawaited(_handleRequest(request));
      }
    } catch (_) {
      // El servidor fue cerrado.
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    if (!WebSocketTransformer.isUpgradeRequest(request)) {
      try {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      } catch (_) {}
      return;
    }

    final WebSocket socket;
    try {
      socket = await WebSocketTransformer.upgrade(request);
    } catch (_) {
      return;
    }

    final active = _activeSocket;
    final busy = active != null && active.readyState == WebSocket.open;
    if (_isStopped || busy) {
      // Solo se atiende una conexión a la vez.
      await _sendAndClose(socket, encodeDenied());
      return;
    }

    _activeSocket = socket;
    try {
      await _serveConnection(socket);
    } catch (_) {
      // Errores de socket: la conexión simplemente se cierra.
    } finally {
      if (identical(_activeSocket, socket)) {
        _activeSocket = null;
        _failPending(const SyncException('Conexión cerrada.'));
      }
      try {
        await socket.close();
      } catch (_) {}
    }
  }

  Future<void> _serveConnection(WebSocket socket) async {
    var authenticated = false;
    try {
      await for (final raw in socket.timeout(messageTimeout)) {
        if (_isStopped) return;

        if (!authenticated) {
          final hello = parseHello(raw as String);
          if (!hello.valid) {
            await _sendAndClose(
              socket,
              encodeError(hello.errorMessage ?? 'Mensaje inválido.'),
            );
            return;
          }
          final incomingToken = hello.token;
          final matches =
              incomingToken != null &&
              _constantTimeEquals(incomingToken, token);
          if (!matches) {
            _failedAttempts++;
            await _sendAndClose(socket, encodeDenied());
            if (_failedAttempts >= maxFailedAttempts) {
              await _shutdownForFailedAttempts();
            }
            return;
          }
          authenticated = true;
          _sendJson(socket, encodeHelloOk());
          continue;
        }

        final SyncPayload payload;
        try {
          payload = parsePayload(raw as String);
        } on FormatException catch (e) {
          await _sendAndClose(socket, encodeError(e.message));
          return;
        }

        if (!_incoming.hasListener) {
          await _sendAndClose(
            socket,
            encodeError('La recepción no está disponible.'),
          );
          return;
        }

        final completer = Completer<ImportReport>();
        _pendingReport = completer;
        _incoming.add(payload);

        try {
          final report = await completer.future.timeout(messageTimeout);
          if (!_reports.isClosed) _reports.add(report);
          _sendJson(socket, encodeAck(report));
        } on TimeoutException {
          await _sendAndClose(
            socket,
            encodeError('El otro dispositivo no respondió a tiempo.'),
          );
        } on SyncException catch (e) {
          await _sendAndClose(socket, encodeError(e.userMessage));
        } catch (_) {
          await _sendAndClose(
            socket,
            encodeError('No se pudieron fusionar los datos recibidos.'),
          );
        } finally {
          if (identical(_pendingReport, completer)) {
            _pendingReport = null;
          }
        }
        // Tras responder, la conexión se cierra; el servidor sigue escuchando
        // por si el cliente reintenta (hasta agotar los intentos permitidos).
        return;
      }
    } on TimeoutException {
      // 30 s sin mensajes: se cierra la conexión.
    } catch (_) {
      // Error de socket.
    }
  }

  Future<void> _shutdownForFailedAttempts() async {
    await stop();
  }

  void _failPending(Object error) {
    final pending = _pendingReport;
    _pendingReport = null;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(error);
    }
  }

  void _sendJson(WebSocket socket, String message) {
    if (socket.readyState != WebSocket.open) return;
    try {
      socket.add(message);
    } catch (_) {
      // El socket se cerró mientras se escribía.
    }
  }

  Future<void> _sendAndClose(WebSocket socket, String message) async {
    _sendJson(socket, message);
    // Libera el turno antes de esperar el cierre del socket: el cliente ya
    // recibió la respuesta final y puede reconectar de inmediato sin recibir
    // un `denied` espurio por "servidor ocupado".
    if (identical(_activeSocket, socket)) {
      _activeSocket = null;
      _failPending(const SyncException('Conexión cerrada.'));
    }
    try {
      await socket.close(WebSocketStatus.normalClosure);
    } catch (_) {}
  }

  /// Comparación en tiempo constante para evitar filtrar el token por timing.
  static bool _constantTimeEquals(String a, String b) {
    final aUnits = utf8.encode(a);
    final bUnits = utf8.encode(b);
    var diff = aUnits.length ^ bUnits.length;
    final maxLength = aUnits.length > bUnits.length
        ? aUnits.length
        : bUnits.length;
    for (var i = 0; i < maxLength; i++) {
      final av = i < aUnits.length ? aUnits[i] : 0;
      final bv = i < bUnits.length ? bUnits[i] : 0;
      diff |= av ^ bv;
    }
    return diff == 0;
  }
}

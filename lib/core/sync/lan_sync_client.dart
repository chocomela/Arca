import 'dart:async';
import 'dart:io';

import '../../features/sync/sync_service.dart' show ImportReport;
import 'lan_sync_protocol.dart';
import 'sync_payload.dart';

export 'sync_payload.dart' show LanQrPayload, SyncException, SyncPayload;

/// Cliente WebSocket que envía un [SyncPayload] a un [LanSyncServer].
class LanSyncClient {
  static const int protocolVersion = lanSyncProtocolVersion;
  static const Duration connectTimeout = Duration(seconds: 5);
  static const Duration messageTimeout = Duration(seconds: 10);

  Future<ImportReport> send({
    required String host,
    required int port,
    required String token,
    required SyncPayload payload,
  }) async {
    final uri = Uri(scheme: 'ws', host: host, port: port, path: '/');
    final WebSocket socket;
    try {
      socket = await WebSocket.connect(uri.toString()).timeout(connectTimeout);
    } on TimeoutException {
      throw const SyncException(
        'No se pudo conectar con el otro dispositivo. '
        'Verifica que estén en la misma red WiFi.',
      );
    } on SocketException {
      throw const SyncException(
        'No se pudo conectar con el otro dispositivo. '
        'Verifica que estén en la misma red WiFi.',
      );
    } catch (_) {
      throw const SyncException(
        'No se pudo conectar con el otro dispositivo. '
        'Verifica que estén en la misma red WiFi.',
      );
    }

    final queue = _MessageQueue(socket);
    try {
      queue.sendRaw(encodeHello(token));
      final helloRaw = await queue.next(timeout: messageTimeout);
      final hello = parseReply(helloRaw);
      if (hello.type == 'denied') {
        throw const SyncException('Código incorrecto');
      }
      if (hello.type == 'error') {
        throw SyncException(
          hello.message ?? 'El otro dispositivo rechazó la conexión.',
        );
      }
      if (hello.type != 'ok' || hello.protocol != protocolVersion) {
        throw const SyncException(
          'El otro dispositivo no es compatible con esta versión.',
        );
      }

      queue.sendRaw(encodePayload(payload));
      final responseRaw = await queue.next(timeout: messageTimeout);
      final reply = parseReply(responseRaw);
      if (reply.type == 'ack') {
        return parseAck(responseRaw);
      }
      if (reply.type == 'denied') {
        throw const SyncException('Código incorrecto');
      }
      if (reply.type == 'error') {
        throw SyncException(
          reply.message ??
              'No se pudieron fusionar los datos en el otro dispositivo.',
        );
      }
      throw const SyncException('Respuesta inesperada del otro dispositivo.');
    } on SyncException {
      rethrow;
    } on FormatException catch (e) {
      throw SyncException(e.message);
    } on TimeoutException {
      throw const SyncException('El otro dispositivo no respondió a tiempo.');
    } catch (_) {
      throw const SyncException(
        'Se perdió la conexión con el otro dispositivo.',
      );
    } finally {
      queue.dispose();
      try {
        await socket.close();
      } catch (_) {}
    }
  }
}

/// Cola de mensajes JSON sobre un único WebSocket.
class _MessageQueue {
  final WebSocket _socket;
  final List<String> _buffer = [];
  final List<Completer<String>> _waiters = [];
  late final StreamSubscription<dynamic> _subscription;
  bool _done = false;
  bool _failed = false;

  _MessageQueue(this._socket) {
    _subscription = _socket.listen(
      _onData,
      onError: (_) {
        _failed = true;
        _failWaiters();
      },
      onDone: () {
        _done = true;
        _failWaiters();
      },
      cancelOnError: false,
    );
  }

  void sendRaw(String raw) {
    _socket.add(raw);
  }

  void _onData(dynamic raw) {
    if (raw is! String) {
      _failed = true;
      _failWaiters();
      return;
    }
    if (_waiters.isNotEmpty) {
      final waiter = _waiters.removeAt(0);
      if (!waiter.isCompleted) waiter.complete(raw);
    } else {
      _buffer.add(raw);
    }
  }

  Future<String> next({required Duration timeout}) {
    if (_buffer.isNotEmpty) {
      return Future.value(_buffer.removeAt(0));
    }
    if (_done || _failed) {
      return Future.error(
        const SyncException('El otro dispositivo cerró la conexión.'),
      );
    }
    final completer = Completer<String>();
    final timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        _waiters.remove(completer);
        completer.completeError(TimeoutException('Tiempo de espera agotado.'));
      }
    });
    _waiters.add(completer);
    return completer.future.whenComplete(timer.cancel);
  }

  void _failWaiters() {
    while (_waiters.isNotEmpty) {
      final waiter = _waiters.removeAt(0);
      if (!waiter.isCompleted) {
        waiter.completeError(
          const SyncException('El otro dispositivo cerró la conexión.'),
        );
      }
    }
  }

  void dispose() {
    _subscription.cancel();
  }
}

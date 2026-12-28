@Tags(['integration'])
@Timeout(Duration(seconds: 10))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:arca/core/sync/lan_sync_server.dart';
import 'package:arca/core/sync/sync_payload.dart';
import 'package:arca/features/sync/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cliente WebSocket de prueba con cola de mensajes JSON.
class _TestWs {
  final WebSocket socket;
  final List<Map<String, dynamic>> _buffer = [];
  final List<Completer<Map<String, dynamic>>> _waiters = [];
  late final StreamSubscription<dynamic> _subscription;
  bool _closed = false;

  _TestWs(this.socket) {
    _subscription = socket.listen(
      (raw) {
        final decoded = jsonDecode(raw as String);
        final message = Map<String, dynamic>.from(decoded as Map);
        if (_waiters.isNotEmpty) {
          _waiters.removeAt(0).complete(message);
        } else {
          _buffer.add(message);
        }
      },
      onDone: () {
        _closed = true;
        _failWaiters();
      },
      onError: (_) {
        _closed = true;
        _failWaiters();
      },
    );
  }

  void _failWaiters() {
    while (_waiters.isNotEmpty) {
      final waiter = _waiters.removeAt(0);
      if (!waiter.isCompleted) {
        waiter.completeError(StateError('Conexión cerrada'));
      }
    }
  }

  void sendJson(Map<String, dynamic> message) {
    socket.add(jsonEncode(message));
  }

  void sendRaw(String raw) {
    socket.add(raw);
  }

  Future<Map<String, dynamic>> next() {
    if (_buffer.isNotEmpty) return Future.value(_buffer.removeAt(0));
    if (_closed) return Future.error(StateError('Conexión cerrada'));
    final completer = Completer<Map<String, dynamic>>();
    _waiters.add(completer);
    return completer.future.timeout(const Duration(seconds: 5));
  }

  Future<void> close() async {
    await _subscription.cancel();
    try {
      await socket.close();
    } catch (_) {}
  }
}

Future<_TestWs> _connectOnce(LanSyncServer server) async {
  final port = server.currentPort;
  if (port == null) {
    throw StateError('El servidor no tiene puerto asignado.');
  }
  // El servidor escucha en un puerto efímero (port 0) asignado por el OS.
  final socket = await WebSocket.connect('ws://127.0.0.1:$port/')
      .timeout(const Duration(seconds: 5));
  return _TestWs(socket);
}

Future<_TestWs> _connect(LanSyncServer server) async {
  try {
    return await _connectOnce(server);
  } on SocketException {
    // Reintento único si el puerto aún no acepta conexiones.
    await Future<void>.delayed(const Duration(milliseconds: 25));
    return _connectOnce(server);
  } on WebSocketException {
    await Future<void>.delayed(const Duration(milliseconds: 25));
    return _connectOnce(server);
  } on TimeoutException {
    await Future<void>.delayed(const Duration(milliseconds: 25));
    return _connectOnce(server);
  }
}

void main() {
  group('LAN sync (integración)', () {
    const token = '482917';
    const validPayloadJson = '{"version":1,"profileUuid":"p-1"}';

    late LanSyncServer server;

    setUp(() async {
      server = LanSyncServer(
        token: token,
        bindAddress: '127.0.0.1',
        messageTimeout: const Duration(seconds: 3),
      );
      await server.start();
    });

    tearDown(() async {
      await server.stop();
    });

    test('cliente con token correcto recibe ok del handshake', () async {
      final ws = await _connect(server);
      addTearDown(ws.close);

      ws.sendJson({'type': 'hello', 'protocol': 1, 'token': token});
      final reply = await ws.next();

      expect(reply['type'], 'ok');
      expect(reply['protocol'], 1);
      expect(server.failedAttempts, 0);
      expect(server.isRunning, isTrue);
    });

    test('token incorrecto responde denied y registra el intento', () async {
      final ws = await _connect(server);
      addTearDown(ws.close);

      ws.sendJson({'type': 'hello', 'protocol': 1, 'token': '000000'});
      final reply = await ws.next();

      expect(reply['type'], 'denied');
      expect(server.failedAttempts, 1);
      expect(server.isRunning, isTrue);

      // El servidor sigue escuchando y acepta un reintento con token correcto.
      final retry = await _connect(server);
      addTearDown(retry.close);
      retry.sendJson({'type': 'hello', 'protocol': 1, 'token': token});
      final ok = await retry.next();
      expect(ok['type'], 'ok');
    });

    test('3 intentos fallidos con token incorrecto apagan el server', () async {
      final stopped = server.onStopped.first.timeout(
        const Duration(seconds: 5),
      );

      for (var i = 0; i < LanSyncServer.maxFailedAttempts; i++) {
        final ws = await _connect(server);
        ws.sendJson({'type': 'hello', 'protocol': 1, 'token': '111111'});
        final reply = await ws.next();
        expect(reply['type'], 'denied');
        await ws.close();
      }

      await stopped;
      expect(server.failedAttempts, LanSyncServer.maxFailedAttempts);
      expect(server.exceededFailedAttempts, isTrue);
      expect(server.isRunning, isFalse);
      expect(server.currentPort, isNull);
    });

    test(
      'payload válido recibe ack con el reporte y emite incoming/reports',
      () async {
        final incoming = <SyncPayload>[];
        final incomingSub = server.incoming.listen((payload) {
          incoming.add(payload);
          server.completeCurrent(
            const ImportReport(inserted: 3, updated: 1, skipped: 2),
          );
        });
        addTearDown(incomingSub.cancel);
        final reportFuture = server.reports.first.timeout(
          const Duration(seconds: 5),
        );

        final ws = await _connect(server);
        addTearDown(ws.close);
        ws.sendJson({'type': 'hello', 'protocol': 1, 'token': token});
        expect((await ws.next())['type'], 'ok');

        ws.sendJson({
          'type': 'payload',
          'json': validPayloadJson,
          'deviceId': 'device-a',
          'exportedAtMs': 123456,
        });

        final ack = await ws.next();
        expect(ack['type'], 'ack');
        final report = Map<String, dynamic>.from(ack['report'] as Map);
        expect(report['inserted'], 3);
        expect(report['updated'], 1);
        expect(report['skipped'], 2);

        expect(incoming, hasLength(1));
        expect(incoming.single.json, validPayloadJson);
        expect(incoming.single.deviceId, 'device-a');
        expect(incoming.single.exportedAtMs, 123456);

        final emitted = await reportFuture;
        expect(emitted.inserted, 3);
        expect(emitted.updated, 1);
        expect(emitted.skipped, 2);
        expect(server.isRunning, isTrue);
      },
    );

    test('payload con JSON roto responde error sin caerse', () async {
      final incoming = <SyncPayload>[];
      final incomingSub = server.incoming.listen(incoming.add);
      addTearDown(incomingSub.cancel);

      final ws = await _connect(server);
      addTearDown(ws.close);
      ws.sendJson({'type': 'hello', 'protocol': 1, 'token': token});
      expect((await ws.next())['type'], 'ok');

      ws.sendJson({
        'type': 'payload',
        'json': '{esto no es json',
        'deviceId': 'device-a',
        'exportedAtMs': 1,
      });

      final error = await ws.next();
      expect(error['type'], 'error');
      expect(error['message'], isA<String>());
      expect(incoming, isEmpty);
      expect(server.isRunning, isTrue);

      // Mensaje de wire inválido también responde error y cierra sin crash.
      final ws2 = await _connect(server);
      addTearDown(ws2.close);
      ws2.sendRaw('no-es-json');
      final error2 = await ws2.next();
      expect(error2['type'], 'error');
      expect(server.isRunning, isTrue);
    });

    test('error del merge se comunica como mensaje error al cliente', () async {
      final incomingSub = server.incoming.listen((_) {
        server.failCurrent('Este archivo pertenece a otro perfil');
      });
      addTearDown(incomingSub.cancel);

      final ws = await _connect(server);
      addTearDown(ws.close);
      ws.sendJson({'type': 'hello', 'protocol': 1, 'token': token});
      expect((await ws.next())['type'], 'ok');

      ws.sendJson({
        'type': 'payload',
        'json': validPayloadJson,
        'deviceId': 'device-b',
        'exportedAtMs': 99,
      });

      final error = await ws.next();
      expect(error['type'], 'error');
      expect(error['message'], 'Este archivo pertenece a otro perfil');
      expect(server.isRunning, isTrue);
    });

    test(
      'dos clientes simultáneos: el segundo es rechazado con denied',
      () async {
        final incomingSub = server.incoming.listen((_) {
          server.completeCurrent(const ImportReport(inserted: 1));
        });
        addTearDown(incomingSub.cancel);

        final first = await _connect(server);
        addTearDown(first.close);
        first.sendJson({'type': 'hello', 'protocol': 1, 'token': token});
        expect((await first.next())['type'], 'ok');

        final second = await _connect(server);
        addTearDown(second.close);
        final denied = await second.next();
        expect(denied['type'], 'denied');

        // La primera conexión sigue funcionando.
        first.sendJson({
          'type': 'payload',
          'json': validPayloadJson,
          'deviceId': 'device-a',
          'exportedAtMs': 5,
        });
        final ack = await first.next();
        expect(ack['type'], 'ack');
        expect(server.failedAttempts, 0);
      },
    );

    test('LanQrPayload codifica y valida los datos del QR', () {
      const qr = LanQrPayload(host: '192.168.1.42', port: 54321, token: token);
      final encoded = qr.encode();
      expect(
        encoded,
        '{"v":1,"host":"192.168.1.42","port":54321,"token":"482917"}',
      );
      final parsed = LanQrPayload.tryParse(encoded)!;
      expect(parsed.host, '192.168.1.42');
      expect(parsed.port, 54321);
      expect(parsed.token, token);

      expect(LanQrPayload.tryParse('no-json'), isNull);
      expect(
        LanQrPayload.tryParse('{"v":1,"host":"","port":1,"token":"123456"}'),
        isNull,
      );
      expect(
        LanQrPayload.tryParse(
          '{"v":1,"host":"1.2.3.4","port":0,"token":"123456"}',
        ),
        isNull,
      );
      expect(
        LanQrPayload.tryParse(
          '{"v":1,"host":"1.2.3.4","port":80,"token":"12345"}',
        ),
        isNull,
      );
      expect(
        LanQrPayload.tryParse(
          '{"v":2,"host":"1.2.3.4","port":80,"token":"123456"}',
        ),
        isNull,
      );
    });
  });
}

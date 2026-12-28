import 'dart:convert';

import 'package:arca/core/sync/lan_sync_protocol.dart';
import 'package:arca/core/sync/sync_payload.dart';
import 'package:arca/features/sync/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('protocolo LAN puro (sin red)', () {
    test('encodeHello / parseHello válidos', () {
      final raw = encodeHello('482917');
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      expect(decoded['type'], 'hello');
      expect(decoded['protocol'], lanSyncProtocolVersion);
      expect(decoded['token'], '482917');

      final parsed = parseHello(raw);
      expect(parsed.valid, isTrue);
      expect(parsed.protocol, lanSyncProtocolVersion);
      expect(parsed.token, '482917');
      expect(parsed.errorMessage, isNull);
    });

    test('parseHello rechaza JSON roto, tipo incorrecto y protocolo', () {
      expect(parseHello('no-es-json').valid, isFalse);
      expect(parseHello('[]').valid, isFalse);
      expect(
        parseHello(jsonEncode({'type': 'payload', 'protocol': 1})).errorMessage,
        'Se esperaba el saludo de sincronización.',
      );
      expect(
        parseHello(jsonEncode({'type': 'hello', 'protocol': 99, 'token': '1'}))
            .errorMessage,
        'Protocolo de sincronización incompatible.',
      );
    });

    test('parseHello deja token nulo si no es string', () {
      final parsed = parseHello(
        jsonEncode({'type': 'hello', 'protocol': 1, 'token': 123456}),
      );
      expect(parsed.valid, isTrue);
      expect(parsed.token, isNull);
    });

    test('encodePayload / parsePayload conservan el payload', () {
      const payload = SyncPayload(
        json: '{"version":1,"profileUuid":"p-1"}',
        deviceId: 'device-a',
        exportedAtMs: 123456,
      );
      final raw = encodePayload(payload);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      expect(decoded['type'], 'payload');
      expect(decoded['deviceId'], 'device-a');
      expect(decoded['exportedAtMs'], 123456);

      final parsed = parsePayload(raw);
      expect(parsed.json, payload.json);
      expect(parsed.deviceId, payload.deviceId);
      expect(parsed.exportedAtMs, payload.exportedAtMs);
    });

    test('parsePayload rechaza mensajes inválidos o incompletos', () {
      expect(() => parsePayload('no-json'), throwsFormatException);
      expect(
        () => parsePayload(jsonEncode({'type': 'payload'})),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'El contenido recibido está incompleto.',
          ),
        ),
      );
      expect(
        () => parsePayload(
          jsonEncode({
            'type': 'payload',
            'json': '{roto',
            'deviceId': 'd',
            'exportedAtMs': 1,
          }),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'El contenido recibido no es válido.',
          ),
        ),
      );
      expect(
        () => parsePayload(
          jsonEncode({
            'type': 'payload',
            'json': '[]',
            'deviceId': 'd',
            'exportedAtMs': 1,
          }),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'El contenido recibido no es válido.',
          ),
        ),
      );
      expect(
        () => parsePayload(
          jsonEncode({'type': 'hello', 'protocol': 1, 'token': '123456'}),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Mensaje inesperado.',
          ),
        ),
      );
    });

    test('encodeAck / parseAck conservan el reporte y errores', () {
      const report = ImportReport(
        inserted: 3,
        updated: 1,
        skipped: 2,
        duplicateSkipped: 4,
        errors: ['fila mala', 'otra mala'],
      );
      final raw = encodeAck(report);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      expect(decoded['type'], 'ack');
      final parsed = parseAck(raw);
      expect(parsed.inserted, 3);
      expect(parsed.updated, 1);
      expect(parsed.skipped, 2);
      expect(parsed.duplicateSkipped, 4);
      expect(parsed.errors, ['fila mala', 'otra mala']);
    });

    test('parseAck tolera campos ausentes y rechaza respuestas inválidas', () {
      final parsed = parseAck(
        jsonEncode({
          'type': 'ack',
          'report': {'inserted': 1},
        }),
      );
      expect(parsed.inserted, 1);
      expect(parsed.updated, 0);
      expect(parsed.skipped, 0);
      expect(parsed.errors, isEmpty);

      expect(() => parseAck('no-json'), throwsFormatException);
      expect(
        () => parseAck(jsonEncode({'type': 'denied'})),
        throwsFormatException,
      );
      expect(
        () => parseAck(jsonEncode({'type': 'ack', 'report': 'x'})),
        throwsFormatException,
      );
    });

    test('parseReply interpreta ok, denied y error', () {
      final ok = parseReply(encodeHelloOk());
      expect(ok.type, 'ok');
      expect(ok.protocol, lanSyncProtocolVersion);

      expect(parseReply(encodeDenied()).type, 'denied');

      final error = parseReply(encodeError('Mensaje de prueba'));
      expect(error.type, 'error');
      expect(error.message, 'Mensaje de prueba');
    });
  });
}

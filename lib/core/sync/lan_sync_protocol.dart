import 'dart:convert';

import '../../features/sync/sync_service.dart' show ImportReport;
import 'sync_payload.dart';

/// Versión del protocolo WebSocket de sincronización LAN.
const int lanSyncProtocolVersion = 1;

/// Resultado de parsear el saludo (`hello`) de un cliente.
class HelloResult {
  final bool valid;
  final int? protocol;
  final String? token;
  final String? errorMessage;

  const HelloResult._({
    required this.valid,
    this.protocol,
    this.token,
    this.errorMessage,
  });

  const HelloResult.valid({required int protocol, String? token})
    : this._(valid: true, protocol: protocol, token: token);

  const HelloResult.invalid(String message)
    : this._(valid: false, errorMessage: message);
}

/// Resultado de parsear una respuesta del servidor (`ok`, `denied`, `error`…).
class SyncReply {
  final String type;
  final int? protocol;
  final String? message;

  const SyncReply({required this.type, this.protocol, this.message});
}

/// Codifica el saludo C→S: `{"type":"hello","protocol":1,"token":"..."}`.
String encodeHello(String token) {
  return jsonEncode({
    'type': 'hello',
    'protocol': lanSyncProtocolVersion,
    'token': token,
  });
}

/// Parsea y valida el saludo C→S. No compara el token contra el servidor.
HelloResult parseHello(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return const HelloResult.invalid('Mensaje inválido.');
  }
  if (decoded is! Map) {
    return const HelloResult.invalid('Mensaje inválido.');
  }
  final map = Map<String, dynamic>.from(decoded);
  if (map['type'] != 'hello') {
    return const HelloResult.invalid(
      'Se esperaba el saludo de sincronización.',
    );
  }
  if (map['protocol'] != lanSyncProtocolVersion) {
    return const HelloResult.invalid(
      'Protocolo de sincronización incompatible.',
    );
  }
  final token = map['token'];
  return HelloResult.valid(
    protocol: lanSyncProtocolVersion,
    token: token is String ? token : null,
  );
}

/// Codifica el saludo aceptado S→C.
String encodeHelloOk() {
  return jsonEncode({'type': 'ok', 'protocol': lanSyncProtocolVersion});
}

/// Codifica el rechazo por token incorrecto o servidor ocupado.
String encodeDenied() => jsonEncode({'type': 'denied'});

/// Codifica un mensaje de error S→C.
String encodeError(String message) {
  return jsonEncode({'type': 'error', 'message': message});
}

/// Codifica un payload completo C→S.
String encodePayload(SyncPayload payload) {
  return jsonEncode({
    'type': 'payload',
    'json': payload.json,
    'deviceId': payload.deviceId,
    'exportedAtMs': payload.exportedAtMs,
  });
}

/// Parsea y valida un mensaje `payload` C→S.
///
/// Lanza [FormatException] con un mensaje apto para el usuario si el mensaje
/// no es válido, está incompleto o su `json` interno no es un objeto JSON.
SyncPayload parsePayload(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    throw const FormatException('Mensaje inválido.');
  }
  if (decoded is! Map) {
    throw const FormatException('Mensaje inválido.');
  }
  final map = Map<String, dynamic>.from(decoded);
  if (map['type'] != 'payload') {
    throw const FormatException('Mensaje inesperado.');
  }
  final jsonText = map['json'];
  final deviceId = map['deviceId'];
  final exportedAtMs = map['exportedAtMs'];
  if (jsonText is! String ||
      jsonText.trim().isEmpty ||
      deviceId is! String ||
      exportedAtMs is! int) {
    throw const FormatException('El contenido recibido está incompleto.');
  }
  try {
    final inner = jsonDecode(jsonText);
    if (inner is! Map) {
      throw const FormatException();
    }
  } catch (_) {
    throw const FormatException('El contenido recibido no es válido.');
  }
  return SyncPayload(
    json: jsonText,
    deviceId: deviceId,
    exportedAtMs: exportedAtMs,
  );
}

/// Codifica un ack S→C con el resultado del merge.
String encodeAck(ImportReport report) {
  return jsonEncode({
    'type': 'ack',
    'report': {
      'inserted': report.inserted,
      'updated': report.updated,
      'skipped': report.skipped,
      if (report.duplicateSkipped != 0)
        'duplicateSkipped': report.duplicateSkipped,
      if (report.errors.isNotEmpty) 'errors': report.errors,
    },
  });
}

/// Parsea una respuesta `ack` S→C.
ImportReport parseAck(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    throw const FormatException('Respuesta inválida.');
  }
  if (decoded is! Map) {
    throw const FormatException('Respuesta inválida.');
  }
  final map = Map<String, dynamic>.from(decoded);
  if (map['type'] != 'ack') {
    throw const FormatException('Respuesta inesperada del otro dispositivo.');
  }
  final rawReport = map['report'];
  if (rawReport is! Map) {
    throw const FormatException(
      'El otro dispositivo envió una confirmación inválida.',
    );
  }
  final report = Map<String, dynamic>.from(rawReport);
  final errors = <String>[];
  final rawErrors = report['errors'];
  if (rawErrors is List) {
    for (final item in rawErrors) {
      if (item is String) errors.add(item);
    }
  }
  return ImportReport(
    inserted: _readInt(report['inserted']),
    updated: _readInt(report['updated']),
    skipped: _readInt(report['skipped']),
    duplicateSkipped: _readInt(report['duplicateSkipped']),
    errors: errors,
  );
}

/// Parsea una respuesta de control S→C (`ok`, `denied`, `error`, `ack`).
SyncReply parseReply(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      return const SyncReply(
        type: 'error',
        message: 'Respuesta inesperada del otro dispositivo.',
      );
    }
    final map = Map<String, dynamic>.from(decoded);
    final type = map['type'];
    if (type is! String) {
      return const SyncReply(
        type: 'error',
        message: 'Respuesta inesperada del otro dispositivo.',
      );
    }
    final protocol = map['protocol'];
    final message = map['message'];
    return SyncReply(
      type: type,
      protocol: protocol is int ? protocol : null,
      message: message is String && message.trim().isNotEmpty
          ? message.trim()
          : null,
    );
  } catch (_) {
    return const SyncReply(
      type: 'error',
      message: 'Respuesta inesperada del otro dispositivo.',
    );
  }
}

int _readInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return 0;
}

import 'dart:convert';

/// Datos que viajan entre dos dispositivos durante una transferencia LAN.
///
/// `json` es el resultado de `SyncService.exportAll()` (formato v1). Los blobs
/// internos ya viajan cifrados con la master key del perfil; no se incluye la
/// master key ni el PIN. Ver TODO de seguridad en `sync_controller.dart`.
class SyncPayload {
  final String json;
  final String deviceId;
  final int exportedAtMs;

  const SyncPayload({
    required this.json,
    required this.deviceId,
    required this.exportedAtMs,
  });
}

/// Error de sincronización LAN con un mensaje apto para mostrar al usuario.
class SyncException implements Exception {
  final String userMessage;

  const SyncException(this.userMessage);

  @override
  String toString() => 'SyncException: $userMessage';
}

/// Contenido del código QR que muestra el dispositivo receptor.
///
/// Formato: `{"v":1,"host":"192.168.1.42","port":54321,"token":"482917"}`.
class LanQrPayload {
  static const int version = 1;
  static final RegExp _tokenPattern = RegExp(r'^\d{6}$');

  final String host;
  final int port;
  final String token;

  const LanQrPayload({
    required this.host,
    required this.port,
    required this.token,
  });

  Map<String, dynamic> toJson() => {
    'v': version,
    'host': host,
    'port': port,
    'token': token,
  };

  String encode() => jsonEncode(toJson());

  /// Parsea y valida el JSON leído de un QR. Devuelve `null` si es inválido.
  static LanQrPayload? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      if (map['v'] != version) return null;
      final host = map['host'];
      final port = map['port'];
      final token = map['token'];
      if (host is! String || host.trim().isEmpty || host.contains(' ')) {
        return null;
      }
      if (port is! int || port <= 0 || port > 65535) return null;
      if (token is! String || !_tokenPattern.hasMatch(token)) return null;
      return LanQrPayload(host: host.trim(), port: port, token: token);
    } catch (_) {
      return null;
    }
  }
}

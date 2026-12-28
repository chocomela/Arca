import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

const String deviceIdPreferenceKey = 'device_id';

/// Devuelve un identificador de dispositivo estable para esta instalación.
/// Si aún no existe, genera un UUID v4 y lo persiste en SharedPreferences.
Future<String> getOrCreateDeviceId() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(deviceIdPreferenceKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing;
    }
    final created = const Uuid().v4();
    await prefs.setString(deviceIdPreferenceKey, created);
    return created;
  } catch (_) {
    // En entornos sin almacenamiento persistente (p. ej. pruebas unitarias)
    // se devuelve un identificador efímero para no interrumpir la exportación.
    return const Uuid().v4();
  }
}

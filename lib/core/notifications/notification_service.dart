// lib/core/notifications/notification_service.dart
// Notificaciones locales de vencimiento para programaciones activas.
//
// Cada programación activa con `dayOfMonth != null` genera un recordatorio
// mensual a las 9:00 (hora local) con id = 1000000 + scheduledItemId.

import 'dart:async';
import 'dart:io' show Platform;

import 'package:drift/drift.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../features/profiles/profile_controller.dart';
import '../database/app_database.dart';
import '../encryption/profile_session.dart';

/// Adaptador del plugin nativo para poder sustituirlo en pruebas.
abstract class NotificationGateway {
  Future<void> initialize();

  Future<bool> requestPermissions();

  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required bool repeatMonthly,
  });

  Future<void> cancel(int id);
}

class FlutterLocalNotificationsGateway implements NotificationGateway {
  FlutterLocalNotificationsGateway({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const String channelId = 'due_reminders';
  static const String channelName = 'Recordatorios de vencimiento';
  static const String channelDescription =
      'Avisos de vencimiento de gastos e ingresos programados';

  @override
  Future<void> initialize() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );
    await _plugin.initialize(settings);
    await _createChannelIfSupported();
  }

  Future<void> _createChannelIfSupported() async {
    if (!Platform.isAndroid) return;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.defaultImportance,
      ),
    );
  }

  @override
  Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? false;
    }
    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final granted = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return true;
  }

  @override
  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required bool repeatMonthly,
  }) async {
    final tzDate = scheduledDate is tz.TZDateTime
        ? scheduledDate
        : tz.TZDateTime.from(scheduledDate, tz.local);
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tzDate,
      NotificationDetails(
        android: const AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: repeatMonthly
          ? DateTimeComponents.dayOfMonthAndTime
          : null,
      payload: 'scheduled_item_$id',
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id);
}

typedef ProfileSessionResolver = ProfileSession? Function(int profileId);

class NotificationService {
  NotificationService({
    required this.db,
    required this.sessionResolver,
    this.prefs,
    NotificationGateway? gateway,
    DateTime Function()? now,
  }) : _gateway = gateway ?? FlutterLocalNotificationsGateway(),
       _now = now ?? DateTime.now;

  static const int notificationIdOffset = 1000000;
  static const int reminderHour = 9;
  static const String reminderTitle = 'Recordatorio';

  static const String _enabledPrefKey = 'notifications_enabled';
  static const String _trackedProfilesKey = 'notifications_tracked_profiles';

  static String _scheduledIdsKey(int profileId) =>
      'notifications_scheduled_ids_$profileId';

  final AppDatabase db;
  final ProfileSessionResolver sessionResolver;

  /// Preferencias persistentes (se inyectan al arrancar en `main.dart`).
  /// Si es null (pruebas) se usa un almacenamiento en memoria del servicio.
  final SharedPreferences? prefs;

  final NotificationGateway _gateway;
  final DateTime Function() _now;

  final Map<String, Object> _memoryPrefs = {};
  Future<void>? _initFuture;
  bool _initialized = false;
  bool _enabledLoaded = false;
  bool _enabledCache = true;

  Future<void> initialize() {
    if (_initialized) return Future.value();
    return _initFuture ??= _doInitialize();
  }

  Future<void> _doInitialize() async {
    _ensureTimezone();
    try {
      await _gateway.initialize();
    } catch (_) {
      // Sin plugin nativo (tests/escritorio) la app sigue funcionando.
    }
    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    await initialize();
    try {
      return await _gateway.requestPermissions();
    } catch (_) {
      return false;
    }
  }

  Future<bool> areNotificationsEnabled() async {
    if (_enabledLoaded) return _enabledCache;
    bool? stored;
    final prefs = this.prefs;
    if (prefs != null) {
      try {
        stored = prefs.getBool(_enabledPrefKey);
      } catch (_) {
        stored = null;
      }
    }
    stored ??= _memoryPrefs[_enabledPrefKey] as bool?;
    _enabledCache = stored ?? true;
    _enabledLoaded = true;
    return _enabledCache;
  }

  /// Activa o desactiva globalmente las notificaciones de vencimiento.
  /// Devuelve `true` si la preferencia quedó activa (permiso concedido).
  Future<bool> setNotificationsEnabled(
    bool enabled, {
    required int profileId,
  }) async {
    await initialize();
    if (!enabled) {
      await _storeBool(_enabledPrefKey, false);
      _enabledCache = false;
      _enabledLoaded = true;
      final tracked = await _readTrackedProfiles();
      tracked.add(profileId);
      for (final id in tracked) {
        await cancelProfileNotifications(id);
      }
      await _writeTrackedProfiles(tracked);
      return false;
    }

    bool granted;
    try {
      granted = await requestPermissions();
    } catch (_) {
      granted = false;
    }
    if (!granted) {
      await _storeBool(_enabledPrefKey, false);
      _enabledCache = false;
      _enabledLoaded = true;
      return false;
    }
    await _storeBool(_enabledPrefKey, true);
    _enabledCache = true;
    _enabledLoaded = true;
    await syncProfileNotifications(profileId);
    return true;
  }

  /// Sincroniza al abrir la app con una sesión activa y cancela los
  /// recordatorios de cualquier perfil previamente rastreado que ya no está
  /// activo (QA-1 B3).
  Future<void> syncActiveProfile(int? profileId) async {
    await initialize();
    if (profileId == null) {
      await cancelAllReminders();
      return;
    }
    final tracked = await _readTrackedProfiles();
    final stale = tracked.where((id) => id != profileId).toList();
    for (final id in stale) {
      await cancelProfileNotifications(id);
      tracked.remove(id);
    }
    if (stale.isNotEmpty) {
      await _writeTrackedProfiles(tracked);
    }
    if (await areNotificationsEnabled()) {
      await requestPermissions();
    }
    await syncProfileNotifications(profileId);
  }

  /// Cancela las notificaciones previas del perfil y agenda las programaciones
  /// activas con día del mes definido.
  Future<void> syncProfileNotifications(int profileId) async {
    try {
      await initialize();
      final enabled = await areNotificationsEnabled();

      final rows =
          await (db.select(db.scheduledItems)..where(
                (s) => s.profileId.equals(profileId) & s.deletedAt.isNull(),
              ))
              .get();
      final previousIds = await _readScheduledIds(profileId);
      final idsToCancel = <int>{...previousIds, for (final row in rows) row.id};
      for (final itemId in idsToCancel) {
        await _cancelSafe(notificationIdOffset + itemId);
      }

      if (!enabled) {
        await _writeScheduledIds(profileId, const []);
        return;
      }

      final session = sessionResolver(profileId);
      if (session == null ||
          session.isDisposed ||
          session.profileId != profileId) {
        await _writeScheduledIds(profileId, const []);
        return;
      }

      final scheduledIds = <int>[];
      for (final item in rows) {
        if (!item.isActive) continue;
        final day = item.dayOfMonth;
        if (day == null) continue;

        String name;
        try {
          name = await session.decryptString(item.encryptedName);
        } catch (_) {
          continue;
        }

        try {
          await _gateway.scheduleDailyReminder(
            id: notificationIdOffset + item.id,
            title: reminderTitle,
            body: name,
            scheduledDate: nextReminderOccurrence(day),
            repeatMonthly: true,
          );
          scheduledIds.add(item.id);
        } catch (_) {
          // Si una notificación falla, continúa con las demás.
        }
      }

      await _writeScheduledIds(profileId, scheduledIds);
      final tracked = await _readTrackedProfiles()
        ..add(profileId);
      await _writeTrackedProfiles(tracked);
    } catch (_) {
      // No interrumpir la app por errores del sistema de notificaciones.
    }
  }

  /// Cancela todos los recordatorios de todos los perfiles rastreados y limpia
  /// el registro persistido. Se invoca al bloquear/cerrar la sesión.
  Future<void> cancelAllReminders({int? profileId}) async {
    try {
      await initialize();
      final tracked = await _readTrackedProfiles();
      if (profileId != null) tracked.add(profileId);
      for (final id in tracked) {
        await cancelProfileNotifications(id);
      }
      await _writeTrackedProfiles(<int>{});
    } catch (_) {
      // No interrumpir el bloqueo por errores de plataforma.
    }
  }

  Future<void> cancelProfileNotifications(int profileId) async {
    try {
      await initialize();
      final rows =
          await (db.select(db.scheduledItems)..where(
                (s) => s.profileId.equals(profileId) & s.deletedAt.isNull(),
              ))
              .get();
      final previousIds = await _readScheduledIds(profileId);
      final ids = <int>{...previousIds, for (final row in rows) row.id};
      for (final itemId in ids) {
        await _cancelSafe(notificationIdOffset + itemId);
      }
      await _writeScheduledIds(profileId, const []);
    } catch (_) {
      // Ignora errores de plataforma.
    }
  }

  /// Próxima fecha local a las 9:00 para el día indicado (si ya pasó, el mes
  /// siguiente). Si el día no existe en el mes, se usa el último día de ese mes.
  DateTime nextReminderOccurrence(int dayOfMonth) {
    _ensureTimezone();
    final now = _now().toLocal();
    var year = now.year;
    var month = now.month;
    var day = _clampDay(year, month, dayOfMonth);
    var candidate = DateTime(year, month, day, reminderHour);
    if (!candidate.isAfter(now)) {
      month += 1;
      if (month > 12) {
        month = 1;
        year += 1;
      }
      day = _clampDay(year, month, dayOfMonth);
      candidate = DateTime(year, month, day, reminderHour);
    }
    return tz.TZDateTime(
      tz.local,
      candidate.year,
      candidate.month,
      candidate.day,
      reminderHour,
    );
  }

  int _clampDay(int year, int month, int dayOfMonth) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    return dayOfMonth.clamp(1, daysInMonth);
  }

  Future<void> _cancelSafe(int id) async {
    try {
      await _gateway.cancel(id);
    } catch (_) {
      // Ignora errores de plataforma.
    }
  }

  void _ensureTimezone() {
    if (!tz.timeZoneDatabase.isInitialized) {
      tzdata.initializeTimeZones();
    }
    try {
      // Si ya fue inicializada, la lectura de tz.local no lanza error.
      tz.local;
      return;
    } catch (_) {
      // Continúa para asignar la zona local.
    }

    tz.Location? selected;
    final now = DateTime.now();
    final locations = tz.timeZoneDatabase.locations;
    selected = locations[now.timeZoneName];
    if (selected == null) {
      final offset = now.timeZoneOffset;
      for (final location in locations.values) {
        final localNow = tz.TZDateTime.now(location);
        if (localNow.timeZoneOffset == offset && localNow.isUtc == now.isUtc) {
          selected = location;
          break;
        }
      }
    }
    tz.setLocalLocation(selected ?? tz.UTC);
  }

  Future<void> _storeBool(String key, bool value) async {
    _memoryPrefs[key] = value;
    final prefs = this.prefs;
    if (prefs == null) return;
    try {
      await prefs.setBool(key, value);
    } catch (_) {
      // Mantiene el valor en memoria.
    }
  }

  Future<List<int>> _readScheduledIds(int profileId) =>
      _readIntList(_scheduledIdsKey(profileId));

  Future<void> _writeScheduledIds(int profileId, List<int> ids) {
    return _writeIntList(_scheduledIdsKey(profileId), ids);
  }

  Future<Set<int>> _readTrackedProfiles() async {
    final values = await _readIntList(_trackedProfilesKey);
    return values.toSet();
  }

  Future<void> _writeTrackedProfiles(Set<int> ids) {
    return _writeIntList(_trackedProfilesKey, ids.toList()..sort());
  }

  Future<List<int>> _readIntList(String key) async {
    List<String>? stored;
    final prefs = this.prefs;
    if (prefs != null) {
      try {
        stored = prefs.getStringList(key);
      } catch (_) {
        stored = null;
      }
    }
    stored ??= _memoryPrefs[key] as List<String>?;
    if (stored == null) return const [];
    return stored.map(int.tryParse).whereType<int>().toList();
  }

  Future<void> _writeIntList(String key, List<int> values) async {
    final encoded = values.map((e) => e.toString()).toList();
    _memoryPrefs[key] = encoded;
    final prefs = this.prefs;
    if (prefs == null) return;
    try {
      await prefs.setStringList(key, encoded);
    } catch (_) {
      // Mantiene el valor en memoria.
    }
  }
}

/// Preferencias persistentes globales. En `main.dart` se sobrescribe con la
/// instancia real de SharedPreferences; en pruebas queda null y el servicio
/// usa memoria.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final db = ref.watch(databaseProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  return NotificationService(
    db: db,
    prefs: prefs,
    sessionResolver: (profileId) {
      final state = ref.read(profileControllerProvider);
      final session = state.session;
      if (session == null ||
          session.isDisposed ||
          session.profileId != profileId) {
        return null;
      }
      return session;
    },
  );
});

final notificationsEnabledProvider =
    AsyncNotifierProvider<NotificationsEnabledController, bool>(
      NotificationsEnabledController.new,
    );

class NotificationsEnabledController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final service = ref.watch(notificationServiceProvider);
    await service.initialize();
    return service.areNotificationsEnabled();
  }

  Future<bool> setEnabled(bool enabled, {required int profileId}) async {
    final service = ref.read(notificationServiceProvider);
    final granted = await service.setNotificationsEnabled(
      enabled,
      profileId: profileId,
    );
    state = AsyncData(granted);
    return granted;
  }
}

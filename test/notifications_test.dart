import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/notifications/notification_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ScheduledCall {
  final int id;
  final String title;
  final String body;
  final DateTime scheduledDate;
  final bool repeatMonthly;

  const _ScheduledCall({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledDate,
    required this.repeatMonthly,
  });
}

class _FakeGateway implements NotificationGateway {
  final List<_ScheduledCall> calls = [];
  final Map<int, _ScheduledCall> active = {};
  final List<int> cancelled = [];
  bool permissionResult = true;
  int permissionRequests = 0;
  int initializeCalls = 0;

  @override
  Future<void> initialize() async {
    initializeCalls++;
  }

  @override
  Future<bool> requestPermissions() async {
    permissionRequests++;
    return permissionResult;
  }

  @override
  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required bool repeatMonthly,
  }) async {
    final call = _ScheduledCall(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      repeatMonthly: repeatMonthly,
    );
    calls.add(call);
    active[id] = call;
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    active.remove(id);
  }
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<FinancesRepository> createAndUnlockRepo() async {
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'Tester', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    return container.read(financesRepositoryProvider)!;
  }

  Future<SharedPreferences> loadPrefs() => SharedPreferences.getInstance();

  NotificationService buildService({
    required _FakeGateway gateway,
    required SharedPreferences prefs,
    DateTime? now,
  }) {
    return NotificationService(
      db: db,
      prefs: prefs,
      gateway: gateway,
      now: () => now ?? DateTime(2026, 12, 5, 10),
      sessionResolver: (profileId) {
        final session = container.read(profileControllerProvider).session;
        if (session == null || session.profileId != profileId) return null;
        return session;
      },
    );
  }

  test(
    'agenda fijo del día 15 a las 9:00 con id offset y body descifrado',
    () async {
      final repo = await createAndUnlockRepo();
      final profileId = repo.session.profileId!;
      final bank = (await repo.listBanks()).single;

      final itemId = await repo.createScheduledItem(
        kind: 'fixed_expense',
        bankId: bank.id,
        name: 'Internet',
        amountCents: 3000,
        dayOfMonth: 15,
      );

      // Un programado sin día del mes no debe agendar notificación.
      await repo.createScheduledItem(
        kind: 'installment',
        bankId: bank.id,
        name: 'Nevera',
        amountCents: 1000,
        totalInstallments: 3,
        startDate: DateTime(2026, 12, 1),
      );

      final gateway = _FakeGateway();
      final service = buildService(gateway: gateway, prefs: await loadPrefs());
      await service.syncProfileNotifications(profileId);

      expect(gateway.calls, hasLength(1));
      final call = gateway.calls.single;
      expect(call.id, NotificationService.notificationIdOffset + itemId);
      expect(call.title, 'Recordatorio');
      expect(call.body, 'Internet');
      expect(call.repeatMonthly, isTrue);
      expect(call.scheduledDate.year, 2026);
      expect(call.scheduledDate.month, 12);
      expect(call.scheduledDate.day, 15);
      expect(call.scheduledDate.hour, 9);
      expect(call.scheduledDate.minute, 0);
    },
  );

  test('no agenda inactivos; cambiar día reagenda, borrar cancela', () async {
    final repo = await createAndUnlockRepo();
    final profileId = repo.session.profileId!;
    final bank = (await repo.listBanks()).single;

    final itemId = await repo.createScheduledItem(
      kind: 'fixed_expense',
      bankId: bank.id,
      name: 'Internet',
      amountCents: 3000,
      dayOfMonth: 15,
    );

    final prefs = await loadPrefs();
    final gateway = _FakeGateway();
    final service = buildService(gateway: gateway, prefs: prefs);
    final expectedId = NotificationService.notificationIdOffset + itemId;

    await service.syncProfileNotifications(profileId);
    expect(gateway.active[expectedId]?.scheduledDate.day, 15);

    // Cambiar el día reagenda: cancela la anterior y programa la nueva.
    await repo.updateScheduledItem(itemId, dayOfMonth: 20);
    await service.syncProfileNotifications(profileId);
    expect(gateway.cancelled, contains(expectedId));
    expect(gateway.active, hasLength(1));
    expect(gateway.active[expectedId]?.scheduledDate.day, 20);
    expect(gateway.calls.last.scheduledDate.day, 20);

    // Desactivar el programado elimina la notificación.
    await repo.setScheduledItemActive(itemId, false);
    await service.syncProfileNotifications(profileId);
    expect(gateway.active, isEmpty);

    // Reactivar y luego borrar la cancela definitivamente.
    await repo.setScheduledItemActive(itemId, true);
    await service.syncProfileNotifications(profileId);
    expect(gateway.active[expectedId]?.scheduledDate.day, 20);

    await repo.deleteScheduledItem(itemId);
    await service.syncProfileNotifications(profileId);
    expect(gateway.active, isEmpty);
  });

  test(
    'la programación persiste al reabrir la app con SharedPreferences',
    () async {
      final repo = await createAndUnlockRepo();
      final profileId = repo.session.profileId!;
      final bank = (await repo.listBanks()).single;
      final itemId = await repo.createScheduledItem(
        kind: 'fixed_expense',
        bankId: bank.id,
        name: 'Internet',
        amountCents: 3000,
        dayOfMonth: 15,
      );
      final expectedId = NotificationService.notificationIdOffset + itemId;

      final firstGateway = _FakeGateway();
      final firstService = buildService(
        gateway: firstGateway,
        prefs: await loadPrefs(),
      );
      await firstService.syncProfileNotifications(profileId);
      expect(firstGateway.active[expectedId], isNotNull);

      // Simula cierre y reapertura: nueva instancia de servicio y de gateway,
      // pero las mismas SharedPreferences persistidas.
      final reopenedGateway = _FakeGateway();
      final reopenedPrefs = await loadPrefs();
      expect(
        reopenedPrefs.getStringList('notifications_scheduled_ids_$profileId'),
        contains(itemId.toString()),
      );

      final reopenedService = NotificationService(
        db: db,
        prefs: reopenedPrefs,
        gateway: reopenedGateway,
        now: () => DateTime(2026, 12, 6, 10),
        sessionResolver: (profileId) {
          final session = container.read(profileControllerProvider).session;
          if (session == null || session.profileId != profileId) return null;
          return session;
        },
      );
      await reopenedService.syncActiveProfile(profileId);
      expect(reopenedGateway.active[expectedId]?.body, 'Internet');
      expect(reopenedGateway.active[expectedId]?.scheduledDate.day, 15);
      expect(reopenedGateway.active[expectedId]?.scheduledDate.hour, 9);
    },
  );

  test('toggle global desactiva y cancela; persiste al reabrir', () async {
    final repo = await createAndUnlockRepo();
    final profileId = repo.session.profileId!;
    final bank = (await repo.listBanks()).single;
    final itemId = await repo.createScheduledItem(
      kind: 'fixed_expense',
      bankId: bank.id,
      name: 'Internet',
      amountCents: 3000,
      dayOfMonth: 15,
    );
    final expectedId = NotificationService.notificationIdOffset + itemId;

    final prefs = await loadPrefs();
    final gateway = _FakeGateway();
    final service = buildService(gateway: gateway, prefs: prefs);
    await service.syncProfileNotifications(profileId);
    expect(gateway.active, hasLength(1));

    final turnedOff = await service.setNotificationsEnabled(
      false,
      profileId: profileId,
    );
    expect(turnedOff, isFalse);
    expect(gateway.active, isEmpty);
    expect(await service.areNotificationsEnabled(), isFalse);

    // Reabrir con las mismas preferencias mantiene el toggle apagado.
    final reopenedPrefs = await loadPrefs();
    final reopened = buildService(
      gateway: _FakeGateway(),
      prefs: reopenedPrefs,
    );
    expect(await reopened.areNotificationsEnabled(), isFalse);

    // Activar de nuevo pide permiso y agenda.
    final onGateway = _FakeGateway();
    final onService = buildService(gateway: onGateway, prefs: prefs);
    final turnedOn = await onService.setNotificationsEnabled(
      true,
      profileId: profileId,
    );
    expect(turnedOn, isTrue);
    expect(onGateway.permissionRequests, greaterThanOrEqualTo(1));
    expect(onGateway.active[expectedId], isNotNull);
  });

  test(
    'sin permiso no queda activado y proxima fecha respeta hora y mes',
    () async {
      final repo = await createAndUnlockRepo();
      final profileId = repo.session.profileId!;
      final prefs = await loadPrefs();
      final gateway = _FakeGateway()..permissionResult = false;
      final service = buildService(
        gateway: gateway,
        prefs: prefs,
        now: DateTime(2026, 12, 15, 8),
      );

      final applied = await service.setNotificationsEnabled(
        true,
        profileId: profileId,
      );
      expect(applied, isFalse);
      expect(await service.areNotificationsEnabled(), isFalse);

      final sameDay = service.nextReminderOccurrence(15);
      expect(sameDay.year, 2026);
      expect(sameDay.month, 12);
      expect(sameDay.day, 15);
      expect(sameDay.hour, 9);

      final nextMonth = service.nextReminderOccurrence(10);
      expect(nextMonth.year, 2027);
      expect(nextMonth.month, 1);
      expect(nextMonth.day, 10);
      expect(nextMonth.hour, 9);
    },
  );
}

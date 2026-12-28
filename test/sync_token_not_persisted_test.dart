import 'dart:convert';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/sync/device_id.dart';
import 'package:arca/core/sync/lan_sync_server.dart';
import 'package:arca/core/sync/sync_payload.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/sync_controller.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const serverToken = '482917';

  late AppDatabase db;
  late ProviderContainer container;
  late FinancesRepository repo;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        localLanIpResolverProvider.overrideWith(
          (ref) =>
              () async => '127.0.0.1',
        ),
        lanSyncServerFactoryProvider.overrideWith(
          (ref) =>
              (bindAddress) =>
                  LanSyncServer(token: serverToken, bindAddress: bindAddress),
        ),
      ],
    );
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'Tester', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
    final bank = await repo.createBank(
      name: 'Banesco',
      currency: 'USD',
      initialBalanceCents: 50000,
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      amountCents: 1250,
      date: DateTime(2026, 12, 5),
      description: 'Compra de prueba',
      note: 'Nota de prueba',
    );
  });

  tearDown(() async {
    await container.read(syncControllerProvider.notifier).stopServer();
    container.dispose();
    await db.close();
  });

  test('el token de 6 dígitos de LanSyncServer no aparece en export .finanzas ni en disco', () async {
    final sync = container.read(syncControllerProvider.notifier);
    await sync.startServer();
    expect(container.read(syncControllerProvider).serverToken, serverToken);

    // 1. exportAll (JSON que viaja en SyncPayload) no contiene el token.
    final json = await repo.exportAll();
    expect(json.contains(serverToken), isFalse);
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded.containsKey('token'), isFalse);
    expect(decoded.containsKey('serverToken'), isFalse);
    expect(jsonEncode(decoded).contains(serverToken), isFalse);

    // 2. Archivo .finanzas cifrado: ni en claro ni descifrado contiene el token.
    final bytes = await repo.exportToEncryptedBytes();
    expect(
      utf8.decode(bytes, allowMalformed: true).contains(serverToken),
      isFalse,
    );
    final decrypted = await repo.session.decryptString(bytes);
    expect(decrypted.contains(serverToken), isFalse);

    // 3. El SyncPayload solo lleva json/deviceId/exportedAtMs, sin token.
    final payload = SyncPayload(
      json: json,
      deviceId: await getOrCreateDeviceId(),
      exportedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    expect(payload.json.contains(serverToken), isFalse);
    expect(payload.deviceId.contains(serverToken), isFalse);
    expect(payload.exportedAtMs.toString().contains(serverToken), isFalse);

    // 4. SyncState.token no se serializa a disco: SharedPreferences solo
    // guarda el device_id (si acaso) y ningún valor contiene el token.
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      expect(key.contains(serverToken), isFalse);
      expect('${prefs.get(key)}'.contains(serverToken), isFalse);
    }
    expect(
      prefs.getKeys().every(
        (key) => key == deviceIdPreferenceKey || !key.contains('token'),
      ),
      isTrue,
    );
  });
}

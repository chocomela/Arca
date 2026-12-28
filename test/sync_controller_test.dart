import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/sync/lan_sync_server.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/sync_controller.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Device {
  final AppDatabase db;
  final ProviderContainer container;
  final int profileId;

  _Device({required this.db, required this.container, required this.profileId});

  FinancesRepository get repo => container.read(financesRepositoryProvider)!;

  SyncController get sync => container.read(syncControllerProvider.notifier);

  SyncState get syncState => container.read(syncControllerProvider);

  Future<void> dispose() async {
    await sync.stopServer();
    container.dispose();
    await db.close();
  }
}

void main() {
  final devices = <_Device>[];

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  tearDown(() async {
    for (final device in devices) {
      await device.dispose();
    }
    devices.clear();
  });

  Future<_Device> createDevice({
    String name = 'Sync LAN',
    String? serverToken,
  }) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        localLanIpResolverProvider.overrideWith(
          (ref) =>
              () async => '127.0.0.1',
        ),
        if (serverToken != null)
          lanSyncServerFactoryProvider.overrideWith(
            (ref) =>
                (bindAddress) =>
                    LanSyncServer(token: serverToken, bindAddress: bindAddress),
          ),
      ],
    );
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: name, pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    final device = _Device(
      db: db,
      container: container,
      profileId: created.profileId,
    );
    devices.add(device);
    return device;
  }

  /// Vincula el perfil de [target] con la misma identidad y master key que
  /// [source] (simula que ambos dispositivos tienen el mismo perfil).
  Future<void> linkProfile(_Device source, _Device target) async {
    final row = await (source.db.select(
      source.db.profiles,
    )..where((p) => p.id.equals(source.profileId))).getSingle();
    await (target.db.update(
      target.db.profiles,
    )..where((p) => p.id.equals(target.profileId))).write(
      ProfilesCompanion(
        uuid: Value(row.uuid),
        encryptedRecoveryCode: Value(row.encryptedRecoveryCode),
        salt: Value(row.salt),
        pinHash: Value(row.pinHash),
        encryptedMasterKeyWithPin: Value(row.encryptedMasterKeyWithPin),
        recoverySalt: Value(row.recoverySalt),
        recoveryCodeHash: Value(row.recoveryCodeHash),
        encryptedMasterKeyWithRecovery: Value(
          row.encryptedMasterKeyWithRecovery,
        ),
      ),
    );
    final ctrl = target.container.read(profileControllerProvider.notifier);
    ctrl.lock();
    await ctrl.unlockWithPin(profileId: target.profileId, pin: '123456');
  }

  Future<void> clearSeededData(_Device device) async {
    await device.db.delete(device.db.transactions).go();
    await device.db.delete(device.db.templates).go();
    await device.db.delete(device.db.scheduledItems).go();
    await device.db.delete(device.db.categories).go();
    await device.db.delete(device.db.banks).go();
  }

  Future<void> waitFor(bool Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('La condición no se cumplió a tiempo.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  test('startServer publica IP, puerto y token de 6 dígitos', () async {
    final device = await createDevice();

    await device.sync.startServer();
    final state = device.syncState;

    expect(state.serverRunning, isTrue);
    expect(state.serverIp, '127.0.0.1');
    expect(state.serverPort, isNotNull);
    expect(int.parse(state.serverPort!), greaterThan(0));
    expect(state.serverToken, matches(RegExp(r'^\d{6}$')));
    expect(state.errorMessage, isNull);
    expect(state.receiving, isFalse);
  });

  test('stopServer libera el estado y detiene el servidor', () async {
    final device = await createDevice();
    await device.sync.startServer();
    final port = int.parse(device.syncState.serverPort!);

    await device.sync.stopServer();
    final state = device.syncState;

    expect(state.serverRunning, isFalse);
    expect(state.serverPort, isNull);
    expect(state.serverToken, isNull);
    expect(state.serverIp, isNull);
    expect(state.receiving, isFalse);
    expect(state.errorMessage, isNull);

    // El servidor ya no atiende en ese puerto.
    await expectLater(
      device.container
          .read(syncControllerProvider.notifier)
          .sendTo(
            host: '127.0.0.1',
            port: port,
            token: state.serverToken ?? '123456',
          ),
      completes,
    );
    expect(device.syncState.lastReport, isNull);
  });

  test(
    'envío por LAN completo entre dos dispositivos con el mismo perfil',
    () async {
      final a = await createDevice(name: 'Receptor', serverToken: '482917');
      final b = await createDevice(name: 'Emisor');
      await linkProfile(a, b);
      await clearSeededData(a);
      // Los datos semilla de B se cifraron con su clave anterior a vincularse.
      await clearSeededData(b);

      // El emisor B tiene los datos que el receptor A (vacío) debe recibir.
      final bank = await b.repo.createBank(
        name: 'Banesco LAN',
        currency: 'USD',
        initialBalanceCents: 50000,
      );
      final comida = await b.repo.createCategory(
        name: 'Comida',
        direction: 'expense',
      );
      await b.repo.createTransaction(
        direction: 'expense',
        bankId: bank.id,
        categoryId: comida.id,
        amountCents: 2500,
        date: DateTime.now(),
        description: 'Mercado LAN',
      );

      await a.sync.startServer();
      final serverState = a.syncState;
      expect(serverState.serverRunning, isTrue);
      expect(serverState.serverToken, '482917');

      // Token incorrecto → error visible en el emisor, server sigue vivo.
      await b.sync.sendTo(
        host: '127.0.0.1',
        port: int.parse(serverState.serverPort!),
        token: '000000',
      );
      expect(b.syncState.errorMessage, 'Código incorrecto');
      expect(b.syncState.lastReport, isNull);
      expect(a.syncState.serverRunning, isTrue);

      // Token correcto → se fusionan los datos y ambos reciben reporte.
      await b.sync.sendTo(
        host: '127.0.0.1',
        port: int.parse(serverState.serverPort!),
        token: serverState.serverToken!,
      );

      expect(b.syncState.errorMessage, isNull);
      final sendReport = b.syncState.lastReport;
      expect(sendReport, isNotNull);
      expect(sendReport!.inserted, greaterThan(0));
      expect(sendReport.updated, 0);
      expect(sendReport.skipped, 0);
      expect(sendReport.errors, isEmpty);

      await waitFor(() => a.syncState.lastReport != null);
      final receiveReport = a.syncState.lastReport!;
      expect(receiveReport.inserted, sendReport.inserted);
      expect(receiveReport.updated, 0);
      expect(receiveReport.skipped, 0);
      expect(receiveReport.errors, isEmpty);

      final banksA = await a.repo.listBanks();
      expect(banksA.any((x) => x.name == 'Banesco LAN'), isTrue);
      final txsA = await a.repo.listTransactions(limit: 100);
      expect(txsA.any((t) => t.description == 'Mercado LAN'), isTrue);

      await a.sync.stopServer();
      expect(a.syncState.serverRunning, isFalse);
    },
  );

  test(
    'detectLocalLanIp funciona con dart:io puro sin network_info_plus',
    () async {
      final ip = await detectLocalLanIp();
      if (ip != null) {
        expect(ip, isNotEmpty);
        expect(ip, isNot('127.0.0.1'));
        expect(RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(ip), isTrue);
      }
    },
  );
}

import 'dart:convert';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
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

  Future<void> dispose() async {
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

  Future<_Device> createDevice({String name = 'Sync'}) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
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

  Future<String> profileUuid(_Device device) async {
    final row = await (device.db.select(
      device.db.profiles,
    )..where((p) => p.id.equals(device.profileId))).getSingle();
    return row.uuid;
  }

  /// Simula un segundo dispositivo con el mismo perfil y master key.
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

  Future<Map<String, dynamic>> exportPayload(_Device device) async {
    return jsonDecode(await device.repo.exportAll()) as Map<String, dynamic>;
  }

  int totalRows(Map<String, dynamic> payload) {
    return [
      'banks',
      'categories',
      'scheduledItems',
      'templates',
      'transactions',
    ].fold<int>(0, (sum, key) => sum + (payload[key] as List).length);
  }

  List<String> allUuids(Map<String, dynamic> payload) {
    final uuids = <String>[];
    for (final key in [
      'banks',
      'categories',
      'scheduledItems',
      'templates',
      'transactions',
    ]) {
      for (final row in payload[key] as List) {
        uuids.add((row as Map<String, dynamic>)['uuid'] as String);
      }
    }
    return uuids;
  }

  Set<String> uuidSet(Map<String, dynamic> payload, String key) {
    return {
      for (final row in payload[key] as List)
        (row as Map<String, dynamic>)['uuid'] as String,
    };
  }

  test(
    'export A → import B replica el mismo set de datos con UUIDs únicos',
    () async {
      final a = await createDevice(name: 'Dispositivo A');
      final b = await createDevice(name: 'Dispositivo B');

      final bank = await a.repo.createBank(
        name: 'Banesco',
        currency: 'USD',
        initialBalanceCents: 50000,
      );
      final categories = await a.repo.listCategories(direction: 'expense');
      final comida = categories.firstWhere((c) => c.name == 'Comida');
      await a.repo.createScheduledItem(
        kind: 'fixed_expense',
        bankId: bank.id,
        categoryId: comida.id,
        name: 'Internet',
        amountCents: 3000,
        dayOfMonth: 5,
      );
      await a.repo.createTemplate(
        name: 'Cafe',
        direction: 'expense',
        bankId: bank.id,
        categoryId: comida.id,
        amountCents: 500,
        description: 'cafe',
      );
      await a.repo.createTransaction(
        direction: 'expense',
        bankId: bank.id,
        categoryId: comida.id,
        amountCents: 2500,
        date: DateTime.now(),
        description: 'Mercado',
      );

      final exportA = await a.repo.exportAll();
      final payloadA = jsonDecode(exportA) as Map<String, dynamic>;
      final profileUuidA = payloadA['profileUuid'] as String;
      expect(await profileUuid(a), profileUuidA);

      await linkProfile(a, b);
      await clearSeededData(b);

      final report = await b.repo.importMerge(exportA);
      expect(report.errors, isEmpty);
      expect(report.inserted, totalRows(payloadA));
      expect(report.updated, 0);
      expect(report.skipped, 0);

      final payloadB = await exportPayload(b);
      expect(payloadB['profileUuid'], profileUuidA);
      for (final key in [
        'banks',
        'categories',
        'scheduledItems',
        'templates',
        'transactions',
      ]) {
        expect(
          uuidSet(payloadB, key),
          uuidSet(payloadA, key),
          reason: '$key debe coincidir entre dispositivos',
        );
      }

      final uuids = allUuids(payloadB);
      expect(uuids.length, uuids.toSet().length);

      // Los datos descifrados y listados en B coinciden con los de A.
      expect(
        (await b.repo.listBanks()).map((e) => e.name).toSet(),
        (await a.repo.listBanks()).map((e) => e.name).toSet(),
      );
      expect(
        (await b.repo.listTransactions(limit: 100))
            .map((e) => e.description)
            .toSet(),
        (await a.repo.listTransactions(limit: 100))
            .map((e) => e.description)
            .toSet(),
      );

      // Reimportar el mismo archivo no duplica ni actualiza nada.
      final second = await b.repo.importMerge(exportA);
      expect(second.errors, isEmpty);
      expect(second.inserted, 0);
      expect(second.updated, 0);
      expect(second.skipped, totalRows(payloadA));
    },
  );

  test('merge conserva los datos locales de B y añade los de A', () async {
    final a = await createDevice(name: 'Dispositivo A');
    final b = await createDevice(name: 'Dispositivo B');
    await linkProfile(a, b);
    // Los datos semilla de B se cifraron con su clave anterior a vincularse.
    await clearSeededData(b);

    final bankA = await a.repo.createBank(
      name: 'Banco A',
      currency: 'USD',
      initialBalanceCents: 10000,
    );
    final catsA = await a.repo.listCategories(direction: 'expense');
    final comidaA = catsA.firstWhere((c) => c.name == 'Comida');
    await a.repo.createTransaction(
      direction: 'expense',
      bankId: bankA.id,
      categoryId: comidaA.id,
      amountCents: 1111,
      date: DateTime.now(),
      description: 'Gasto A',
    );

    final bankB = await b.repo.createBank(
      name: 'Banco B',
      currency: 'USD',
      initialBalanceCents: 20000,
    );
    final catB = await b.repo.createCategory(
      name: 'Comida B',
      direction: 'expense',
    );
    await b.repo.createTransaction(
      direction: 'expense',
      bankId: bankB.id,
      categoryId: catB.id,
      amountCents: 2222,
      date: DateTime.now(),
      description: 'Gasto B',
    );

    final exportA = await a.repo.exportAll();
    final payloadA = jsonDecode(exportA) as Map<String, dynamic>;

    final report = await b.repo.importMerge(exportA);
    expect(report.errors, isEmpty);
    expect(report.inserted, totalRows(payloadA));
    expect(report.skipped, 0);

    final banksB = await b.repo.listBanks();
    expect(banksB.any((x) => x.name == 'Banco B'), isTrue);
    expect(banksB.any((x) => x.name == 'Banco A'), isTrue);

    final txB = await b.repo.listTransactions(limit: 100);
    expect(txB.any((t) => t.description == 'Gasto B'), isTrue);
    expect(txB.any((t) => t.description == 'Gasto A'), isTrue);

    final payloadB = await exportPayload(b);
    final uuids = allUuids(payloadB);
    expect(uuids.length, uuids.toSet().length);
    // Los UUIDs locales de B siguen presentes tras la fusión.
    expect(
      uuidSet(payloadB, 'banks').containsAll(uuidSet(payloadA, 'banks')),
      isTrue,
    );

    // Reimportar A no pierde los datos locales de B.
    final second = await b.repo.importMerge(exportA);
    expect(second.errors, isEmpty);
    expect(second.inserted, 0);
    expect(second.updated, 0);
    expect(second.skipped, totalRows(payloadA));
    expect((await b.repo.listBanks()).any((x) => x.name == 'Banco B'), isTrue);
    expect(
      (await b.repo.listTransactions(limit: 100))
          .any((t) => t.description == 'Gasto B'),
      isTrue,
    );
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FinancesRepository repo;
  late int profileId;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'Tester', pin: '123456');
    profileId = created.profileId;
    await ctrl.unlockWithPin(profileId: profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<Map<String, dynamic>> exportPayload() async {
    return jsonDecode(await repo.exportAll()) as Map<String, dynamic>;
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

  Future<
    ({
      BankAccount bank,
      FinanceCategory category,
      FinanceTransaction tx,
      String txUuid,
    })
  >
  seedRichData() async {
    final bank = await repo.createBank(
      name: 'Banesco',
      currency: 'USD',
      initialBalanceCents: 100000,
    );
    final categories = await repo.listCategories(direction: 'expense');
    final comida = categories.firstWhere((c) => c.name == 'Comida');
    await repo.createTemplate(
      name: 'Cafe',
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 500,
      description: 'cafe',
      note: 'nota',
    );
    await repo.createScheduledItem(
      kind: 'fixed_expense',
      bankId: bank.id,
      categoryId: comida.id,
      name: 'Internet',
      amountCents: 3000,
      dayOfMonth: 5,
    );
    final tx = await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 1234,
      date: DateTime.now(),
      description: 'Almuerzo',
      note: 'nota del almuerzo',
    );
    final row = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(tx.id))).getSingle();
    return (bank: bank, category: comida, tx: tx, txUuid: row.uuid);
  }

  test(
    'exportAll genera JSON v1 con UUIDs, referencias y blobs cifrados',
    () async {
      final data = await seedRichData();
      final payload = await exportPayload();
      final profileRow = await (db.select(
        db.profiles,
      )..where((p) => p.id.equals(profileId))).getSingle();

      expect(payload['version'], 1);
      expect(payload['exportedAt'], isA<String>());
      expect(payload['deviceId'], isA<String>());
      expect(payload['profileUuid'], profileRow.uuid);
      expect(payload.containsKey('salt'), isFalse);
      expect(payload.containsKey('pinHash'), isFalse);

      for (final key in [
        'banks',
        'categories',
        'scheduledItems',
        'templates',
        'transactions',
      ]) {
        expect(payload[key], isA<List>(), reason: '$key debe ser una lista');
        for (final row in payload[key] as List) {
          final map = row as Map<String, dynamic>;
          expect(map.containsKey('id'), isFalse);
          expect(map.containsKey('profileId'), isFalse);
          expect(map['uuid'], isA<String>());
          expect((map['uuid'] as String).isNotEmpty, isTrue);
          expect(map['updatedAt'], isA<String>());
        }
      }

      final txJson = (payload['transactions'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((row) => row['uuid'] == data.txUuid);
      expect(txJson['bankUuid'], isNotNull);
      expect(txJson['categoryUuid'], isNotNull);
      expect(txJson['direction'], 'expense');
      expect(txJson['amountCents'], 1234);
      expect(txJson['encryptedDescription'], isA<String>());
      expect((txJson['encryptedDescription'] as String).isNotEmpty, isTrue);
      expect(
        base64Decode(txJson['encryptedDescription'] as String),
        isNotEmpty,
      );
      expect(
        (txJson['encryptedDescription'] as String).contains('Almuerzo'),
        isFalse,
      );
    },
  );

  test(
    'exportToEncryptedBytes produce un blob no vacío y reimportable',
    () async {
      await seedRichData();
      final payload = await exportPayload();
      final bytes = await repo.exportToEncryptedBytes();

      expect(bytes, isA<Uint8List>());
      expect(bytes, isNotEmpty);
      expect(payload['version'], 1);
      expect(
        utf8.decode(bytes, allowMalformed: true).contains('"version"'),
        isFalse,
      );

      final report = await repo.importFromEncryptedBytes(bytes);
      expect(report.inserted, 0);
      expect(report.updated, 0);
      expect(report.skipped, totalRows(payload));
      expect(report.errors, isEmpty);
    },
  );

  test('importMerge de JSON idéntico salta todas las entidades', () async {
    await seedRichData();
    final payload = await exportPayload();
    final report = await repo.importMerge(jsonEncode(payload));

    expect(report.inserted, 0);
    expect(report.updated, 0);
    expect(report.skipped, totalRows(payload));
    expect(report.errors, isEmpty);
  });

  test(
    'importMerge actualiza movimiento si el archivo es más reciente',
    () async {
      final data = await seedRichData();
      final payload = await exportPayload();
      final txJson = (payload['transactions'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((row) => row['uuid'] == data.txUuid);
      txJson['updatedAt'] = DateTime.now()
          .add(const Duration(days: 1))
          .toUtc()
          .toIso8601String();
      txJson['amountCents'] = 9999;

      final report = await repo.importMerge(jsonEncode(payload));
      expect(report.errors, isEmpty);
      expect(report.inserted, 0);
      expect(report.updated, 1);
      expect(report.skipped, totalRows(payload) - 1);

      final list = await repo.listTransactions(limit: 100);
      final updated = list.firstWhere((t) => t.id == data.tx.id);
      expect(updated.amountCents, 9999);
    },
  );

  test('importMerge salta movimiento si el archivo es más viejo', () async {
    final data = await seedRichData();
    final payload = await exportPayload();
    final txJson = (payload['transactions'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((row) => row['uuid'] == data.txUuid);
    txJson['updatedAt'] = DateTime.now()
        .subtract(const Duration(days: 2))
        .toUtc()
        .toIso8601String();
    txJson['amountCents'] = 7777;

    final report = await repo.importMerge(jsonEncode(payload));
    expect(report.errors, isEmpty);
    expect(report.inserted, 0);
    expect(report.updated, 0);
    expect(report.skipped, totalRows(payload));

    final list = await repo.listTransactions(limit: 100);
    final unchanged = list.firstWhere((t) => t.id == data.tx.id);
    expect(unchanged.amountCents, 1234);
  });

  test('importMerge inserta movimiento con UUID nuevo', () async {
    final data = await seedRichData();
    final payload = await exportPayload();
    final transactions = (payload['transactions'] as List)
        .cast<Map<String, dynamic>>();
    final base = transactions.firstWhere((row) => row['uuid'] == data.txUuid);
    final copy = Map<String, dynamic>.from(base);
    copy['uuid'] = '00000000-0000-4000-8000-000000000001';
    copy['updatedAt'] = DateTime.now()
        .add(const Duration(minutes: 5))
        .toUtc()
        .toIso8601String();
    copy['amountCents'] = 4321;
    copy['periodKey'] = null;
    copy['installmentNumber'] = null;
    copy['scheduledItemUuid'] = null;
    transactions.add(copy);

    final report = await repo.importMerge(jsonEncode(payload));
    expect(report.errors, isEmpty);
    expect(report.inserted, 1);
    expect(report.updated, 0);
    expect(report.skipped, totalRows(payload) - 1);

    final list = await repo.listTransactions(limit: 100);
    expect(list.where((t) => t.amountCents == 4321), hasLength(1));
  });

  test(
    'importMerge aplica soft delete si deletedAt del archivo es más reciente',
    () async {
      final data = await seedRichData();
      final payload = await exportPayload();
      final txJson = (payload['transactions'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((row) => row['uuid'] == data.txUuid);
      final future = DateTime.now()
          .add(const Duration(days: 1))
          .toUtc()
          .toIso8601String();
      txJson['updatedAt'] = future;
      txJson['deletedAt'] = future;

      final report = await repo.importMerge(jsonEncode(payload));
      expect(report.errors, isEmpty);
      expect(report.updated, 1);

      final visible = await repo.listTransactions(limit: 100);
      expect(visible.any((t) => t.id == data.tx.id), isFalse);

      final raw = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(data.tx.id))).getSingle();
      expect(raw.deletedAt, isNotNull);

      final reExported = await exportPayload();
      final txReExported = (reExported['transactions'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((row) => row['uuid'] == data.txUuid);
      expect(txReExported['deletedAt'], isNotNull);
    },
  );

  test(
    'deleteTransaction y restore usan soft delete sin borrar filas',
    () async {
      final data = await seedRichData();
      final token = await repo.deleteTransaction(data.tx.id);

      final raw = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(data.tx.id))).getSingle();
      expect(raw.deletedAt, isNotNull);
      expect(
        (await repo.listTransactions(limit: 100))
            .any((t) => t.id == data.tx.id),
        isFalse,
      );

      final restored = await repo.restoreDeletedTransactions(token);
      expect(restored.any((t) => t.id == data.tx.id), isTrue);
      expect(
        (await repo.listTransactions(limit: 100))
            .any((t) => t.id == data.tx.id),
        isTrue,
      );
    },
  );

  test('importMerge rechaza archivo de otro perfil', () async {
    await seedRichData();
    final payload = await exportPayload();
    payload['profileUuid'] = '00000000-0000-4000-8000-000000000099';

    await expectLater(
      repo.importMerge(jsonEncode(payload)),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'userMessage',
          contains('Este archivo pertenece a otro perfil'),
        ),
      ),
    );
  });
}

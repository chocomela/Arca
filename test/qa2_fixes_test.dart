import 'dart:convert';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/security/biometric_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBiometricService extends BiometricService {
  final Map<int, Uint8List> stored = {};

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> hasStoredKey(int profileId) async =>
      stored.containsKey(profileId);

  @override
  Future<void> storeMasterKey(int profileId, Uint8List bytes) async {
    stored[profileId] = Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List?> retrieveMasterKey(int profileId) async {
    final value = stored[profileId];
    return value == null ? null : Uint8List.fromList(value);
  }

  @override
  Future<void> deleteMasterKey(int profileId) async => stored.remove(profileId);

  @override
  Future<void> clearAll() async => stored.clear();

  @override
  Future<bool> authenticate({required String reason}) async => true;
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FinancesRepository repo;
  late _FakeBiometricService fakeBio;
  late int profileId;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    fakeBio = _FakeBiometricService();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        biometricServiceProvider.overrideWithValue(fakeBio),
      ],
    );
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(
      name: 'QA2 Tester',
      pin: '123456',
      profileType: 'business',
    );
    profileId = created.profileId;
    await ctrl.unlockWithPin(profileId: profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test(
    'B2: deleteSale hace soft-delete de líneas y export incluye uuid/deletedAt',
    () async {
      final bank = await repo.createBank(
        name: 'Caja',
        currency: 'USD',
        initialBalanceCents: 0,
      );
      final productId = await repo.createProduct(
        name: 'Mouse',
        costCents: 500,
        priceCents: 1500,
      );
      await repo.addMovement(
        productId: productId,
        type: 'in',
        quantity: 10,
        unitCostCents: 500,
      );
      final created = await repo.createSale(
        bankId: bank.id,
        date: DateTime(2026, 2, 10),
        lines: [(productId: productId, quantity: 2, unitPriceCents: 1500)],
      );

      final linesBefore = await (db.select(
        db.saleLines,
      )..where((l) => l.saleId.equals(created.saleId))).get();
      expect(linesBefore, hasLength(1));
      expect(linesBefore.single.uuid, isNotEmpty);
      expect(linesBefore.single.deletedAt, isNull);

      await repo.deleteSale(created.saleId);

      // Las líneas NO se borran físicamente: quedan con deletedAt != null.
      final linesAfter = await (db.select(
        db.saleLines,
      )..where((l) => l.saleId.equals(created.saleId))).get();
      expect(linesAfter, hasLength(1));
      expect(linesAfter.single.deletedAt, isNotNull);

      // Export incluye uuid, updatedAt y deletedAt en saleLines.
      final exported =
          jsonDecode(await repo.exportAll()) as Map<String, dynamic>;
      final exportedLines = (exported['saleLines'] as List)
          .cast<Map<String, dynamic>>();
      expect(exportedLines.single['uuid'], linesBefore.single.uuid);
      expect(exportedLines.single['deletedAt'], isNotNull);
    },
  );

  test(
    'B2: importMerge aplica LWW por uuid en saleLines y sincroniza borrado',
    () async {
      final bank = await repo.createBank(
        name: 'Caja',
        currency: 'USD',
        initialBalanceCents: 0,
      );
      final productId = await repo.createProduct(
        name: 'Monitor',
        costCents: 10000,
        priceCents: 20000,
      );
      await repo.addMovement(
        productId: productId,
        type: 'in',
        quantity: 5,
        unitCostCents: 10000,
      );
      final created = await repo.createSale(
        bankId: bank.id,
        date: DateTime(2026, 2, 11),
        lines: [(productId: productId, quantity: 1, unitPriceCents: 20000)],
      );

      final exportA = await repo.exportAll();
      final sourceProfile = await (db.select(
        db.profiles,
      )..where((p) => p.id.equals(profileId))).getSingle();

      final db2 = AppDatabase.forTesting(NativeDatabase.memory());
      final container2 = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db2)],
      );
      try {
        final clonedId = await db2.insertProfile(
          ProfilesCompanion.insert(
            name: sourceProfile.name,
            encryptedRecoveryCode: Value(sourceProfile.encryptedRecoveryCode),
            salt: sourceProfile.salt,
            pinHash: sourceProfile.pinHash,
            encryptedMasterKeyWithPin: sourceProfile.encryptedMasterKeyWithPin,
            recoverySalt: sourceProfile.recoverySalt,
            recoveryCodeHash: sourceProfile.recoveryCodeHash,
            encryptedMasterKeyWithRecovery:
                sourceProfile.encryptedMasterKeyWithRecovery,
            profileType: Value(sourceProfile.profileType),
            uuid: Value(sourceProfile.uuid),
          ),
        );
        final ctrl2 = container2.read(profileControllerProvider.notifier);
        await ctrl2.unlockWithPin(profileId: clonedId, pin: '123456');
        final repo2 = container2.read(financesRepositoryProvider)!;

        // Primera sincronización A → B.
        await repo2.importMerge(exportA);
        final bLines1 = await db2.select(db2.saleLines).get();
        expect(bLines1, hasLength(1));
        expect(bLines1.single.deletedAt, isNull);

        // Borrar venta en A y re-sincronizar a B (con timestamp posterior en
        // segundos, ya que Drift serializa DateTime con precisión de segundo).
        await repo.deleteSale(created.saleId);
        final deletedMap =
            jsonDecode(await repo.exportAll()) as Map<String, dynamic>;
        final later = DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 1))
            .toIso8601String();
        for (final s
            in (deletedMap['sales'] as List).cast<Map<String, dynamic>>()) {
          s['updatedAt'] = later;
        }
        for (final l
            in (deletedMap['saleLines'] as List).cast<Map<String, dynamic>>()) {
          l['updatedAt'] = later;
        }
        await repo2.importMerge(jsonEncode(deletedMap));

        final bSales = await db2.select(db2.sales).get();
        expect(bSales.single.deletedAt, isNotNull);
        final bLines2 = await db2.select(db2.saleLines).get();
        expect(bLines2, hasLength(1));
        expect(bLines2.single.deletedAt, isNotNull);
      } finally {
        container2.dispose();
        await db2.close();
      }
    },
  );

  test(
    'B6: importTransactionsFromCsv omite duplicados en segunda importación',
    () async {
      final bank = await repo.createBank(
        name: 'Cuenta CSV',
        currency: 'USD',
        initialBalanceCents: 0,
      );
      const csv =
          'Fecha,Tipo,Monto,Moneda,Banco,Categoria,Descripcion,Nota\n'
          '2026-03-01,expense,12.50,USD,Cuenta CSV,Comida,Almuerzo,nota 1\n'
          '2026-03-02,income,100.00,USD,Cuenta CSV,Sueldo,Pago marzo,\n';

      final r1 = await repo.importTransactionsFromCsv(csv, bankId: bank.id);
      expect(r1.inserted, 2);
      expect(r1.duplicateSkipped, 0);

      final r2 = await repo.importTransactionsFromCsv(csv, bankId: bank.id);
      expect(r2.inserted, 0);
      expect(r2.duplicateSkipped, 2);
      expect(r2.skipped, 2);

      const csvWithOneNew =
          'Fecha,Tipo,Monto,Moneda,Banco,Categoria,Descripcion,Nota\n'
          '2026-03-01,expense,12.50,USD,Cuenta CSV,Comida,Almuerzo,nota 1\n'
          '2026-03-03,expense,5.00,USD,Cuenta CSV,Comida,Cafe,\n';
      final r3 = await repo.importTransactionsFromCsv(
        csvWithOneNew,
        bankId: bank.id,
      );
      expect(r3.inserted, 1);
      expect(r3.duplicateSkipped, 1);
    },
  );

  test(
    'B9: antBudgetSummary normaliza monedas y detecta tasas faltantes',
    () async {
      await (db.update(
        db.profiles,
      )..where((p) => p.id.equals(profileId))).write(
        const ProfilesCompanion(
          preferredCurrency: Value('USD'),
          monthlyAntBudgetCents: Value(10000),
        ),
      );
      final usdBank = await repo.createBank(
        name: 'USD Bank',
        currency: 'USD',
        initialBalanceCents: 0,
      );
      final vesBank = await repo.createBank(
        name: 'VES Bank',
        currency: 'VES',
        initialBalanceCents: 0,
      );
      final month = DateTime(2026, 4, 15);
      await repo.createTransaction(
        direction: 'expense',
        amountCents: 5000, // $50.00
        bankId: usdBank.id,
        date: month,
        isAntExpense: true,
      );
      await repo.createTransaction(
        direction: 'expense',
        amountCents: 500, // Bs 5.00
        bankId: vesBank.id,
        date: month,
        isAntExpense: true,
      );

      // Con tasa VES = 36.5: 5000 + round(500 / 36.5) = 5000 + 14 = 5014 cents.
      final withRate = await repo.antBudgetSummary(
        month,
        ratesPerUsd: const {'USD': 1.0, 'VES': 36.5},
      );
      expect(withRate.hasMissingRate, isFalse);
      expect(withRate.spentCents, 5014);
      expect(withRate.progress, closeTo(5014 / 10000, 0.0001));
      expect(withRate.breakdown, hasLength(2));

      // Sin tasa VES: hasMissingRate = true, progress = null.
      final withoutRate = await repo.antBudgetSummary(
        month,
        ratesPerUsd: const {'USD': 1.0},
      );
      expect(withoutRate.hasMissingRate, isTrue);
      expect(withoutRate.progress, isNull);
    },
  );

  test('B8: unlockWithBiometric rechaza perfil inactivo', () async {
    final ctrl = container.read(profileControllerProvider.notifier);
    await ctrl.enableBiometric();
    ctrl.lock();
    // Esperar a que clearActiveProfiles persista isActive = false.
    await (db.update(db.profiles)..where((p) => p.id.equals(profileId))).write(
      const ProfilesCompanion(isActive: Value(false)),
    );

    await expectLater(
      ctrl.unlockWithBiometric(profileId: profileId),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'userMessage',
          'Este perfil no está activo.',
        ),
      ),
    );
  });

  test('B4: createSale con isPaid=false crea transacción y markSalePaid no la modifica', () async {
    final bank = await repo.createBank(
      name: 'Caja B4',
      currency: 'USD',
      initialBalanceCents: 0,
    );
    final productId = await repo.createProduct(
      name: 'Teclado B4',
      costCents: 1000,
      priceCents: 2500,
    );
    await repo.addMovement(
      productId: productId,
      type: 'in',
      quantity: 3,
      unitCostCents: 1000,
    );

    final created = await repo.createSale(
      bankId: bank.id,
      date: DateTime(2026, 5, 1),
      isPaid: false,
      lines: [(productId: productId, quantity: 2, unitPriceCents: 2500)],
    );
    final txBefore = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(created.transactionId))).getSingle();
    expect(txBefore.amountCents, 5000);

    await repo.markSalePaid(created.saleId);
    final txAfter = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(created.transactionId))).getSingle();
    expect(txAfter.amountCents, txBefore.amountCents);
    expect(txAfter.date, txBefore.date);
  });
}

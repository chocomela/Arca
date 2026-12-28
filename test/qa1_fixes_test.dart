import 'dart:convert';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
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
    final created = await ctrl.createProfile(
      name: 'QA1 Tester',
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
    'B10: systemKey persiste al renombrar y tras export/import .finanzas',
    () async {
      final cats = await repo.listCategories(direction: 'income');
      final ventas = cats.firstWhere((c) => c.name == 'Ventas');

      // Renombrar la categoría de sistema "Ventas" a "Ingresos comerciales".
      await repo.updateCategory(id: ventas.id, name: 'Ingresos comerciales');

      final rowAfterRename = await (db.select(
        db.categories,
      )..where((c) => c.id.equals(ventas.id))).getSingle();
      expect(rowAfterRename.systemKey, 'sales');

      // Crear venta y verificar que reutiliza la categoría renombrada por systemKey.
      final bank = await repo.createBank(
        name: 'Banco Ventas',
        currency: 'USD',
        initialBalanceCents: 0,
      );
      final product = await repo.createProduct(
        name: 'Camisa',
        sku: 'CAM-01',
        costCents: 500,
        priceCents: 1000,
      );
      await repo.addMovement(
        productId: product,
        type: 'in',
        quantity: 5,
        unitCostCents: 500,
      );

      final sale = await repo.createSale(
        bankId: bank.id,
        date: DateTime(2026, 1, 15),
        lines: [(productId: product, quantity: 1, unitPriceCents: 1000)],
      );
      final saleTx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(sale.transactionId))).getSingle();
      expect(saleTx.categoryId, ventas.id);

      // Exportar JSON (.finanzas) e importar en una BD nueva limpia.
      final exported = await repo.exportAll();
      final decoded = jsonDecode(exported) as Map<String, dynamic>;
      final exportedCats = (decoded['categories'] as List)
          .cast<Map<String, dynamic>>();
      final exportedVentas = exportedCats.firstWhere(
        (c) => c['uuid'] == rowAfterRename.uuid,
      );
      expect(exportedVentas['systemKey'], 'sales');

      final sourceProfile = await (db.select(
        db.profiles,
      )..where((p) => p.id.equals(profileId))).getSingle();

      final db2 = AppDatabase.forTesting(NativeDatabase.memory());
      final container2 = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db2)],
      );
      try {
        final clonedProfileId = await db2.insertProfile(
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
        await ctrl2.unlockWithPin(profileId: clonedProfileId, pin: '123456');
        final repo2 = container2.read(financesRepositoryProvider)!;
        await repo2.importMerge(exported);

        final importedRow = await (db2.select(
          db2.categories,
        )..where((c) => c.uuid.equals(rowAfterRename.uuid))).getSingle();
        expect(importedRow.systemKey, 'sales');
      } finally {
        container2.dispose();
        await db2.close();
      }
    },
  );

  test('B1: trigger trg_inv_validate_out bloquea salida sin stock', () async {
    final productId = await repo.createProduct(
      name: 'Teclado',
      costCents: 1000,
      priceCents: 2000,
    );
    await repo.addMovement(
      productId: productId,
      type: 'in',
      quantity: 1,
      unitCostCents: 1000,
    );

    await expectLater(
      db.customStatement(
        'INSERT INTO inventory_movements '
        '(profile_id, uuid, product_id, type, quantity, date) '
        "VALUES (?, 'manual-out-test', ?, 'out', 2, ?)",
        [profileId, productId, DateTime.now().millisecondsSinceEpoch ~/ 1000],
      ),
      throwsA(predicate((e) => e.toString().contains('stock_insufficient'))),
    );
  });

  test(
    'B11: listBanks tolera un blob corrupto y marca decryptionFailed',
    () async {
      final validBank = await repo.createBank(
        name: 'Banco Bueno',
        currency: 'USD',
        initialBalanceCents: 1000,
      );
      final corruptBank = await repo.createBank(
        name: 'Banco Corrupto',
        currency: 'USD',
        initialBalanceCents: 2000,
      );

      await (db.update(
        db.banks,
      )..where((b) => b.id.equals(corruptBank.id))).write(
        BanksCompanion(encryptedName: Value(Uint8List.fromList([1, 2, 3, 4]))),
      );

      final banks = await repo.listBanks();
      final good = banks.firstWhere((b) => b.id == validBank.id);
      final bad = banks.firstWhere((b) => b.id == corruptBank.id);

      expect(good.decryptionFailed, isFalse);
      expect(good.name, 'Banco Bueno');
      expect(bad.decryptionFailed, isTrue);
      expect(bad.name, FinancesRepository.undecryptablePlaceholder);
    },
  );

  test('P2: búsqueda por SKU usa idx_products_sku', () async {
    final plan = await db
        .customSelect(
          'EXPLAIN QUERY PLAN SELECT * FROM products '
          "WHERE sku = 'ABC-123' AND deleted_at IS NULL",
        )
        .get();
    final details = plan.map((r) => r.read<String>('detail')).join(' | ');
    expect(details, contains('idx_products_sku'));
  });
}

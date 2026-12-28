import 'dart:convert';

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
      name: 'Mi Bodega',
      pin: '123456',
      profileType: 'business',
    );
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test(
    'createSupplier cifra name/phone/email/notes y getSupplier descifra',
    () async {
      final id = await repo.createSupplier(
        name: 'Distribuidora X',
        phone: '+58 212-5555555',
        email: 'ventas@dix.com',
        notes: 'Entrega los lunes',
      );

      final row = await (db.select(
        db.suppliers,
      )..where((s) => s.id.equals(id))).getSingle();
      expect(row.uuid, isNotEmpty);
      expect(row.encryptedName, isNotEmpty);
      expect(row.encryptedPhone, isNotNull);
      expect(row.encryptedEmail, isNotNull);
      expect(row.encryptedNotes, isNotNull);

      expect(
        utf8.decode(row.encryptedName, allowMalformed: true),
        isNot(contains('Distribuidora')),
      );
      expect(
        utf8.decode(row.encryptedPhone!, allowMalformed: true),
        isNot(contains('5555555')),
      );
      expect(
        utf8.decode(row.encryptedEmail!, allowMalformed: true),
        isNot(contains('ventas@')),
      );
      expect(
        utf8.decode(row.encryptedNotes!, allowMalformed: true),
        isNot(contains('lunes')),
      );

      final supplier = await repo.getSupplier(id);
      expect(supplier, isNotNull);
      expect(supplier!.name, 'Distribuidora X');
      expect(supplier.phone, '+58 212-5555555');
      expect(supplier.email, 'ventas@dix.com');
      expect(supplier.notes, 'Entrega los lunes');
      expect(supplier.isActive, isTrue);
      expect(supplier.uuid, row.uuid);

      await repo.updateSupplier(
        id,
        name: 'Distribuidora X C.A.',
        phone: '0212-0000000',
        clearNotes: true,
      );
      final updated = await repo.getSupplier(id);
      expect(updated!.name, 'Distribuidora X C.A.');
      expect(updated.phone, '0212-0000000');
      expect(updated.notes, isNull);
      expect(updated.email, 'ventas@dix.com');

      await repo.setSupplierActive(id, false);
      expect((await repo.getSupplier(id))!.isActive, isFalse);
    },
  );

  test(
    'listSuppliers ordena por nombre descifrado ASC y respeta includeInactive',
    () async {
      final zeta = await repo.createSupplier(name: 'Zeta');
      final acme = await repo.createSupplier(name: 'acme');
      final beta = await repo.createSupplier(name: 'Beta');

      var list = (await repo.listSuppliers(includeInactive: true)).items;
      expect(list.map((s) => s.name).toList(), ['acme', 'Beta', 'Zeta']);

      await repo.setSupplierActive(beta, false);
      list = (await repo.listSuppliers()).items;
      expect(list.map((s) => s.id).toList(), [acme, zeta]);

      final all = (await repo.listSuppliers(includeInactive: true)).items;
      expect(all.map((s) => s.id).toList(), [acme, beta, zeta]);
    },
  );

  test('deleteSupplier hace soft-delete y excluye de listados', () async {
    final id = await repo.createSupplier(name: 'Proveedor a borrar');

    await repo.deleteSupplier(id);
    expect(await repo.getSupplier(id), isNull);
    expect((await repo.listSuppliers(includeInactive: true)).items, isEmpty);

    final row = await (db.select(
      db.suppliers,
    )..where((s) => s.id.equals(id))).getSingle();
    expect(row.deletedAt, isNotNull);

    await expectLater(
      repo.deleteSupplier(id),
      throwsA(isA<ProfileException>()),
    );
  });
}

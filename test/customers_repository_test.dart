import 'dart:convert';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' show Variable;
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
    'createCustomer cifra name/phone/email/notes y getCustomer descifra',
    () async {
      final id = await repo.createCustomer(
        name: 'Juan Pérez',
        phone: '+58 412-1234567',
        email: 'juan@example.com',
        notes: 'Cliente frecuente de la bodega',
      );

      final row = await (db.select(
        db.customers,
      )..where((c) => c.id.equals(id))).getSingle();
      expect(row.uuid, isNotEmpty);
      expect(row.encryptedName, isNotEmpty);
      expect(row.encryptedPhone, isNotNull);
      expect(row.encryptedEmail, isNotNull);
      expect(row.encryptedNotes, isNotNull);

      final rawName = utf8.decode(row.encryptedName, allowMalformed: true);
      final rawPhone = utf8.decode(row.encryptedPhone!, allowMalformed: true);
      final rawEmail = utf8.decode(row.encryptedEmail!, allowMalformed: true);
      final rawNotes = utf8.decode(row.encryptedNotes!, allowMalformed: true);
      expect(rawName, isNot(contains('Juan')));
      expect(rawPhone, isNot(contains('412')));
      expect(rawEmail, isNot(contains('juan@')));
      expect(rawNotes, isNot(contains('bodega')));

      final customer = await repo.getCustomer(id);
      expect(customer, isNotNull);
      expect(customer!.name, 'Juan Pérez');
      expect(customer.phone, '+58 412-1234567');
      expect(customer.email, 'juan@example.com');
      expect(customer.notes, 'Cliente frecuente de la bodega');
      expect(customer.isActive, isTrue);
      expect(customer.uuid, row.uuid);

      // Actualización + setActive.
      await repo.updateCustomer(
        id,
        name: 'Juan P.',
        phone: '0414-0000000',
        clearNotes: true,
      );
      final updated = await repo.getCustomer(id);
      expect(updated!.name, 'Juan P.');
      expect(updated.phone, '0414-0000000');
      expect(updated.notes, isNull);
      expect(updated.email, 'juan@example.com');

      await repo.setCustomerActive(id, false);
      expect((await repo.getCustomer(id))!.isActive, isFalse);
    },
  );

  test(
    'listCustomers ordena por nombre descifrado ASC y respeta includeInactive',
    () async {
      final zoe = await repo.createCustomer(name: 'Zoe');
      final ana = await repo.createCustomer(name: 'ana');
      final beto = await repo.createCustomer(name: 'Beto');

      var list = (await repo.listCustomers(includeInactive: true)).items;
      expect(list.map((c) => c.name).toList(), ['ana', 'Beto', 'Zoe']);

      await repo.setCustomerActive(beto, false);
      list = (await repo.listCustomers()).items;
      expect(list.map((c) => c.id).toList(), [ana, zoe]);

      final all = (await repo.listCustomers(includeInactive: true)).items;
      expect(all.map((c) => c.id).toList(), [ana, beto, zoe]);
    },
  );

  test(
    'EXPLAIN QUERY PLAN de listCustomers usa idx_customers_profile_active',
    () async {
      final rows = await db
          .customSelect(
            'EXPLAIN QUERY PLAN SELECT * FROM customers '
            'WHERE profile_id = ? AND deleted_at IS NULL AND is_active = 1',
            variables: [Variable.withInt(1)],
          )
          .get();
      final plan = rows
          .map((row) => row.data['detail']?.toString() ?? '')
          .join('\n');
      expect(plan, contains('idx_customers_profile_active'));
    },
  );

  test('deleteCustomer hace soft-delete y excluye de listados', () async {
    final id = await repo.createCustomer(name: 'Cliente a borrar');

    await repo.deleteCustomer(id);
    expect(await repo.getCustomer(id), isNull);
    expect((await repo.listCustomers(includeInactive: true)).items, isEmpty);

    final row = await (db.select(
      db.customers,
    )..where((c) => c.id.equals(id))).getSingle();
    expect(row.deletedAt, isNotNull);

    await expectLater(
      repo.deleteCustomer(id),
      throwsA(isA<ProfileException>()),
    );
  });
}

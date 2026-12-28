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
  late int profileId;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<FinancesRepository> setupRepo({
    String profileType = 'personal',
    String? businessName,
    String? taxId,
  }) async {
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(
      name: 'Tester',
      pin: '123456',
      profileType: profileType,
      businessName: businessName,
      taxId: taxId,
    );
    profileId = created.profileId;
    await ctrl.unlockWithPin(profileId: profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
    return repo;
  }

  Future<int> comidaCategoryId() async {
    final categories = await repo.listCategories(direction: 'expense');
    return categories.firstWhere((c) => c.name == 'Costo de ventas').id;
  }

  test('createProduct cifra nombre/descripción y devuelve stock 0', () async {
    await setupRepo(profileType: 'business');
    final categoryId = await comidaCategoryId();
    final id = await repo.createProduct(
      name: 'Harina P.A.N.',
      description: 'Bolsa de 1 kg',
      sku: 'HAR-001',
      barcode: '7591234567890',
      categoryId: categoryId,
      costCents: 120,
      priceCents: 180,
      minStock: 5,
      unit: 'kg',
    );

    final row = await (db.select(
      db.products,
    )..where((p) => p.id.equals(id))).getSingle();
    expect(row.encryptedName, isNotEmpty);
    expect(
      utf8.decode(row.encryptedName, allowMalformed: true),
      isNot(contains('Harina')),
    );
    expect(row.encryptedDescription, isNotNull);
    expect(
      utf8.decode(row.encryptedDescription!, allowMalformed: true),
      isNot(contains('Bolsa')),
    );
    expect(row.uuid, isNotEmpty);
    expect(row.profileId, profileId);

    final product = await repo.getProduct(id);
    expect(product, isNotNull);
    expect(product!.name, 'Harina P.A.N.');
    expect(product.description, 'Bolsa de 1 kg');
    expect(product.sku, 'HAR-001');
    expect(product.barcode, '7591234567890');
    expect(product.categoryId, categoryId);
    expect(product.categoryName, 'Costo de ventas');
    expect(product.costCents, 120);
    expect(product.priceCents, 180);
    expect(product.minStock, 5);
    expect(product.unit, 'kg');
    expect(product.isActive, isTrue);
    expect(product.currentStock, 0);

    final listed = (await repo.listProducts()).items;
    expect(listed.length, 1);
    expect(listed.single.currentStock, 0);
    expect(await repo.stockForProduct(id), 0);
    expect(await repo.allStocks(), {id: 0});
    expect(await repo.lowStockProducts(), hasLength(1));
    expect((await repo.lowStockProducts()).single.id, id);
  });

  test('movimientos: entrada 10, salida 3, salida excesiva falla y ajuste -5 se guarda como out', () async {
    await setupRepo(profileType: 'business');
    final productId = await repo.createProduct(
      name: 'Aceite',
      costCents: 300,
      priceCents: 450,
    );
    expect(await repo.stockForProduct(productId), 0);

    final inId = await repo.addMovement(
      productId: productId,
      type: 'in',
      quantity: 10,
      unitCostCents: 250,
      note: 'Compra inicial',
      referenceType: 'purchase',
    );
    expect(await repo.stockForProduct(productId), 10);

    await repo.addMovement(productId: productId, type: 'out', quantity: 3);
    expect(await repo.stockForProduct(productId), 7);
    expect(await repo.allStocks(), {productId: 7});

    await expectLater(
      repo.addMovement(productId: productId, type: 'out', quantity: 8),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'message',
          'Stock insuficiente: hay 7, intentas sacar 8',
        ),
      ),
    );
    expect(await repo.listMovements().then((l) => l.length), 2);

    // Ajuste negativo: delta -5 -> se almacena como type='out' quantity=5.
    final adjustId = await repo.addMovement(
      productId: productId,
      type: 'adjust',
      quantity: -5,
      referenceType: 'adjust',
    );
    expect(await repo.stockForProduct(productId), 2);

    final adjustRow = await (db.select(
      db.inventoryMovements,
    )..where((m) => m.id.equals(adjustId))).getSingle();
    expect(adjustRow.type, 'out');
    expect(adjustRow.quantity, 5);
    expect(adjustRow.deletedAt, isNull);

    // Ajuste positivo -> in.
    final positiveAdjustId = await repo.addMovement(
      productId: productId,
      type: 'adjust',
      quantity: 4,
      referenceType: 'adjust',
    );
    final positiveRow = await (db.select(
      db.inventoryMovements,
    )..where((m) => m.id.equals(positiveAdjustId))).getSingle();
    expect(positiveRow.type, 'in');
    expect(positiveRow.quantity, 4);
    expect(await repo.stockForProduct(productId), 6);

    // Validaciones.
    await expectLater(
      repo.addMovement(productId: productId, type: 'in', quantity: 0),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.addMovement(productId: productId, type: 'invalido', quantity: 1),
      throwsA(isA<ProfileException>()),
    );
    await expectLater(
      repo.addMovement(productId: productId, type: 'adjust', quantity: 0),
      throwsA(isA<ProfileException>()),
    );

    final inMovement = (await repo.listMovements()).firstWhere(
      (m) => m.id == inId,
    );
    expect(inMovement.productName, 'Aceite');
    expect(inMovement.type, 'in');
    expect(inMovement.quantity, 10);
    expect(inMovement.unitCostCents, 250);
    expect(inMovement.note, 'Compra inicial');
  });

  test('orden por nombre descifrado, actualización, inactivos y borrado conserva movimientos', () async {
    await setupRepo(profileType: 'business');
    final zanahoria = await repo.createProduct(name: 'Zanahoria');
    final arroz = await repo.createProduct(name: 'arroz');
    final banana = await repo.createProduct(name: 'Banana');

    final ordered = (await repo.listProducts(includeInactive: true)).items;
    expect(ordered.map((p) => p.name).toList(), [
      'arroz',
      'Banana',
      'Zanahoria',
    ]);

    await repo.addMovement(productId: zanahoria, type: 'in', quantity: 4);

    // Actualizar producto.
    await repo.updateProduct(
      arroz,
      name: 'Arroz Premium',
      priceCents: 990,
      minStock: 3,
      unit: 'liter',
    );
    final updated = await repo.getProduct(arroz);
    expect(updated!.name, 'Arroz Premium');
    expect(updated.priceCents, 990);
    expect(updated.minStock, 3);
    expect(updated.unit, 'l');

    // Desactivar.
    await repo.setProductActive(banana, false);
    expect(
      ((await repo.listProducts()).items).map((p) => p.name),
      isNot(contains('Banana')),
    );
    expect(
      ((await repo.listProducts(
        includeInactive: true,
      )).items).map((p) => p.name),
      contains('Banana'),
    );

    // Borrar (soft-delete): desaparece del listado pero conserva movimientos.
    await repo.deleteProduct(zanahoria);
    expect(await repo.getProduct(zanahoria), isNull);
    expect(
      ((await repo.listProducts(includeInactive: true)).items).map((p) => p.id),
      isNot(contains(zanahoria)),
    );
    final movements = await repo.listMovements();
    expect(movements.length, 1);
    expect(movements.single.productId, zanahoria);
    expect(movements.single.productName, 'Zanahoria');
    expect(movements.single.quantity, 4);

    final row = await (db.select(
      db.products,
    )..where((p) => p.id.equals(zanahoria))).getSingle();
    expect(row.deletedAt, isNotNull);
  });

  test(
    'lowStockProducts filtra activos con minStock > 0 y stock <= mínimo',
    () async {
      await setupRepo(profileType: 'business');
      final low = await repo.createProduct(name: 'Bajo', minStock: 5);
      await repo.addMovement(productId: low, type: 'in', quantity: 5);

      final ok = await repo.createProduct(name: 'Suficiente', minStock: 5);
      await repo.addMovement(productId: ok, type: 'in', quantity: 6);

      final noMinimum = await repo.createProduct(
        name: 'Sin mínimo',
        minStock: 0,
      );

      final inactiveLow = await repo.createProduct(
        name: 'Inactivo',
        minStock: 5,
      );
      await repo.setProductActive(inactiveLow, false);

      final lowList = await repo.lowStockProducts();
      expect(lowList.map((p) => p.id), [low]);
      expect(lowList.single.currentStock, 5);

      final all = (await repo.listProducts(includeInactive: true)).items;
      expect(all.firstWhere((p) => p.id == low).isLowStock, isTrue);
      expect(all.firstWhere((p) => p.id == ok).isLowStock, isFalse);
      expect(all.firstWhere((p) => p.id == noMinimum).isLowStock, isFalse);
    },
  );

  test(
    'listMovements filtra por producto y rango de fechas con orden DESC',
    () async {
      await setupRepo(profileType: 'business');
      final p1 = await repo.createProduct(name: 'Producto 1');
      final p2 = await repo.createProduct(name: 'Producto 2');
      await repo.addMovement(
        productId: p1,
        type: 'in',
        quantity: 1,
        date: DateTime(2026, 1, 10, 10),
      );
      await repo.addMovement(
        productId: p1,
        type: 'in',
        quantity: 2,
        date: DateTime(2026, 2, 10, 10),
      );
      await repo.addMovement(
        productId: p2,
        type: 'in',
        quantity: 3,
        date: DateTime(2026, 2, 15, 10),
      );

      final all = await repo.listMovements();
      expect(all.map((m) => m.quantity).toList(), [3, 2, 1]);

      final onlyP1 = await repo.listMovements(productId: p1);
      expect(onlyP1.map((m) => m.quantity).toList(), [2, 1]);

      final feb = await repo.listMovements(
        from: DateTime(2026, 2, 1),
        to: DateTime(2026, 3, 1),
      );
      expect(feb.map((m) => m.quantity).toList(), [3, 2]);
    },
  );

  test(
    'seed de perfil empresa crea categorías comerciales y sin productos',
    () async {
      await setupRepo(
        profileType: 'business',
        businessName: 'Mi Tienda C.A.',
        taxId: 'J-12345678-9',
      );

      final state = container.read(profileControllerProvider);
      expect(state.activeProfile!.profileType, 'business');
      expect(state.activeProfile!.businessName, 'Mi Tienda C.A.');
      expect(state.activeProfile!.taxId, 'J-12345678-9');

      final banks = await repo.listBanks();
      expect(banks.length, 1);
      expect(banks.single.name, 'Efectivo');
      expect(banks.single.currency, 'VES');

      final incomes = (await repo.listCategories(direction: 'income'))
          .map((c) => c.name)
          .toList();
      expect(incomes, unorderedEquals(['Ventas', 'Otros ingresos']));

      final expenses = (await repo.listCategories(direction: 'expense'))
          .map((c) => c.name)
          .toList();
      expect(
        expenses,
        unorderedEquals([
          'Costo de ventas',
          'Nómina',
          'Alquiler local',
          'Servicios',
          'Impuestos',
          'Marketing',
          'Otros gastos',
        ]),
      );

      expect((await repo.listProducts(includeInactive: true)).items, isEmpty);
    },
  );

  test('seed de perfil personal conserva el catálogo original', () async {
    await setupRepo();
    final state = container.read(profileControllerProvider);
    expect(state.activeProfile!.profileType, 'personal');
    expect(state.activeProfile!.businessName, isNull);
    expect(state.activeProfile!.taxId, isNull);

    final incomes = (await repo.listCategories(direction: 'income'))
        .map((c) => c.name)
        .toList();
    expect(incomes, unorderedEquals(['Sueldo', 'Extra']));

    final expenses = (await repo.listCategories(direction: 'expense'))
        .map((c) => c.name)
        .toList();
    expect(
      expenses,
      unorderedEquals([
        'Comida',
        'Transporte',
        'Ocio',
        'Servicios',
        'Salud',
        'Hormigas',
        'Otros',
      ]),
    );
  });
}

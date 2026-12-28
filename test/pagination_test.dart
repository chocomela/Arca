import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/products_controller.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FinancesRepository repo;
  late int bankId;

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
      name: 'Paginación',
      pin: '123456',
      profileType: 'business',
    );
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
    final bank = await repo.createBank(
      name: 'Caja',
      currency: 'USD',
      initialBalanceCents: 1000000,
    );
    bankId = bank.id;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('listProducts pagina: limit 5 offset 0 -> 5 items/hasMore; offset 15 -> 5/hasMore false', () async {
    for (var i = 0; i < 20; i++) {
      await repo.createProduct(
        name: 'Producto ${i.toString().padLeft(2, '0')}',
        sku: 'SKU-$i',
      );
    }

    final first = await repo.listProducts(limit: 5, offset: 0);
    expect(first.items, hasLength(5));
    expect(first.hasMore, isTrue);

    final last = await repo.listProducts(limit: 5, offset: 15);
    expect(last.items, hasLength(5));
    expect(last.hasMore, isFalse);

    // Sin solapamientos ni huecos entre páginas.
    final ids = <int>{};
    for (var offset = 0; offset < 20; offset += 5) {
      final page = await repo.listProducts(limit: 5, offset: offset);
      expect(page.items, hasLength(5));
      for (final product in page.items) {
        expect(ids.add(product.id), isTrue);
      }
    }
    expect(ids, hasLength(20));
  });

  test('listCustomers pagina con hasMore correcto', () async {
    for (var i = 0; i < 12; i++) {
      await repo.createCustomer(name: 'Cliente $i');
    }
    final p1 = await repo.listCustomers(limit: 5, offset: 0);
    final p2 = await repo.listCustomers(limit: 5, offset: 5);
    final p3 = await repo.listCustomers(limit: 5, offset: 10);
    expect(p1.items, hasLength(5));
    expect(p1.hasMore, isTrue);
    expect(p2.items, hasLength(5));
    expect(p2.hasMore, isTrue);
    expect(p3.items, hasLength(2));
    expect(p3.hasMore, isFalse);
    final ids = {
      ...p1.items.map((c) => c.id),
      ...p2.items.map((c) => c.id),
      ...p3.items.map((c) => c.id),
    };
    expect(ids, hasLength(12));
  });

  test('listSales y listPurchases pagan con hasMore', () async {
    final productId = await repo.createProduct(
      name: 'Aceite',
      costCents: 500,
      priceCents: 1000,
    );
    await repo.addMovement(
      productId: productId,
      type: 'in',
      quantity: 100,
      unitCostCents: 500,
    );
    for (var i = 0; i < 8; i++) {
      await repo.createSale(
        bankId: bankId,
        date: DateTime(2026, 6, i + 1),
        lines: [(productId: productId, quantity: 1, unitPriceCents: 1000)],
      );
      await repo.createPurchase(
        bankId: bankId,
        date: DateTime(2026, 6, i + 1),
        lines: [(productId: productId, quantity: 1, unitCostCents: 500)],
      );
    }

    final sales1 = await repo.listSales(limit: 5, offset: 0);
    final sales2 = await repo.listSales(limit: 5, offset: 5);
    expect(sales1.items, hasLength(5));
    expect(sales1.hasMore, isTrue);
    expect(sales2.items, hasLength(3));
    expect(sales2.hasMore, isFalse);

    final purchases1 = await repo.listPurchases(limit: 5, offset: 0);
    final purchases2 = await repo.listPurchases(limit: 5, offset: 5);
    expect(purchases1.items, hasLength(5));
    expect(purchases1.hasMore, isTrue);
    expect(purchases2.items, hasLength(3));
    expect(purchases2.hasMore, isFalse);
  });

  test('listDebts pagina con hasMore y filtros', () async {
    for (var i = 0; i < 12; i++) {
      await repo.createDebt(
        counterparty: 'Deuda $i',
        direction: i.isEven ? 'i_owe' : 'owed_to_me',
        principalCents: 1000,
      );
    }
    final p1 = await repo.listDebts(limit: 5, offset: 0);
    final p2 = await repo.listDebts(limit: 5, offset: 5);
    final p3 = await repo.listDebts(limit: 5, offset: 10);
    expect(p1.items, hasLength(5));
    expect(p1.hasMore, isTrue);
    expect(p2.items, hasLength(5));
    expect(p2.hasMore, isTrue);
    expect(p3.items, hasLength(2));
    expect(p3.hasMore, isFalse);

    final owed = await repo.listDebts(direction: 'owed_to_me', limit: 3);
    expect(owed.items, hasLength(3));
    expect(owed.hasMore, isTrue);
    expect(owed.items.every((d) => d.direction == 'owed_to_me'), isTrue);
  });

  test(
    'EXPLAIN QUERY PLAN con LIMIT/OFFSET usa índices para productos y clientes',
    () async {
      final productPlan = await db
          .customSelect(
            'EXPLAIN QUERY PLAN SELECT * FROM products '
            'WHERE profile_id = ? AND deleted_at IS NULL '
            'ORDER BY id DESC LIMIT 5 OFFSET 0',
            variables: [Variable.withInt(1)],
          )
          .get();
      final productDetails = productPlan
          .map((r) => r.read<String>('detail'))
          .join(' | ');
      expect(productDetails, contains('idx_products_profile'));

      final customerPlan = await db
          .customSelect(
            'EXPLAIN QUERY PLAN SELECT * FROM customers '
            'WHERE profile_id = ? AND deleted_at IS NULL AND is_active = 1 '
            'ORDER BY id DESC LIMIT 5 OFFSET 0',
            variables: [Variable.withInt(1)],
          )
          .get();
      final customerDetails = customerPlan
          .map((r) => r.read<String>('detail'))
          .join(' | ');
      expect(customerDetails, contains('idx_customers_profile_active'));
    },
  );

  test(
    'ProductsController.loadMore agrega sin duplicar y respeta hasMore',
    () async {
      for (var i = 0; i < ProductsController.pageSize + 5; i++) {
        await repo.createProduct(name: 'P${i.toString().padLeft(3, '0')}');
      }

      final controller = container.read(productsControllerProvider.notifier);
      for (var i = 0; i < 100; i++) {
        final state = container.read(productsControllerProvider);
        if (!state.loading) break;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      var state = container.read(productsControllerProvider);
      expect(state.products, hasLength(ProductsController.pageSize));
      expect(state.hasMore, isTrue);

      await controller.loadMore();
      state = container.read(productsControllerProvider);
      expect(state.products, hasLength(ProductsController.pageSize + 5));
      expect(state.hasMore, isFalse);
      expect(state.loadingMore, isFalse);
      final uniqueIds = state.products.map((p) => p.id).toSet();
      expect(uniqueIds, hasLength(state.products.length));

      // Sin hasMore, loadMore no vuelve a pedir ni duplica.
      await controller.loadMore();
      state = container.read(productsControllerProvider);
      expect(state.products, hasLength(ProductsController.pageSize + 5));
      expect(
        state.products.map((p) => p.id).toSet(),
        hasLength(state.products.length),
      );

      // refresh/loadFirstPage vuelve a la primera página.
      await controller.refresh();
      state = container.read(productsControllerProvider);
      expect(state.products, hasLength(ProductsController.pageSize));
      expect(state.hasMore, isTrue);
    },
  );
}

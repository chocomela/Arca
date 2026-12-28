import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/ui/widgets/amount_field.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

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

  Future<FinancesRepository> createAndUnlockRepo() async {
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'Tester', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    return container.read(financesRepositoryProvider)!;
  }

  test(
    'seed al crear perfil crea Efectivo VES y las 9 categorías iniciales',
    () async {
      final repo = await createAndUnlockRepo();

      final banks = await repo.listBanks();
      expect(banks, hasLength(1));
      expect(banks.single.name, 'Efectivo');
      expect(banks.single.currency, 'VES');

      final incomeCats = await repo.listCategories(direction: 'income');
      expect(incomeCats.map((c) => c.name).toSet(), {'Sueldo', 'Extra'});

      final expenseCats = await repo.listCategories(direction: 'expense');
      expect(expenseCats.map((c) => c.name).toSet(), {
        'Comida',
        'Transporte',
        'Ocio',
        'Servicios',
        'Salud',
        'Hormigas',
        'Otros',
      });
    },
  );

  test(
    'CRUD de bancos, categorías padre/hijo y presupuestos mensuales',
    () async {
      final repo = await createAndUnlockRepo();

      final bank = await repo.createBank(
        name: 'Banesco',
        currency: 'USD',
        initialBalanceCents: 10000,
      );
      expect(bank.currentBalanceCents, 10000);

      final updatedBank = await repo.updateBank(
        id: bank.id,
        name: 'Banesco Principal',
        initialBalanceCents: 15000,
      );
      expect(updatedBank.name, 'Banesco Principal');
      expect(updatedBank.initialBalanceCents, 15000);

      final cats = await repo.listCategories(direction: 'expense');
      final comida = cats.firstWhere((c) => c.name == 'Comida');

      await repo.setCategoryBudget(
        categoryId: comida.id,
        monthlyBudgetCents: 20000,
      );

      final restaurantes = await repo.createCategory(
        name: 'Restaurantes',
        direction: 'expense',
        parentId: comida.id,
      );
      expect(restaurantes.parentId, comida.id);

      final subcats = await repo.listCategories(parentId: comida.id);
      expect(subcats.map((c) => c.name), ['Restaurantes']);

      final now = DateTime.now();
      await repo.createTransaction(
        direction: 'expense',
        bankId: bank.id,
        categoryId: restaurantes.id,
        amountCents: 3600,
        date: now,
        description: 'Almuerzo ejecutivo',
        note: 'Con compañeros',
      );

      // El gasto en subcategoría "Restaurantes" cuenta en el presupuesto de "Comida".
      final progress = await repo.monthlyBudgetProgress(
        repo.session.profileId!,
        now,
      );
      final comidaBudget = progress.firstWhere(
        (p) => p.category.id == comida.id,
      );
      expect(comidaBudget.spentCents, 3600);
      expect(comidaBudget.budgetCents, 20000);
      expect(comidaBudget.clampedProgress, closeTo(0.18, 0.001));

      // Filtrar por categoría padre incluye subcategoría y filtrar por subcategoría funciona.
      final byParent = await repo.listTransactions(
        filters: TransactionFilters(categoryId: comida.id),
      );
      expect(byParent, hasLength(1));

      final bySub = await repo.listTransactions(
        filters: TransactionFilters(categoryId: restaurantes.id),
      );
      expect(bySub, hasLength(1));
      expect(bySub.single.description, 'Almuerzo ejecutivo');
      expect(bySub.single.note, 'Con compañeros');

      await repo.deleteBank(bank.id);
      expect((await repo.listBanks()).any((b) => b.id == bank.id), isFalse);
    },
  );

  test(
    'búsqueda en descripciones cifradas, duplicado y soft-delete + undo',
    () async {
      final repo = await createAndUnlockRepo();
      final bank = (await repo.listBanks()).single;
      final now = DateTime.now();

      final tx1 = await repo.createTransaction(
        direction: 'income',
        bankId: bank.id,
        amountCents: 50000,
        date: now,
        description: 'Quincena diciembre',
      );
      final tx2 = await repo.createTransaction(
        direction: 'expense',
        bankId: bank.id,
        amountCents: 3600,
        date: now,
        description: 'Café con pan',
        isAntExpense: true,
      );

      // Verificar en SQLite que description se guardó cifrada (no contiene texto en claro).
      final rawRows = await db.history(repo.session.profileId!);
      expect(rawRows, hasLength(2));
      for (final raw in rawRows) {
        expect(raw.encryptedDescription, isNotNull);
        expect(
          String.fromCharCodes(raw.encryptedDescription!),
          isNot(contains('Café')),
        );
      }

      // Búsqueda descifrada.
      final found = await repo.listTransactions(
        filters: const TransactionFilters(searchQuery: 'café'),
      );
      expect(found.map((t) => t.id), [tx2.id]);

      // Home restante: 500.00 ingreso - 36.00 gasto = 464.00 (46400 cents).
      final summary = await repo.getHomeSummary(now);
      expect(summary.currencySummaries.single.remainingCents, 46400);

      // Duplicar.
      final dup = await repo.duplicateTransaction(tx2.id);
      expect(dup.id, isNot(tx2.id));
      expect(dup.amountCents, 3600);
      expect(dup.description, 'Café con pan');
      expect(dup.isAntExpense, isTrue);

      // Soft-delete + Undo en bulk.
      final undoToken = await repo.deleteTransactions([tx1.id, dup.id]);
      final afterDelete = await repo.listTransactions();
      expect(afterDelete.map((t) => t.id), [tx2.id]);

      await repo.restoreDeletedTransactions(undoToken);
      final afterRestore = await repo.listTransactions();
      expect(afterRestore, hasLength(3));
    },
  );

  test('plantillas ordenadas por usageCount', () async {
    final repo = await createAndUnlockRepo();
    final bank = (await repo.listBanks()).single;

    final t1 = await repo.createTemplate(
      name: 'Café',
      direction: 'expense',
      bankId: bank.id,
      amountCents: 300,
      isAntExpense: true,
    );
    final t2 = await repo.createTemplate(
      name: 'Pasaje',
      direction: 'expense',
      bankId: bank.id,
      amountCents: 100,
    );

    await repo.incrementTemplateUsage(t2.id);
    await repo.incrementTemplateUsage(t2.id);
    await repo.incrementTemplateUsage(t1.id);

    final list = await repo.listTemplates();
    expect(list.map((t) => t.id).toList(), [t2.id, t1.id]);
    expect(list.first.usageCount, 2);
  });

  test('AmountCalculator evalúa +, -, *, / y paréntesis correctamente', () {
    expect(AmountCalculator.evaluateToCents('12*3'), 3600);
    expect(AmountCalculator.evaluateToCents('(10+5)*2'), 3000);
    expect(AmountCalculator.evaluateToCents('100/4-5.50'), 1950);
    expect(AmountCalculator.evaluateToCents('12,5*2'), 2500);
    expect(AmountCalculator.evaluateToCents('10/0'), isNull);
    expect(AmountCalculator.evaluateToCents('(12+3'), isNull);
  });
}

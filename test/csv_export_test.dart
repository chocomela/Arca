import 'dart:convert';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:csv/csv.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _expectedHeader =
    'fecha,tipo,monto,moneda,banco,categoria,descripcion,nota';

String _ymd(DateTime date) {
  final local = date.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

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
    final created = await ctrl.createProfile(name: 'Tester', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<String> seedAndExport() async {
    final bank = await repo.createBank(
      name: 'Banesco',
      currency: 'USD',
      initialBalanceCents: 100000,
    );
    final categories = await repo.listCategories();
    final comida = categories.firstWhere((c) => c.name == 'Comida');
    final sueldo = categories.firstWhere((c) => c.name == 'Sueldo');
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, 15);

    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 1250,
      date: thisMonth,
      description: 'Mercado, "central"',
      note: 'Nota con salto\nde línea',
    );
    await repo.createTransaction(
      direction: 'income',
      bankId: bank.id,
      categoryId: sueldo.id,
      amountCents: 500000,
      date: thisMonth,
      description: 'Sueldo quincenal',
      note: 'Nómina',
    );
    final deleted = await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 9999,
      date: thisMonth,
      description: 'No debe aparecer',
    );
    await repo.deleteTransaction(deleted.id);

    return repo.exportTransactionsToCsv();
  }

  test('empieza con BOM UTF-8', () async {
    final csv = await seedAndExport();
    expect(csv.startsWith('\uFEFF'), isTrue);
    final bytes = utf8.encode(csv);
    expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
  });

  test('header exacto y perfil vacío solo con encabezado', () async {
    final csv = await repo.exportTransactionsToCsv();
    expect(csv.startsWith('\uFEFF'), isTrue);

    final content = csv.substring(1);
    final lines = content.split('\r\n');
    expect(lines, hasLength(1));
    expect(lines.first, _expectedHeader);
  });

  test(
    'contiene filas correctas con escaping de comas, comillas y saltos',
    () async {
      final csv = await seedAndExport();
      expect(csv.startsWith('\uFEFF'), isTrue);
      final content = csv.substring(1);
      final lines = content.split('\r\n');
      expect(lines.first, _expectedHeader);

      // Escaping RFC 4180 en el texto crudo.
      expect(content, contains('"Mercado, ""central"""'));
      expect(content, contains('"Nota con salto\nde línea"'));

      final parsed = const CsvToListConverter(
        eol: '\r\n',
        shouldParseNumbers: false,
        convertEmptyTo: '',
      ).convert<String>(content);

      // Header + 2 movimientos (el eliminado no aparece).
      expect(parsed, hasLength(3));
      expect(parsed.first.join(','), _expectedHeader);

      final rowsByDesc = {for (final row in parsed.skip(1)) row[6]: row};

      final now = DateTime.now();
      final expectedDate = _ymd(DateTime(now.year, now.month, 15));

      final mercado = rowsByDesc['Mercado, "central"']!;
      expect(mercado[0], expectedDate);
      expect(mercado[1], 'expense');
      expect(mercado[2], '12.50');
      expect(mercado[3], 'USD');
      expect(mercado[4], 'Banesco');
      expect(mercado[5], 'Comida');
      expect(mercado[7], 'Nota con salto\nde línea');

      final sueldo = rowsByDesc['Sueldo quincenal']!;
      expect(sueldo[1], 'income');
      expect(sueldo[2], '5000.00');
      expect(sueldo[5], 'Sueldo');
      expect(sueldo[7], 'Nómina');

      // Filas soft-deleted no aparecen.
      expect(rowsByDesc.containsKey('No debe aparecer'), isFalse);
      expect(content, isNot(contains('No debe aparecer')));
    },
  );

  test('respeta el rango [from, to)', () async {
    final bank = await repo.createBank(name: 'Efectivo', currency: 'USD');
    final cats = await repo.listCategories(direction: 'expense');
    final comida = cats.firstWhere((c) => c.name == 'Comida');
    final now = DateTime.now();

    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 1000,
      date: DateTime(now.year, now.month - 2, 10),
      description: 'Hace dos meses',
    );
    await repo.createTransaction(
      direction: 'expense',
      bankId: bank.id,
      categoryId: comida.id,
      amountCents: 2000,
      date: DateTime(now.year, now.month, 10),
      description: 'Este mes',
    );

    final csv = await repo.exportTransactionsToCsv(
      from: DateTime(now.year, now.month, 1),
      to: DateTime(now.year, now.month + 1, 1),
    );
    expect(csv, contains('Este mes'));
    expect(csv, isNot(contains('Hace dos meses')));
  });
}

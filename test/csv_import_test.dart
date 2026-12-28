import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _header = [
  'fecha',
  'tipo',
  'monto',
  'moneda',
  'banco',
  'categoria',
  'descripcion',
  'nota',
];

String _escape(String field, String delimiter) {
  final needsQuotes =
      field.contains(delimiter) ||
      field.contains('"') ||
      field.contains('\n') ||
      field.contains('\r');
  if (!needsQuotes) return field;
  return '"${field.replaceAll('"', '""')}"';
}

String _buildCsv(
  List<List<String>> rows, {
  String delimiter = ',',
  bool bom = true,
}) {
  final lines = <String>[
    _header.map((f) => _escape(f, delimiter)).join(delimiter),
    for (final row in rows)
      row.map((f) => _escape(f, delimiter)).join(delimiter),
  ];
  return '${bom ? '\uFEFF' : ''}${lines.join('\r\n')}';
}

List<String> _row({
  String fecha = '2026-01-15',
  String tipo = 'expense',
  String monto = '12.50',
  String moneda = 'USD',
  String banco = 'Banesco',
  String categoria = 'Comida',
  String descripcion = '',
  String nota = '',
}) => [fecha, tipo, monto, moneda, banco, categoria, descripcion, nota];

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
    final created = await ctrl.createProfile(name: 'Tester', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    repo = container.read(financesRepositoryProvider)!;
    final bank = await repo.createBank(
      name: 'Banesco',
      currency: 'USD',
      initialBalanceCents: 100000,
    );
    bankId = bank.id;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<List<Transaction>> txRows() async {
    final rows = await (db.select(
      db.transactions,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    return rows;
  }

  test('CSV válido importa todas las filas', () async {
    final csv = _buildCsv([
      _row(
        fecha: '2026-01-15',
        tipo: 'expense',
        monto: '12.50',
        moneda: 'VES', // se ignora
        banco: 'Otro banco', // se ignora
        categoria: 'Comida',
        descripcion: 'Mercado, "central"',
        nota: 'Nota con ñ y tilde',
      ),
      _row(
        fecha: '2026-01-20',
        tipo: 'income',
        monto: '1500.00',
        categoria: 'Sueldo',
        descripcion: 'Sueldo enero',
        nota: '',
      ),
      _row(
        fecha: '2026-01-25',
        tipo: 'expense',
        monto: '7.5',
        categoria: 'Comida',
        descripcion: 'Café',
        nota: 'Antojo',
      ),
    ]);

    final report = await repo.importTransactionsFromCsv(csv, bankId: bankId);

    expect(report.inserted, 3);
    expect(report.updated, 0);
    expect(report.skipped, 0);
    expect(report.errors, isEmpty);

    final txs = await repo.listTransactions(limit: 100);
    expect(txs, hasLength(3));

    final byDesc = {for (final tx in txs) tx.description: tx};

    final mercado = byDesc['Mercado, "central"']!;
    expect(mercado.bankId, bankId); // banco/moneda del CSV ignorados
    expect(mercado.direction, 'expense');
    expect(mercado.amountCents, 1250);
    expect(mercado.date.year, 2026);
    expect(mercado.date.month, 1);
    expect(mercado.date.day, 15);
    expect(mercado.note, 'Nota con ñ y tilde');
    expect(mercado.isAntExpense, isFalse);
    expect(mercado.scheduledItemId, isNull);
    expect(mercado.installmentNumber, isNull);
    expect(mercado.periodKey, isNull);

    final sueldo = byDesc['Sueldo enero']!;
    expect(sueldo.direction, 'income');
    expect(sueldo.amountCents, 150000);
    expect(sueldo.note, isNull);
    expect(sueldo.periodKey, '2026-01');
    expect(sueldo.isAntExpense, isFalse);
    expect(sueldo.scheduledItemId, isNull);
    expect(sueldo.installmentNumber, isNull);

    final cafe = byDesc['Café']!;
    expect(cafe.amountCents, 750);

    // UUID nuevos, updatedAt y deletedAt nulos.
    final rows = await txRows();
    expect(rows.map((r) => r.uuid).toSet(), hasLength(3));
    expect(rows.every((r) => r.uuid.isNotEmpty), isTrue);
    expect(rows.every((r) => r.deletedAt == null), isTrue);
  });

  test('CSV con una fila mala: skipped=1, errors.size=1 y resto OK', () async {
    final csv = _buildCsv([
      _row(descripcion: 'Buena 1'),
      _row(fecha: 'no-es-fecha', descripcion: 'Mala fecha'),
      _row(descripcion: 'Buena 2'),
    ]);

    final report = await repo.importTransactionsFromCsv(csv, bankId: bankId);

    expect(report.inserted, 2);
    expect(report.skipped, 1);
    expect(report.errors, hasLength(1));
    // La fila mala es la 3 del archivo (header = fila 1).
    expect(report.errors.single, startsWith('Fila 3: '));
    expect(report.errors.single.toLowerCase(), contains('fecha'));

    final txs = await repo.listTransactions(limit: 100);
    expect(txs.map((t) => t.description), containsAll(['Buena 1', 'Buena 2']));
    expect(txs.map((t) => t.description), isNot(contains('Mala fecha')));
  });

  test('CSV con header incorrecto lanza ProfileException', () async {
    Future<void> expectFormatError(String csv) async {
      await expectLater(
        repo.importTransactionsFromCsv(csv, bankId: bankId),
        throwsA(
          isA<ProfileException>().having(
            (e) => e.userMessage,
            'userMessage',
            'El CSV no tiene el formato esperado',
          ),
        ),
      );
    }

    // Nombres distintos.
    await expectFormatError(
      '\uFEFFfecha,tipo,monto,moneda,banco,categoria,descripcion,notas\r\n'
      '2026-01-15,expense,12.50,USD,Banesco,Comida,Test,',
    );
    // Orden distinto.
    await expectFormatError(
      'tipo,fecha,monto,moneda,banco,categoria,descripcion,nota\r\n'
      'expense,2026-01-15,12.50,USD,Banesco,Comida,Test,',
    );
    // Faltan columnas.
    await expectFormatError('fecha,tipo,monto\r\n2026-01-15,expense,12.50');
    // Vacío.
    await expectFormatError('   ');

    final txs = await repo.listTransactions(limit: 100);
    expect(txs, isEmpty);
  });

  test('categoría inexistente se crea automáticamente', () async {
    final csv = _buildCsv([
      _row(categoria: 'Mascotas', descripcion: 'Comida perro'),
      _row(categoria: 'Mascotas', monto: '5.00', descripcion: 'Juguete perro'),
      _row(
        tipo: 'income',
        categoria: 'Freelance',
        monto: '100.00',
        descripcion: 'Proyecto',
      ),
      _row(categoria: 'Comida', descripcion: 'Almuerzo'),
    ]);

    final report = await repo.importTransactionsFromCsv(csv, bankId: bankId);
    expect(report.inserted, 4);
    expect(report.skipped, 0);

    final categories = await repo.listCategories();
    final mascotas = categories.where((c) => c.name == 'Mascotas').toList();
    expect(mascotas, hasLength(1));
    expect(mascotas.single.direction, 'expense');
    expect(mascotas.single.parentId, isNull);

    final freelance = categories.where((c) => c.name == 'Freelance').toList();
    expect(freelance, hasLength(1));
    expect(freelance.single.direction, 'income');
    expect(freelance.single.parentId, isNull);

    // "Comida" ya existía: no se duplica.
    final comida = categories.where((c) => c.name == 'Comida').toList();
    expect(comida, hasLength(1));

    final txs = await repo.listTransactions(limit: 100);
    final perro = txs.firstWhere((t) => t.description == 'Comida perro');
    final juguete = txs.firstWhere((t) => t.description == 'Juguete perro');
    expect(perro.categoryId, mascotas.single.id);
    expect(juguete.categoryId, mascotas.single.id);
    final proyecto = txs.firstWhere((t) => t.description == 'Proyecto');
    expect(proyecto.categoryId, freelance.single.id);
    final almuerzo = txs.firstWhere((t) => t.description == 'Almuerzo');
    expect(almuerzo.categoryId, comida.single.id);
  });

  test('tipo inválido en fila se salta con error', () async {
    final csv = _buildCsv([
      _row(tipo: 'transfer', descripcion: 'Tipo malo'),
      _row(tipo: 'expense', descripcion: 'Buena'),
    ]);

    final report = await repo.importTransactionsFromCsv(csv, bankId: bankId);
    expect(report.inserted, 1);
    expect(report.skipped, 1);
    expect(report.errors, hasLength(1));
    expect(report.errors.single, startsWith('Fila 2: '));
    expect(report.errors.single.toLowerCase(), contains('tipo'));

    final txs = await repo.listTransactions(limit: 100);
    expect(txs.map((t) => t.description), ['Buena']);
  });

  test('monto menor o igual a cero se salta con error', () async {
    final csv = _buildCsv([
      _row(monto: '0', descripcion: 'Cero'),
      _row(monto: '0.00', descripcion: 'Cero decimal'),
      _row(monto: '-5.00', descripcion: 'Negativo'),
      _row(monto: 'abc', descripcion: 'No numérico'),
      _row(monto: '10.00', descripcion: 'Válido'),
    ]);

    final report = await repo.importTransactionsFromCsv(csv, bankId: bankId);
    expect(report.inserted, 1);
    expect(report.skipped, 4);
    expect(report.errors, hasLength(4));
    for (final error in report.errors) {
      expect(error, startsWith('Fila '));
      expect(error.toLowerCase(), contains('monto'));
    }

    final txs = await repo.listTransactions(limit: 100);
    expect(txs.map((t) => t.description), ['Válido']);
    expect(txs.single.amountCents, 1000);
  });

  test('cuenta destino inexistente lanza ProfileException', () async {
    final csv = _buildCsv([_row(descripcion: 'Test')]);
    await expectLater(
      repo.importTransactionsFromCsv(csv, bankId: 999999),
      throwsA(isA<ProfileException>()),
    );
  });

  test(
    'reimportar el mismo CSV crea transacciones nuevas (no idempotente)',
    () async {
      final csv = _buildCsv([
        _row(descripcion: 'Duplicable 1'),
        _row(descripcion: 'Duplicable 2'),
      ]);

      final first = await repo.importTransactionsFromCsv(csv, bankId: bankId);
      final second = await repo.importTransactionsFromCsv(
        csv,
        bankId: bankId,
        skipDuplicates: false,
      );
      expect(first.inserted, 2);
      expect(second.inserted, 2);

      final txs = await repo.listTransactions(limit: 100);
      expect(txs, hasLength(4));
      final rows = await txRows();
      expect(rows.map((r) => r.uuid).toSet(), hasLength(4));
    },
  );

  test('detecta delimitador punto y coma y monto con coma decimal', () async {
    final csv = _buildCsv([
      _row(
        tipo: 'expense',
        monto: '12,50',
        moneda: 'VES',
        banco: 'Banesco',
        categoria: 'Comida',
        descripcion: 'Compra; con punto y coma, y coma',
        nota: 'Nota',
      ),
    ], delimiter: ';');

    final report = await repo.importTransactionsFromCsv(csv, bankId: bankId);
    expect(report.inserted, 1);
    expect(report.skipped, 0);

    final txs = await repo.listTransactions(limit: 100);
    expect(txs.single.amountCents, 1250);
    expect(txs.single.description, 'Compra; con punto y coma, y coma');
  });
}

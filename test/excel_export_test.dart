import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:excel/excel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

String _ymd(DateTime date) {
  final local = date.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

String _ym(DateTime date) {
  final local = date.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}';
}

String _text(Data? data) => data?.value?.toString() ?? '';

double _number(Data? data) {
  final value = data?.value;
  if (value is DoubleCellValue) return value.value;
  if (value is IntCellValue) return value.value.toDouble();
  return double.parse(value.toString());
}

List<String> _rowTexts(List<Data?> row) => row.map(_text).toList();

Data? _cell(List<Data?> row, int index) =>
    index < row.length ? row[index] : null;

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

  Future<Excel> exportExcel({DateTime? from, DateTime? to}) async {
    final bytes = await repo.exportToExcelBytes(from: from, to: to);
    expect(bytes, isNotEmpty);
    return Excel.decodeBytes(bytes);
  }

  test('exportToExcelBytes devuelve bytes no vacíos con las 4 hojas', () async {
    final bytes = await repo.exportToExcelBytes();
    expect(bytes, isNotEmpty);

    final excel = Excel.decodeBytes(bytes);
    expect(
      excel.tables.keys,
      containsAll(['Movimientos', 'Por banco', 'Por categoría', 'Mensual']),
    );
    expect(excel.tables.length, 4);
  });

  test('perfil vacío: headers presentes y sin filas de datos', () async {
    final excel = await exportExcel();

    final movimientos = excel.tables['Movimientos']!;
    expect(movimientos.rows, hasLength(1));
    expect(_rowTexts(movimientos.rows.first), [
      'Fecha',
      'Tipo',
      'Monto',
      'Moneda',
      'Banco',
      'Categoría',
      'Descripción',
      'Nota',
      'Programado',
      'Cuota',
    ]);

    final porBanco = excel.tables['Por banco']!;
    // Solo está el banco "Efectivo" sembrado por defecto.
    expect(porBanco.rows, hasLength(2));
    expect(_text(_cell(porBanco.rows[1], 0)), 'Efectivo');

    final porCategoria = excel.tables['Por categoría']!;
    expect(porCategoria.rows, hasLength(1));

    final mensual = excel.tables['Mensual']!;
    // Header + 12 meses, todos en cero.
    expect(mensual.rows, hasLength(13));
    for (var i = 1; i < mensual.rows.length; i++) {
      expect(_number(_cell(mensual.rows[i], 1)), 0);
      expect(_number(_cell(mensual.rows[i], 2)), 0);
      expect(_number(_cell(mensual.rows[i], 3)), 0);
    }
  });

  group('con datos', () {
    late int banescoId;
    late DateTime now;
    late DateTime thisMonth;
    late DateTime lastMonth;
    late DateTime oldMonth;

    Future<void> seedScenario() async {
      now = DateTime.now();
      thisMonth = DateTime(now.year, now.month, 15, 10);
      lastMonth = DateTime(now.year, now.month - 1, 10, 10);
      oldMonth = DateTime(now.year, now.month - 13, 10, 10);

      final banesco = await repo.createBank(
        name: 'Banesco',
        currency: 'USD',
        initialBalanceCents: 100000,
      );
      banescoId = banesco.id;
      await repo.createBank(
        name: 'Cuenta inactiva',
        currency: 'VES',
        initialBalanceCents: 5000,
        isActive: false,
      );

      final categories = await repo.listCategories();
      final comida = categories.firstWhere((c) => c.name == 'Comida');
      final servicios = categories.firstWhere((c) => c.name == 'Servicios');
      final ocio = categories.firstWhere((c) => c.name == 'Ocio');
      final sueldo = categories.firstWhere((c) => c.name == 'Sueldo');
      await repo.setCategoryBudget(
        categoryId: comida.id,
        monthlyBudgetCents: 14000,
      );

      // Programados (fijo, ingreso y cuota) para probar columnas.
      final ingresoSched = await repo.createScheduledItem(
        kind: 'income',
        bankId: banescoId,
        categoryId: sueldo.id,
        name: 'Sueldo fijo',
        amountCents: 200000,
        dayOfMonth: 1,
      );
      final internetSched = await repo.createScheduledItem(
        kind: 'fixed_expense',
        bankId: banescoId,
        categoryId: servicios.id,
        name: 'Internet',
        amountCents: 3000,
        dayOfMonth: 5,
      );
      final laptopSched = await repo.createScheduledItem(
        kind: 'installment',
        bankId: banescoId,
        categoryId: ocio.id,
        name: 'Laptop',
        amountCents: 10000,
        totalInstallments: 12,
        startDate: thisMonth,
      );

      // Ingreso programado del mes actual.
      await repo.createTransaction(
        direction: 'income',
        bankId: banescoId,
        categoryId: sueldo.id,
        amountCents: 200000,
        date: thisMonth,
        description: 'Sueldo',
        scheduledItemId: ingresoSched,
        periodKey: _ym(thisMonth),
      );
      // Gasto con coma, comillas y tilde.
      await repo.createTransaction(
        direction: 'expense',
        bankId: banescoId,
        categoryId: comida.id,
        amountCents: 2500,
        date: thisMonth,
        description: 'Mercado, "central"',
        note: 'Compra del día',
      );
      // Gasto hormiga.
      await repo.createTransaction(
        direction: 'expense',
        bankId: banescoId,
        categoryId: comida.id,
        amountCents: 500,
        date: thisMonth,
        description: 'Café',
        isAntExpense: true,
      );
      // Gasto fijo programado.
      await repo.createTransaction(
        direction: 'expense',
        bankId: banescoId,
        categoryId: servicios.id,
        amountCents: 3000,
        date: thisMonth,
        description: 'Internet',
        scheduledItemId: internetSched,
        periodKey: _ym(thisMonth),
      );
      // Cuota 3 de 12.
      await repo.createTransaction(
        direction: 'expense',
        bankId: banescoId,
        categoryId: ocio.id,
        amountCents: 10000,
        date: thisMonth,
        description: 'Cuota laptop',
        scheduledItemId: laptopSched,
        installmentNumber: 3,
      );
      // Gasto del mes anterior (dentro de los últimos 12 meses).
      await repo.createTransaction(
        direction: 'expense',
        bankId: banescoId,
        categoryId: comida.id,
        amountCents: 4000,
        date: lastMonth,
        description: 'Mercado mes anterior',
      );
      // Ingreso de hace 13 meses: fuera del rango por defecto.
      await repo.createTransaction(
        direction: 'income',
        bankId: banescoId,
        categoryId: sueldo.id,
        amountCents: 150000,
        date: oldMonth,
        description: 'Ingreso antiguo',
      );
      // Movimiento eliminado lógicamente: nunca debe exportarse.
      final deleted = await repo.createTransaction(
        direction: 'expense',
        bankId: banescoId,
        categoryId: comida.id,
        amountCents: 99900,
        date: thisMonth,
        description: 'Eliminado',
      );
      await repo.deleteTransaction(deleted.id);

      // Reconciliar Banesco en su saldo actual para probar fecha/diferencia.
      await repo.reconcileBank(
        bankId: banescoId,
        realBalanceCents: 430000,
        date: DateTime(now.year, now.month, 10),
      );
    }

    test('Movimientos contiene N filas no eliminadas del rango', () async {
      await seedScenario();
      final excel = await exportExcel();
      final sheet = excel.tables['Movimientos']!;

      // Header + 6 movimientos no eliminados dentro de los últimos 12 meses.
      expect(sheet.rows, hasLength(7));

      final dataRows = sheet.rows.sublist(1);
      final descriptions = dataRows.map((r) => _text(_cell(r, 6))).toList();
      expect(descriptions, isNot(contains('Eliminado')));
      expect(descriptions, isNot(contains('Ingreso antiguo')));
      expect(descriptions, contains('Mercado, "central"'));
      expect(descriptions, contains('Mercado mes anterior'));

      // Orden por fecha descendente: el mes actual va primero.
      expect(_text(_cell(dataRows.first, 0)), _ymd(thisMonth));
      expect(_text(_cell(dataRows.last, 0)), _ymd(lastMonth));

      Map<String, List<Data?>> byDescription() => {
        for (final row in dataRows) _text(_cell(row, 6)): row,
      };
      final rows = byDescription();

      final mercado = rows['Mercado, "central"']!;
      expect(_text(_cell(mercado, 1)), 'Gasto');
      expect(_number(_cell(mercado, 2)), 25.0);
      expect(_text(_cell(mercado, 3)), 'USD');
      expect(_text(_cell(mercado, 4)), 'Banesco');
      expect(_text(_cell(mercado, 5)), 'Comida');
      expect(_text(_cell(mercado, 7)), 'Compra del día');
      expect(_text(_cell(mercado, 8)), 'No');
      expect(_text(_cell(mercado, 9)), '');

      final cafe = rows['Café']!;
      expect(_text(_cell(cafe, 1)), 'Hormiga');
      expect(_number(_cell(cafe, 2)), 5.0);

      final sueldo = rows['Sueldo']!;
      expect(_text(_cell(sueldo, 1)), 'Ingreso');
      expect(_number(_cell(sueldo, 2)), 2000.0);
      expect(_text(_cell(sueldo, 8)), 'Sí (Ingreso)');

      final internet = rows['Internet']!;
      expect(_text(_cell(internet, 1)), 'Gasto');
      expect(_text(_cell(internet, 8)), 'Sí (Fijo)');

      final laptop = rows['Cuota laptop']!;
      expect(_text(_cell(laptop, 8)), 'Sí (Cuota)');
      expect(_text(_cell(laptop, 9)), '3/12');
    });

    test('rango explícito [from, to) filtra Movimientos y Mensual', () async {
      await seedScenario();
      final excel = await exportExcel(
        from: DateTime(now.year, now.month - 1, 1),
        to: DateTime(now.year, now.month, 1),
      );
      final movimientos = excel.tables['Movimientos']!;
      expect(movimientos.rows, hasLength(2));
      expect(_text(_cell(movimientos.rows[1], 6)), 'Mercado mes anterior');
      expect(_text(_cell(movimientos.rows[1], 0)), _ymd(lastMonth));

      final mensual = excel.tables['Mensual']!;
      expect(mensual.rows, hasLength(2));
      expect(_text(_cell(mensual.rows[1], 0)), _ym(lastMonth));
    });

    test(
      'Por banco tiene una fila por banco activo con sumas y saldo',
      () async {
        await seedScenario();
        final excel = await exportExcel();
        final sheet = excel.tables['Por banco']!;

        // Header + Efectivo + Banesco (la cuenta inactiva no aparece).
        expect(sheet.rows, hasLength(3));
        final names = sheet.rows.sublist(1).map((r) => _text(_cell(r, 0)));
        expect(names, isNot(contains('Cuenta inactiva')));
        expect(names, containsAll(['Efectivo', 'Banesco']));

        final banescoRow = sheet.rows
            .sublist(1)
            .firstWhere((r) => _text(_cell(r, 0)) == 'Banesco');
        expect(_text(_cell(banescoRow, 1)), 'USD');
        expect(_number(_cell(banescoRow, 2)), 1000.0); // saldo inicial
        expect(_number(_cell(banescoRow, 3)), 2000.0); // ingresos del rango
        expect(_number(_cell(banescoRow, 4)), 200.0); // gastos del rango
        // El saldo actual incluye todos los movimientos (también los antiguos).
        expect(_number(_cell(banescoRow, 5)), 4300.0);
        expect(
          _text(_cell(banescoRow, 6)),
          DateTime(now.year, now.month, 10).toIso8601String(),
        );
        expect(_number(_cell(banescoRow, 7)), 0.0); // diferencia

        final efectivoRow = sheet.rows
            .sublist(1)
            .firstWhere((r) => _text(_cell(r, 0)) == 'Efectivo');
        expect(_text(_cell(efectivoRow, 6)), 'Nunca');
        expect(_text(_cell(efectivoRow, 7)), '—');
      },
    );

    test('Por categoría agrega totales y % usado del presupuesto', () async {
      await seedScenario();
      final excel = await exportExcel();
      final sheet = excel.tables['Por categoría']!;

      // Header + Comida, Sueldo, Ocio, Servicios.
      expect(sheet.rows, hasLength(5));
      final byName = {
        for (final row in sheet.rows.sublist(1)) _text(_cell(row, 0)): row,
      };

      final comida = byName['Comida']!;
      expect(_text(_cell(comida, 1)), 'Gasto');
      expect(_number(_cell(comida, 2)), 70.0);
      expect(_number(_cell(comida, 3)), 140.0);
      expect(_text(_cell(comida, 4)), '50');

      final sueldo = byName['Sueldo']!;
      expect(_text(_cell(sueldo, 1)), 'Ingreso');
      expect(_number(_cell(sueldo, 2)), 2000.0);
      expect(_text(_cell(sueldo, 3)), '');
      expect(_text(_cell(sueldo, 4)), '');

      final ocio = byName['Ocio']!;
      expect(_number(_cell(ocio, 2)), 100.0);

      final servicios = byName['Servicios']!;
      expect(_number(_cell(servicios, 2)), 30.0);
    });

    test('Mensual tiene 12 filas con ingresos, gastos y neto', () async {
      await seedScenario();
      final excel = await exportExcel();
      final sheet = excel.tables['Mensual']!;

      expect(sheet.rows, hasLength(13));
      final keys = sheet.rows.sublist(1).map((r) => _text(_cell(r, 0)));
      expect(keys.toSet(), hasLength(12));

      final byMonth = {
        for (final row in sheet.rows.sublist(1)) _text(_cell(row, 0)): row,
      };
      final current = byMonth[_ym(thisMonth)]!;
      expect(_number(_cell(current, 1)), 2000.0);
      expect(_number(_cell(current, 2)), 160.0);
      expect(_number(_cell(current, 3)), 1840.0);

      final previous = byMonth[_ym(lastMonth)]!;
      expect(_number(_cell(previous, 1)), 0.0);
      expect(_number(_cell(previous, 2)), 40.0);
      expect(_number(_cell(previous, 3)), -40.0);

      // El ingreso de hace 13 meses no aparece en ningún mes.
      expect(byMonth.containsKey(_ym(oldMonth)), isFalse);
    });
  });
}

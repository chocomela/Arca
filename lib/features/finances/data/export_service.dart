import 'package:csv/csv.dart';
import 'package:drift/drift.dart';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/encryption/profile_session.dart';
import '../../profiles/profile_controller.dart';
import '../../sync/sync_service.dart';

/// Servicio de exportación/importación de datos financieros en Excel y CSV.
///
/// Se mantiene separado de [FinancesRepository] para no mezclar la lógica de
/// sincronización cifrada con la de reportes tabulares. El repositorio lo
/// envuelve con `_guarded` para traducir cualquier fallo a [ProfileException].
class FinanceExportService {
  final AppDatabase db;
  final ProfileSession session;

  FinanceExportService({required this.db, required this.session});

  static const List<String> csvHeaders = [
    'fecha',
    'tipo',
    'monto',
    'moneda',
    'banco',
    'categoria',
    'descripcion',
    'nota',
  ];

  static const List<String> movimientosHeaders = [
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
  ];

  static const List<String> porBancoHeaders = [
    'Banco',
    'Moneda',
    'Saldo inicial',
    'Ingresos',
    'Gastos',
    'Saldo actual',
    'Última reconciliación',
    'Diferencia reconciliación',
  ];

  static const List<String> porCategoriaHeaders = [
    'Categoría',
    'Tipo',
    'Total',
    'Presupuesto',
    '% usado',
  ];

  static const List<String> mensualHeaders = [
    'Mes',
    'Ingresos',
    'Gastos',
    'Neto',
  ];

  int _requireProfileId() {
    final id = session.profileId;
    if (session.isDisposed || id == null) {
      throw const ProfileException(
        'Debes desbloquear un perfil para realizar esta acción.',
      );
    }
    return id;
  }

  /// Placeholder para blobs cifrados corruptos (QA-1 B11).
  static const String undecryptablePlaceholder = '[no descifrable]';

  /// Descifra de forma segura para listados/exportaciones: un blob corrupto no
  /// aborta el proceso completo; se registra el uuid y se retorna el
  /// placeholder (QA-1 B11).
  Future<({String text, bool failed})> _decryptTextSafe(
    Uint8List blob, {
    required String field,
    required String uuid,
  }) async {
    try {
      return (text: await session.decryptString(blob), failed: false);
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FinanceExportService] No se pudo descifrar $field (uuid=$uuid): $e',
        );
      }
      return (text: undecryptablePlaceholder, failed: true);
    }
  }

  Future<({String? text, bool failed})> _decryptNullableSafe(
    Uint8List? blob, {
    required String field,
    required String uuid,
  }) async {
    if (blob == null) return (text: null, failed: false);
    final result = await _decryptTextSafe(blob, field: field, uuid: uuid);
    return (text: result.text, failed: result.failed);
  }

  Future<Uint8List?> _encryptNullable(String? raw) async {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return session.encryptString(trimmed);
  }

  // ---------------------------------------------------------------------------
  // RANGO DE FECHAS
  // ---------------------------------------------------------------------------

  /// Resuelve el rango `[from, to)` solicitado.
  ///
  /// Si no se envía ninguno, usa los últimos 12 meses calendario (desde el
  /// primer día del mes hace 11 meses hasta el primer día del mes siguiente).
  ({DateTime from, DateTime to}) _resolveRange(DateTime? from, DateTime? to) {
    final now = DateTime.now();
    final defaultFrom = DateTime(now.year, now.month - 11, 1);
    final defaultTo = DateTime(now.year, now.month + 1, 1);

    var fromDate = from;
    var toDate = to;
    if (fromDate == null && toDate == null) {
      fromDate = defaultFrom;
      toDate = defaultTo;
    } else if (fromDate == null) {
      // Solo se indicó `to`: cubrir los 12 meses que terminan en ese mes.
      final t = toDate!;
      fromDate = DateTime(t.year, t.month - 11, 1);
    } else {
      toDate ??= defaultTo;
    }

    if (!toDate.isAfter(fromDate)) {
      throw const ProfileException(
        'El rango de fechas no es válido: la fecha final debe ser posterior a la inicial.',
      );
    }
    return (from: fromDate, to: toDate);
  }

  // ---------------------------------------------------------------------------
  // CARGA DE DATOS PARA EXPORTAR
  // ---------------------------------------------------------------------------

  Future<_ExportSnapshot> _loadSnapshot(DateTime? from, DateTime? to) async {
    final profileId = _requireProfileId();
    final range = _resolveRange(from, to);

    // Se cargan todos los bancos y categorías del perfil (incluidos los
    // eliminados) para poder resolver nombres de transacciones históricas.
    final bankRows =
        await (db.select(db.banks)
              ..where((b) => b.profileId.equals(profileId))
              ..orderBy([(b) => OrderingTerm.asc(b.id)]))
            .get();
    final banksById = {for (final b in bankRows) b.id: b};
    final bankNames = <int, String>{};
    for (final bank in bankRows) {
      final decoded = await _decryptTextSafe(
        bank.encryptedName,
        field: 'bank.encryptedName',
        uuid: bank.uuid,
      );
      bankNames[bank.id] = decoded.text;
    }

    final categoryRows =
        await (db.select(db.categories)
              ..where((c) => c.profileId.equals(profileId))
              ..orderBy([(c) => OrderingTerm.asc(c.id)]))
            .get();
    final categoriesById = {for (final c in categoryRows) c.id: c};
    final categoryNames = <int, String>{};
    for (final category in categoryRows) {
      final decoded = await _decryptTextSafe(
        category.encryptedName,
        field: 'category.encryptedName',
        uuid: category.uuid,
      );
      categoryNames[category.id] = decoded.text;
    }

    final scheduledRows = await (db.select(
      db.scheduledItems,
    )..where((s) => s.profileId.equals(profileId))).get();
    final scheduledById = {for (final s in scheduledRows) s.id: s};

    final txRows =
        await (db.select(db.transactions)
              ..where(
                (t) =>
                    t.profileId.equals(profileId) &
                    t.deletedAt.isNull() &
                    t.date.isBiggerOrEqualValue(range.from) &
                    t.date.isSmallerThanValue(range.to),
              )
              ..orderBy([
                (t) => OrderingTerm.desc(t.date),
                (t) => OrderingTerm.desc(t.id),
              ]))
            .get();

    final balances = await db.balancesByBank(profileId);
    final balanceMap = {for (final b in balances) b.bankId: b.balance};

    final rows = <_ExportRow>[];
    for (final tx in txRows) {
      final bank = tx.bankId == null ? null : banksById[tx.bankId!];
      final scheduled = tx.scheduledItemId == null
          ? null
          : scheduledById[tx.scheduledItemId!];
      final description = await _decryptNullableSafe(
        tx.encryptedDescription,
        field: 'transaction.encryptedDescription',
        uuid: tx.uuid,
      );
      final note = await _decryptNullableSafe(
        tx.encryptedNote,
        field: 'transaction.encryptedNote',
        uuid: tx.uuid,
      );
      rows.add(
        _ExportRow(
          tx: tx,
          description: description.text ?? '',
          note: note.text ?? '',
          bankName: tx.bankId == null ? '' : (bankNames[tx.bankId!] ?? ''),
          currency: bank?.currency ?? '',
          categoryName: tx.categoryId == null
              ? ''
              : (categoryNames[tx.categoryId!] ?? ''),
          scheduledKind: scheduled?.kind ?? '',
          totalInstallments: scheduled?.totalInstallments,
        ),
      );
    }

    return _ExportSnapshot(
      range: range,
      rows: rows,
      banks: bankRows,
      bankNames: bankNames,
      categoriesById: categoriesById,
      categoryNames: categoryNames,
      balanceByBank: balanceMap,
    );
  }

  // ---------------------------------------------------------------------------
  // EXCEL
  // ---------------------------------------------------------------------------

  /// Genera un `.xlsx` con las hojas Movimientos, Por banco, Por categoría y
  /// Mensual. No incluye fórmulas ni gráficas: solo datos tabulares.
  Future<Uint8List> exportToExcelBytes({DateTime? from, DateTime? to}) async {
    final snapshot = await _loadSnapshot(from, to);
    final excel = Excel.createExcel();

    final defaultSheet = excel.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != 'Movimientos') {
      excel.rename(defaultSheet, 'Movimientos');
    }
    final movimientos = excel['Movimientos'];
    final porBanco = excel['Por banco'];
    final porCategoria = excel['Por categoría'];
    final mensual = excel['Mensual'];

    _writeMovimientos(movimientos, snapshot);
    _writePorBanco(porBanco, snapshot);
    _writePorCategoria(porCategoria, snapshot);
    _writeMensual(mensual, snapshot);

    final bytes = excel.save(fileName: 'finanzas.xlsx');
    if (bytes == null || bytes.isEmpty) {
      throw const ProfileException('No se pudo generar el archivo de Excel.');
    }
    return Uint8List.fromList(bytes);
  }

  static CellStyle get _headerStyle => CellStyle(
    bold: true,
    backgroundColorHex: ExcelColor.grey200,
    horizontalAlign: HorizontalAlign.Center,
  );

  void _writeHeader(Sheet sheet, List<String> headers) {
    for (var c = 0; c < headers.length; c++) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0),
        TextCellValue(headers[c]),
        cellStyle: _headerStyle,
      );
    }
    sheet.setRowHeight(0, 20);
  }

  void _setWidths(Sheet sheet, List<double> widths) {
    for (var i = 0; i < widths.length; i++) {
      sheet.setColumnWidth(i, widths[i]);
    }
  }

  CellValue _money(int cents) => DoubleCellValue(cents / 100.0);

  void _writeRow(Sheet sheet, int rowIndex, List<CellValue> cells) {
    for (var c = 0; c < cells.length; c++) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIndex),
        cells[c],
      );
    }
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  String _formatMonth(DateTime date) {
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}';
  }

  String _tipoLabel(Transaction tx) {
    if (tx.direction == 'income') return 'Ingreso';
    if (tx.isAntExpense) return 'Hormiga';
    return 'Gasto';
  }

  String _scheduledLabel(_ExportRow row) {
    if (row.tx.scheduledItemId == null || row.scheduledKind.isEmpty) {
      return 'No';
    }
    switch (row.scheduledKind) {
      case 'fixed_expense':
        return 'Sí (Fijo)';
      case 'income':
        return 'Sí (Ingreso)';
      case 'installment':
        return 'Sí (Cuota)';
      default:
        return 'No';
    }
  }

  String _installmentLabel(_ExportRow row) {
    final number = row.tx.installmentNumber;
    if (number == null) return '';
    final total = row.totalInstallments;
    return total == null ? '$number' : '$number/$total';
  }

  void _writeMovimientos(Sheet sheet, _ExportSnapshot snapshot) {
    _writeHeader(sheet, movimientosHeaders);
    var rowIndex = 1;
    for (final row in snapshot.rows) {
      _writeRow(sheet, rowIndex, [
        TextCellValue(_formatDate(row.tx.date)),
        TextCellValue(_tipoLabel(row.tx)),
        _money(row.tx.amountCents),
        TextCellValue(row.currency),
        TextCellValue(row.bankName),
        TextCellValue(row.categoryName),
        TextCellValue(row.description),
        TextCellValue(row.note),
        TextCellValue(_scheduledLabel(row)),
        TextCellValue(_installmentLabel(row)),
      ]);
      rowIndex++;
    }
    _setWidths(sheet, [12, 10, 12, 9, 20, 20, 32, 32, 14, 9]);
  }

  void _writePorBanco(Sheet sheet, _ExportSnapshot snapshot) {
    _writeHeader(sheet, porBancoHeaders);
    final activeBanks = snapshot.banks
        .where((b) => b.deletedAt == null && b.isActive)
        .toList();
    var rowIndex = 1;
    for (final bank in activeBanks) {
      var ingresosCents = 0;
      var gastosCents = 0;
      for (final row in snapshot.rows) {
        if (row.tx.bankId != bank.id) continue;
        if (row.tx.direction == 'income') {
          ingresosCents += row.tx.amountCents;
        } else {
          gastosCents += row.tx.amountCents;
        }
      }
      final currentBalanceCents =
          snapshot.balanceByBank[bank.id] ?? bank.initialBalanceCents;
      final lastRecon = bank.lastReconciliationDate;
      final lastReconBalance = bank.lastReconciliationBalanceCents;
      final diffCell = lastRecon == null || lastReconBalance == null
          ? TextCellValue('—')
          : _money(lastReconBalance - currentBalanceCents);

      _writeRow(sheet, rowIndex, [
        TextCellValue(snapshot.bankNames[bank.id] ?? ''),
        TextCellValue(bank.currency),
        _money(bank.initialBalanceCents),
        _money(ingresosCents),
        _money(gastosCents),
        _money(currentBalanceCents),
        TextCellValue(
          lastRecon == null ? 'Nunca' : lastRecon.toIso8601String(),
        ),
        diffCell,
      ]);
      rowIndex++;
    }
    _setWidths(sheet, [22, 9, 14, 14, 14, 14, 26, 22]);
  }

  void _writePorCategoria(Sheet sheet, _ExportSnapshot snapshot) {
    _writeHeader(sheet, porCategoriaHeaders);

    final totalByCategory = <int, int>{};
    for (final row in snapshot.rows) {
      final categoryId = row.tx.categoryId;
      if (categoryId == null) continue;
      if (!snapshot.categoriesById.containsKey(categoryId)) continue;
      totalByCategory[categoryId] =
          (totalByCategory[categoryId] ?? 0) + row.tx.amountCents;
    }

    final entries = totalByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    var rowIndex = 1;
    for (final entry in entries) {
      final category = snapshot.categoriesById[entry.key]!;
      final totalCents = entry.value;
      final budget = category.monthlyBudgetCents;
      final hasBudget = budget != null && budget > 0;
      _writeRow(sheet, rowIndex, [
        TextCellValue(snapshot.categoryNames[category.id] ?? ''),
        TextCellValue(category.direction == 'income' ? 'Ingreso' : 'Gasto'),
        _money(totalCents),
        budget == null ? TextCellValue('') : _money(budget),
        hasBudget
            ? IntCellValue((totalCents / budget * 100).round())
            : TextCellValue(''),
      ]);
      rowIndex++;
    }
    _setWidths(sheet, [24, 10, 14, 14, 10]);
  }

  void _writeMensual(Sheet sheet, _ExportSnapshot snapshot) {
    _writeHeader(sheet, mensualHeaders);

    final incomeByMonth = <String, int>{};
    final expenseByMonth = <String, int>{};
    for (final row in snapshot.rows) {
      final key = _formatMonth(row.tx.date);
      if (row.tx.direction == 'income') {
        incomeByMonth[key] = (incomeByMonth[key] ?? 0) + row.tx.amountCents;
      } else {
        expenseByMonth[key] = (expenseByMonth[key] ?? 0) + row.tx.amountCents;
      }
    }

    var cursor = DateTime(
      snapshot.range.from.year,
      snapshot.range.from.month,
      1,
    );
    var rowIndex = 1;
    while (cursor.isBefore(snapshot.range.to)) {
      final key =
          '${cursor.year.toString().padLeft(4, '0')}-'
          '${cursor.month.toString().padLeft(2, '0')}';
      final incomes = incomeByMonth[key] ?? 0;
      final expenses = expenseByMonth[key] ?? 0;
      _writeRow(sheet, rowIndex, [
        TextCellValue(key),
        _money(incomes),
        _money(expenses),
        _money(incomes - expenses),
      ]);
      rowIndex++;
      cursor = DateTime(cursor.year, cursor.month + 1, 1);
    }
    _setWidths(sheet, [11, 14, 14, 14]);
  }

  // ---------------------------------------------------------------------------
  // CSV (EXPORTAR)
  // ---------------------------------------------------------------------------

  /// Neutraliza inyección de fórmulas en CSV/Excel (OWASP).
  /// Si el valor comienza con `=`, `+`, `-`, `@`, tab o CR, antepone `'`.
  static String sanitizeCsvCell(String value) {
    if (value.isEmpty) return value;
    final first = value.codeUnitAt(0);
    if (first == 0x3D || // =
        first == 0x2B || // +
        first == 0x2D || // -
        first == 0x40 || // @
        first == 0x09 || // \t
        first == 0x0D) { // \r
      return "'$value";
    }
    return value;
  }

  /// Exporta los movimientos del rango como CSV RFC 4180 con BOM UTF-8.
  Future<String> exportTransactionsToCsv({DateTime? from, DateTime? to}) async {
    final snapshot = await _loadSnapshot(from, to);
    final rows = <List<String>>[
      csvHeaders,
      for (final row in snapshot.rows)
        [
          _formatDate(row.tx.date),
          row.tx.direction == 'income' ? 'income' : 'expense',
          (row.tx.amountCents / 100).toStringAsFixed(2),
          row.currency,
          sanitizeCsvCell(row.bankName),
          sanitizeCsvCell(row.categoryName),
          sanitizeCsvCell(row.description),
          sanitizeCsvCell(row.note),
        ],
    ];
    const converter = ListToCsvConverter();
    final csv = converter.convert(rows);
    // BOM UTF-8 para que Excel respete las tildes y eñes.
    return '\uFEFF$csv';
  }

  // ---------------------------------------------------------------------------
  // CSV (IMPORTAR)
  // ---------------------------------------------------------------------------

  /// Importa movimientos desde un CSV exportado por la app (o con el mismo
  /// encabezado: fecha,tipo,monto,moneda,banco,categoria,descripcion,nota).
  ///
  /// **One-way / no idempotente:** cada importación genera un UUID nuevo por
  /// fila, por lo que reimportar el mismo CSV crea transacciones duplicadas.
  ///
  /// Las columnas `moneda` y `banco` del CSV se ignoran: todos los movimientos
  /// se crean en la cuenta indicada por [bankId]. Las categorías inexistentes
  /// se crean automáticamente con la dirección del movimiento.
  ///
  /// El CSV no puede reconstruir `scheduledItemId` ni `installmentNumber`
  /// (serían FKs a entidades que quizá no existan en este dispositivo), así que
  /// las filas se importan como movimientos sueltos (`scheduledItemId = null`,
  /// `installmentNumber = null`). Tampoco distingue gastos hormiga: todas las
  /// filas quedan con `isAntExpense = false`. El `periodKey` solo se deriva
  /// (YYYY-MM) para los ingresos, porque son los únicos que el CSV identifica
  /// como programados; los gastos fijos no se pueden distinguir de un gasto
  /// variable en este formato.
  /// Valida el encabezado y parsea el CSV de importación sin tocar la BD.
  static List<List<String>> _parseImportCsv(String csvString) {
    var content = csvString;
    if (content.startsWith('\uFEFF')) {
      content = content.substring(1);
    }
    if (content.trim().isEmpty) {
      throw const ProfileException('El CSV no tiene el formato esperado');
    }

    final delimiter = _detectDelimiter(content);
    final eol = content.contains('\r\n') ? '\r\n' : '\n';

    final List<List<String>> parsed;
    try {
      final converter = CsvToListConverter(
        fieldDelimiter: delimiter,
        eol: eol,
        shouldParseNumbers: false,
        convertEmptyTo: '',
      );
      parsed = converter.convert<String>(content);
    } catch (_) {
      throw const ProfileException('El CSV no tiene el formato esperado');
    }
    if (parsed.isEmpty) {
      throw const ProfileException('El CSV no tiene el formato esperado');
    }

    final header = parsed.first
        .map((cell) => cell.trim().toLowerCase())
        .toList();
    var headerMatches = header.length == csvHeaders.length;
    if (headerMatches) {
      for (var i = 0; i < csvHeaders.length; i++) {
        if (header[i] != csvHeaders[i]) {
          headerMatches = false;
          break;
        }
      }
    }
    if (!headerMatches) {
      throw const ProfileException('El CSV no tiene el formato esperado');
    }
    return parsed;
  }

  /// Cuenta las filas de datos no vacías que se importarían del CSV sin
  /// modificar la base de datos (QA-1 I4).
  static int countCsvImportRows(String csvString) {
    final parsed = _parseImportCsv(csvString);
    var count = 0;
    for (var i = 1; i < parsed.length; i++) {
      if (parsed[i].every((cell) => cell.trim().isEmpty)) continue;
      count++;
    }
    return count;
  }

  Future<ImportReport> importTransactionsFromCsv(
    String csvString, {
    required int bankId,
    bool skipDuplicates = true,
  }) async {
    final profileId = _requireProfileId();

    final bank =
        await (db.select(db.banks)..where(
              (b) =>
                  b.id.equals(bankId) &
                  b.profileId.equals(profileId) &
                  b.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (bank == null) {
      throw const ProfileException(
        'La cuenta seleccionada no existe o no pertenece a este perfil.',
      );
    }

    final parsed = _parseImportCsv(csvString);

    // Categorías existentes (activas) para búsqueda por nombre + dirección.
    final existingCategories =
        await (db.select(db.categories)..where(
              (c) => c.profileId.equals(profileId) & c.deletedAt.isNull(),
            ))
            .get();
    final categoryIdByName = <String, int>{};
    for (final category in existingCategories) {
      final decoded = await _decryptTextSafe(
        category.encryptedName,
        field: 'category.encryptedName',
        uuid: category.uuid,
      );
      if (decoded.failed) continue;
      categoryIdByName.putIfAbsent(
        _categoryKey(category.direction, decoded.text),
        () => category.id,
      );
    }

    // QA-2 B6: construir índice en memoria de claves normalizadas para omitir
    // duplicados (fecha ISO|direction|amountCents|bankId|desc.lower.trim).
    final seenKeys = <String>{};
    if (skipDuplicates) {
      final existingTxs =
          await (db.select(db.transactions)..where(
                (t) =>
                    t.profileId.equals(profileId) &
                    t.bankId.equals(bankId) &
                    t.deletedAt.isNull(),
              ))
              .get();
      for (final tx in existingTxs) {
        final descDecoded = await _decryptNullableSafe(
          tx.encryptedDescription,
          field: 'transaction.encryptedDescription',
          uuid: tx.uuid,
        );
        if (descDecoded.failed) continue;
        final key = _dedupKey(
          date: tx.date,
          direction: tx.direction,
          amountCents: tx.amountCents,
          bankId: bankId,
          description: descDecoded.text ?? '',
        );
        seenKeys.add(key);
      }
    }

    final errors = <String>[];
    var inserted = 0;
    var skipped = 0;
    var duplicateSkipped = 0;
    const uuidGenerator = Uuid();

    for (var i = 1; i < parsed.length; i++) {
      final rawRow = parsed[i];
      final rowNumber = i + 1; // +1 por encabezado; primer dato = fila 2.
      if (rawRow.every((cell) => cell.trim().isEmpty)) {
        // Ignorar líneas vacías al final del archivo.
        continue;
      }
      try {
        if (rawRow.length != csvHeaders.length) {
          throw _RowError('se esperaban ${csvHeaders.length} columnas');
        }
        final fechaRaw = rawRow[0].trim();
        final tipoRaw = rawRow[1].trim().toLowerCase();
        final montoRaw = rawRow[2].trim();
        final categoriaRaw = rawRow[5].trim();
        final descripcionRaw = rawRow[6].trim();
        final notaRaw = rawRow[7].trim();

        final date = DateTime.tryParse(fechaRaw);
        if (date == null) {
          throw const _RowError('fecha inválida');
        }
        if (tipoRaw != 'income' && tipoRaw != 'expense') {
          throw const _RowError('tipo inválido (usa income o expense)');
        }
        final amount = double.tryParse(montoRaw.replaceAll(',', '.'));
        if (amount == null || !amount.isFinite) {
          throw const _RowError('monto inválido');
        }
        final amountCents = (amount * 100).round();
        if (amount <= 0 || amountCents <= 0) {
          throw const _RowError('el monto debe ser mayor que cero');
        }

        final dedupKey = _dedupKey(
          date: date.toLocal(),
          direction: tipoRaw,
          amountCents: amountCents,
          bankId: bankId,
          description: descripcionRaw,
        );
        if (skipDuplicates && seenKeys.contains(dedupKey)) {
          skipped++;
          duplicateSkipped++;
          continue;
        }

        int? categoryId;
        if (categoriaRaw.isNotEmpty) {
          final key = _categoryKey(tipoRaw, categoriaRaw);
          categoryId = categoryIdByName[key];
          if (categoryId == null) {
            final encryptedName = await session.encryptString(categoriaRaw);
            final now = DateTime.now();
            categoryId = await db
                .into(db.categories)
                .insert(
                  CategoriesCompanion.insert(
                    profileId: profileId,
                    encryptedName: encryptedName,
                    direction: tipoRaw,
                    uuid: Value(uuidGenerator.v4()),
                    updatedAt: Value(now),
                  ),
                );
            categoryIdByName[key] = categoryId;
          }
        }

        final now = DateTime.now();
        await db
            .into(db.transactions)
            .insert(
              TransactionsCompanion.insert(
                profileId: profileId,
                bankId: Value(bankId),
                categoryId: Value(categoryId),
                scheduledItemId: const Value(null),
                direction: tipoRaw,
                isAntExpense: const Value(false),
                amountCents: amountCents,
                date: date.toLocal(),
                periodKey: Value(tipoRaw == 'income' ? _periodKey(date) : null),
                installmentNumber: const Value(null),
                encryptedDescription: Value(
                  await _encryptNullable(descripcionRaw),
                ),
                encryptedNote: Value(await _encryptNullable(notaRaw)),
                uuid: Value(uuidGenerator.v4()),
                updatedAt: Value(now),
                deletedAt: const Value(null),
              ),
            );
        inserted++;
        if (skipDuplicates) {
          seenKeys.add(dedupKey);
        }
      } on _RowError catch (e) {
        skipped++;
        errors.add('Fila $rowNumber: ${e.message}');
      } catch (_) {
        skipped++;
        errors.add('Fila $rowNumber: no se pudo importar el movimiento');
      }
    }

    return ImportReport(
      inserted: inserted,
      skipped: skipped,
      duplicateSkipped: duplicateSkipped,
      errors: errors,
    );
  }

  static String _dedupKey({
    required DateTime date,
    required String direction,
    required int amountCents,
    required int bankId,
    required String description,
  }) {
    final local = date.toLocal();
    final isoDate =
        '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
    return '$isoDate|$direction|$amountCents|$bankId|${description.trim().toLowerCase()}';
  }

  static String _categoryKey(String direction, String name) {
    return '$direction|${name.trim().toLowerCase()}';
  }

  static String _periodKey(DateTime date) {
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}';
  }

  /// Detecta el delimitador del CSV (`,`, `;` o tabulador) mirando la primera
  /// línea fuera de comillas.
  static String _detectDelimiter(String content) {
    var inQuotes = false;
    var commas = 0;
    var semicolons = 0;
    var tabs = 0;
    for (var i = 0; i < content.length; i++) {
      final ch = content[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
        continue;
      }
      if (inQuotes) continue;
      if (ch == '\n' || ch == '\r') break;
      if (ch == ',') {
        commas++;
      } else if (ch == ';') {
        semicolons++;
      } else if (ch == '\t') {
        tabs++;
      }
    }
    if (semicolons > commas && semicolons >= tabs) return ';';
    if (tabs > commas && tabs > semicolons) return '\t';
    return ',';
  }
}

class _ExportRow {
  final Transaction tx;
  final String description;
  final String note;
  final String bankName;
  final String currency;
  final String categoryName;
  final String scheduledKind;
  final int? totalInstallments;

  const _ExportRow({
    required this.tx,
    required this.description,
    required this.note,
    required this.bankName,
    required this.currency,
    required this.categoryName,
    required this.scheduledKind,
    this.totalInstallments,
  });
}

class _ExportSnapshot {
  final ({DateTime from, DateTime to}) range;
  final List<_ExportRow> rows;
  final List<Bank> banks;
  final Map<int, String> bankNames;
  final Map<int, Category> categoriesById;
  final Map<int, String> categoryNames;
  final Map<int, int> balanceByBank;

  const _ExportSnapshot({
    required this.range,
    required this.rows,
    required this.banks,
    required this.bankNames,
    required this.categoriesById,
    required this.categoryNames,
    required this.balanceByBank,
  });
}

class _RowError implements Exception {
  final String message;
  const _RowError(this.message);
}

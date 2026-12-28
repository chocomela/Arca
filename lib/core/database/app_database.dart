// lib/core/database/app_database.dart
// Base de datos local para la aplicación de finanzas personales Arca.
// Regenerar app_database.g.dart con:
//   dart run build_runner build --delete-conflicting-outputs

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../encryption/profile_session.dart';

part 'app_database.g.dart';

// -----------------------------------------------------------------------------
// PROFILES
// -----------------------------------------------------------------------------
class Profiles extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Nombre en claro para permitir mostrar el selector de perfiles sin PIN.
  TextColumn get name => text()();

  /// Código de recuperación cifrado con la master key (para "ver código").
  BlobColumn get encryptedRecoveryCode => blob().nullable()();

  BlobColumn get salt => blob()();
  BlobColumn get pinHash => blob()();
  BlobColumn get encryptedMasterKeyWithPin => blob()();
  BlobColumn get recoverySalt => blob()();
  BlobColumn get recoveryCodeHash => blob()();
  BlobColumn get encryptedMasterKeyWithRecovery => blob()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get lastUsedAt => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();

  /// NULL significa que el perfil no estableció un límite mensual.
  IntColumn get monthlyAntBudgetCents => integer().nullable()();

  /// Activa o desactiva las alertas inteligentes del perfil.
  BoolColumn get smartAlertsEnabled =>
      boolean().withDefault(const Constant(true))();

  /// Moneda preferida para mostrar equivalentes (código ISO: VES, USD, EUR).
  TextColumn get preferredCurrency =>
      text().withDefault(const Constant('VES'))();

  /// Identificador global estable para sincronización (v4).
  TextColumn get uuid => text().clientDefault(() => const Uuid().v4())();

  /// Tipo de perfil: 'personal' | 'business'.
  TextColumn get profileType =>
      text().withDefault(const Constant('personal'))();

  /// Nombre comercial y RIF/NIT (solo relevantes en perfiles de empresa).
  TextColumn get businessName => text().nullable()();
  TextColumn get taxId => text().nullable()();

  /// Iteraciones PBKDF2 usadas para derivar la KEK del PIN (v17).
  IntColumn get pinKdfIterations =>
      integer().withDefault(const Constant(120000))();

  /// Intentos fallidos consecutivos de PIN para lockout persistente (v17).
  IntColumn get failedAttempts => integer().withDefault(const Constant(0))();

  /// Fecha/hora hasta la que el perfil permanece bloqueado (v17).
  DateTimeColumn get lockedUntil => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// BANKS
// -----------------------------------------------------------------------------
class Banks extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  BlobColumn get encryptedName => blob()();
  TextColumn get currency => text().withDefault(const Constant('USD'))();
  IntColumn get initialBalanceCents =>
      integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Última fecha y saldo real registrados al reconciliar la cuenta.
  DateTimeColumn get lastReconciliationDate => dateTime().nullable()();
  IntColumn get lastReconciliationBalanceCents => integer().nullable()();

  TextColumn get uuid => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// CATEGORIES
// -----------------------------------------------------------------------------
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  IntColumn get parentId => integer().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();

  BlobColumn get encryptedName => blob()();
  TextColumn get direction => text()(); // income | expense
  IntColumn get monthlyBudgetCents => integer().nullable()();
  TextColumn get colorHex => text().nullable()();
  TextColumn get iconName => text().nullable()();

  /// Clave estable de categoría de sistema (p. ej. 'sales', 'cost_of_sales',
  /// 'loan_payment', 'reconcile_adjustment'). Evita resolver categorías por
  /// nombre descifrado (QA-1 B10).
  TextColumn get systemKey => text().nullable()();

  TextColumn get uuid => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// SCHEDULED ITEMS
// kind = income | fixed_expense | installment.
// -----------------------------------------------------------------------------
class ScheduledItems extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get kind => text()();

  IntColumn get bankId => integer().nullable().references(
    Banks,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get categoryId => integer().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();

  BlobColumn get encryptedName => blob()();

  /// Ingresos/gastos fijos: importe esperado del período.
  /// Cuotas: importe de cada cuota.
  IntColumn get amountCents => integer()();

  /// Obligatorio para ingresos y gastos fijos; rango 1–31.
  IntColumn get dayOfMonth => integer().nullable()();

  /// Cada cuántos meses se repite la programación (1 = mensual).
  IntColumn get intervalMonths => integer().withDefault(const Constant(1))();

  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  /// Campos aplicables únicamente a kind = installment.
  IntColumn get totalInstallments => integer().nullable()();
  DateTimeColumn get startDate => dateTime().nullable()();
  TextColumn get cardLast4 => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  TextColumn get uuid => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// TEMPLATES
// Plantillas reutilizables para registrar movimientos rápidamente.
// -----------------------------------------------------------------------------
class Templates extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  IntColumn get bankId => integer().nullable().references(
    Banks,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get categoryId => integer().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get direction => text()(); // income | expense
  BlobColumn get encryptedName => blob()();
  IntColumn get amountCents => integer().nullable()();
  BlobColumn get encryptedDescription => blob().nullable()();
  BlobColumn get encryptedNote => blob().nullable()();
  BoolColumn get isAntExpense => boolean().withDefault(const Constant(false))();
  IntColumn get usageCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  TextColumn get uuid => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// PRODUCTS
// Catálogo de productos por perfil (fase 7.1: perfil empresa + almacén).
// -----------------------------------------------------------------------------
class Products extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  BlobColumn get encryptedName => blob()();
  BlobColumn get encryptedDescription => blob().nullable()();
  TextColumn get sku => text().nullable()();
  TextColumn get barcode => text().nullable()();
  IntColumn get categoryId => integer().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get costCents => integer().withDefault(const Constant(0))();
  IntColumn get priceCents => integer().withDefault(const Constant(0))();
  IntColumn get minStock => integer().withDefault(const Constant(0))();

  /// Unidad de medida: 'unit' | 'kg' | 'l' | 'box'.
  TextColumn get unit => text().withDefault(const Constant('unit'))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// INVENTORY MOVEMENTS
// Entradas/salidas/ajustes de stock. `quantity` siempre es positivo; para
// ajustes negativos se almacena type='out' con la cantidad absoluta.
// -----------------------------------------------------------------------------
class InventoryMovements extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  IntColumn get productId =>
      integer().references(Products, #id, onDelete: KeyAction.cascade)();

  /// 'in' | 'out' | 'adjust' (los ajustes se normalizan a in/out al guardar).
  TextColumn get type => text()();

  /// Siempre positivo (valor absoluto).
  IntColumn get quantity => integer()();
  IntColumn get unitCostCents => integer().nullable()();
  DateTimeColumn get date => dateTime()();

  /// 'sale' | 'purchase' | 'adjust' | 'manual'.
  TextColumn get referenceType => text().nullable()();
  IntColumn get referenceId => integer().nullable()();
  BlobColumn get encryptedNote => blob().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// CUSTOMERS
// Clientes del perfil empresa (fase 7.2a: ventas).
// -----------------------------------------------------------------------------
class Customers extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  BlobColumn get encryptedName => blob()();
  BlobColumn get encryptedPhone => blob().nullable()();
  BlobColumn get encryptedEmail => blob().nullable()();
  BlobColumn get encryptedNotes => blob().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// SALES
// Cabecera de venta (fase 7.2a). Cada venta descuenta stock y crea una
// transacción de ingreso asociada.
// -----------------------------------------------------------------------------
class Sales extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  IntColumn get customerId => integer().nullable().references(
    Customers,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get bankId =>
      integer().references(Banks, #id, onDelete: KeyAction.restrict)();
  IntColumn get transactionId => integer().nullable().references(
    Transactions,
    #id,
    onDelete: KeyAction.setNull,
  )();
  DateTimeColumn get date => dateTime()();
  IntColumn get subtotalCents => integer()();
  IntColumn get taxCents => integer().withDefault(const Constant(0))();
  IntColumn get totalCents => integer()();
  BoolColumn get isPaid => boolean().withDefault(const Constant(true))();
  DateTimeColumn get paidDate => dateTime().nullable()();
  BlobColumn get encryptedNotes => blob().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// SALE LINES
// Líneas hijas de una venta. Con UUID, updatedAt y soft-delete (QA-2 B2 / v16).
// -----------------------------------------------------------------------------
class SaleLines extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get saleId =>
      integer().references(Sales, #id, onDelete: KeyAction.cascade)();
  IntColumn get productId =>
      integer().references(Products, #id, onDelete: KeyAction.restrict)();
  IntColumn get quantity => integer()();
  IntColumn get unitPriceCents => integer()();
  IntColumn get lineTotalCents => integer()();
  TextColumn get uuid => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// SUPPLIERS
// Proveedores del perfil empresa (fase 7.2b: compras).
// -----------------------------------------------------------------------------
class Suppliers extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  BlobColumn get encryptedName => blob()();
  BlobColumn get encryptedPhone => blob().nullable()();
  BlobColumn get encryptedEmail => blob().nullable()();
  BlobColumn get encryptedNotes => blob().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// PURCHASES
// Cabecera de compra (fase 7.2b). Cada compra aumenta stock y crea una
// transacción de egreso asociada.
// -----------------------------------------------------------------------------
class Purchases extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  IntColumn get supplierId => integer().nullable().references(
    Suppliers,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get bankId =>
      integer().references(Banks, #id, onDelete: KeyAction.restrict)();
  IntColumn get transactionId => integer().nullable().references(
    Transactions,
    #id,
    onDelete: KeyAction.setNull,
  )();
  DateTimeColumn get date => dateTime()();
  IntColumn get subtotalCents => integer()();
  IntColumn get taxCents => integer().withDefault(const Constant(0))();
  IntColumn get totalCents => integer()();
  BoolColumn get isPaid => boolean().withDefault(const Constant(true))();
  DateTimeColumn get paidDate => dateTime().nullable()();
  BlobColumn get encryptedNotes => blob().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// PURCHASE LINES
// Líneas hijas de una compra. Con UUID, updatedAt y soft-delete (QA-2 B2 / v16).
// -----------------------------------------------------------------------------
class PurchaseLines extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get purchaseId =>
      integer().references(Purchases, #id, onDelete: KeyAction.cascade)();
  IntColumn get productId =>
      integer().references(Products, #id, onDelete: KeyAction.restrict)();
  IntColumn get quantity => integer()();
  IntColumn get unitCostCents => integer()();
  IntColumn get lineTotalCents => integer()();
  TextColumn get uuid => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// SHIPMENTS
// Envíos/logística del perfil empresa (fase 7.3).
// -----------------------------------------------------------------------------
class Shipments extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  IntColumn get saleId => integer().nullable().references(
    Sales,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Transportista: MRW, Zoom, DHL...
  TextColumn get carrier => text()();
  TextColumn get trackingNumber => text().nullable()();
  BlobColumn get encryptedRecipientName => blob()();
  BlobColumn get encryptedAddress => blob()();
  BlobColumn get encryptedNotes => blob().nullable()();

  /// 'pending' | 'picked_up' | 'in_transit' | 'delivered' | 'failed' | 'returned'.
  TextColumn get status => text()();
  IntColumn get costCents => integer().withDefault(const Constant(0))();
  BoolColumn get isPaid => boolean().withDefault(const Constant(false))();
  DateTimeColumn get shippedDate => dateTime().nullable()();
  DateTimeColumn get estimatedDeliveryDate => dateTime().nullable()();
  DateTimeColumn get deliveredDate => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// SHIPMENT EVENTS
// Historial append-only de estados de un envío (sin updatedAt ni deletedAt).
// -----------------------------------------------------------------------------
class ShipmentEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get shipmentId =>
      integer().references(Shipments, #id, onDelete: KeyAction.cascade)();
  TextColumn get uuid => text()();
  TextColumn get status => text()();
  BlobColumn get encryptedNote => blob().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// -----------------------------------------------------------------------------
// SAVINGS GOALS
// Metas de ahorro del perfil (fase 8b). El avance se calcula sumando las
// contribuciones no eliminadas de cada meta.
// -----------------------------------------------------------------------------
class SavingsGoals extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  BlobColumn get encryptedName => blob()();
  BlobColumn get encryptedNotes => blob().nullable()();
  IntColumn get targetCents => integer()();

  IntColumn get bankId => integer().nullable().references(
    Banks,
    #id,
    onDelete: KeyAction.setNull,
  )();

  DateTimeColumn get deadline => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// SAVINGS CONTRIBUTIONS
// Aportes y retiros de una meta de ahorro. Importe positivo = aporte,
// negativo = retiro.
// -----------------------------------------------------------------------------
class SavingsContributions extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  IntColumn get goalId =>
      integer().references(SavingsGoals, #id, onDelete: KeyAction.cascade)();

  /// Positivo = aporte, negativo = retiro.
  IntColumn get amountCents => integer()();
  DateTimeColumn get date => dateTime()();
  BlobColumn get encryptedNote => blob().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// DEBTS
// Deudas y préstamos del perfil (fase 8c).
// direction = 'owed_to_me' | 'i_owe'.
// -----------------------------------------------------------------------------
class Debts extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  BlobColumn get encryptedCounterparty => blob()();
  BlobColumn get encryptedNotes => blob().nullable()();
  TextColumn get direction => text()(); // owed_to_me | i_owe
  IntColumn get principalCents => integer()();
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// DEBT PAYMENTS
// Pagos (siempre positivos) asociados a una deuda. Opcionalmente enlazados a
// un movimiento de Transactions.
// -----------------------------------------------------------------------------
class DebtPayments extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get uuid => text()();
  IntColumn get debtId =>
      integer().references(Debts, #id, onDelete: KeyAction.cascade)();
  IntColumn get amountCents => integer()();
  DateTimeColumn get date => dateTime()();
  BlobColumn get encryptedNote => blob().nullable()();
  IntColumn get transactionId => integer().nullable().references(
    Transactions,
    #id,
    onDelete: KeyAction.setNull,
  )();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// TRANSACTIONS
// Libro mayor: cada fila representa un movimiento real.
// -----------------------------------------------------------------------------
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  IntColumn get bankId => integer().nullable().references(
    Banks,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get categoryId => integer().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get scheduledItemId => integer().nullable().references(
    ScheduledItems,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get direction => text()(); // income | expense
  BoolColumn get isAntExpense => boolean().withDefault(const Constant(false))();

  /// Todos los importes se almacenan como enteros positivos en centavos.
  IntColumn get amountCents => integer()();
  DateTimeColumn get date => dateTime()();
  TextColumn get periodKey => text().nullable()(); // YYYY-MM
  IntColumn get installmentNumber => integer().nullable()();
  BlobColumn get encryptedDescription => blob().nullable()();
  BlobColumn get encryptedNote => blob().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  TextColumn get uuid => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

// -----------------------------------------------------------------------------
// ALERT LOG
// Registro de alertas inteligentes ya mostradas (descartadas) por el usuario.
// -----------------------------------------------------------------------------
@DataClassName('AlertLogEntry')
class AlertLog extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get alertKey => text()();

  DateTimeColumn get shownAt => dateTime().withDefault(currentDateAndTime)();
}

// -----------------------------------------------------------------------------
// EXCHANGE RATES
// Tasas de cambio respecto al dólar (1 USD = rateToBase unidades de currency).
// USD no se almacena: siempre se considera tasa 1.0.
// -----------------------------------------------------------------------------
class ExchangeRates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get currency => text()();
  RealColumn get rateToBase => real()();
  DateTimeColumn get fetchedAt => dateTime()();
  TextColumn get source =>
      text()(); // 'dolarapi' | 'pydolarve' | 'manual' | 'cache'
}

// -----------------------------------------------------------------------------
// DATABASE
// -----------------------------------------------------------------------------
@DriftDatabase(
  tables: [
    Profiles,
    Banks,
    Categories,
    ScheduledItems,
    Templates,
    Transactions,
    AlertLog,
    ExchangeRates,
    Products,
    InventoryMovements,
    Customers,
    Sales,
    SaleLines,
    Suppliers,
    Purchases,
    PurchaseLines,
    Shipments,
    ShipmentEvents,
    SavingsGoals,
    SavingsContributions,
    Debts,
    DebtPayments,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.e);

  // Versión 16 (QA-2 B2): uuid, updated_at y deleted_at en sale_lines y
  // purchase_lines para permitir soft-delete y merge LWW por línea.
  // v17: Seguridad de PIN (pin_kdf_iterations, failed_attempts, locked_until).
  // v18: Moneda preferida por defecto VES para perfiles nuevos (no destructiva;
  // los perfiles existentes conservan su moneda preferida actual).
  @override
  int get schemaVersion => 18;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndexesAndGuards();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        throw StateError(
          'No se puede migrar automáticamente desde la versión $from. '
          'Haz una copia de seguridad y proporciona el esquema de esa '
          'versión para preparar una migración segura.',
        );
      }
      if (from < 4) {
        await _ensureProfileColumns(m);
      }
      if (from < 5) {
        await _ensureV5ColumnsAndTables(m);
      }
      if (from < 6) {
        await _ensureV6ColumnsAndTables(m);
      }
      if (from < 7) {
        await _ensureV7ColumnsAndTables(m);
      }
      if (from < 8) {
        await _ensureV8ColumnsAndIndexes(m);
      }
      if (from < 9) {
        await _ensureV9ColumnsAndTables(m);
      }
      if (from < 10) {
        await _ensureV10ColumnsAndTables(m);
      }
      if (from < 11) {
        await _ensureV11ColumnsAndTables(m);
      }
      if (from < 12) {
        await _ensureV12ColumnsAndTables(m);
      }
      if (from < 13) {
        await _ensureV13SavingsTables(m);
      }
      if (from < 14) {
        await _ensureV14DebtTables(m);
      }
      if (from < 15) {
        await _ensureV15SystemKey(m);
      }
      if (from < 16) {
        await _ensureV16LineSyncColumns(m);
      }
      if (from < 17) {
        await _ensureV17PinSecurityColumns(m);
      }
      if (from < 18) {
        // Migración no destructiva: el default VES aplica a nuevos perfiles;
        // los perfiles existentes mantienen su preferred_currency.
      }
      await _dropTriggers();
      await _createIndexesAndGuards();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA journal_mode = WAL');
      await customStatement('PRAGMA synchronous = NORMAL');
      await customStatement('PRAGMA temp_store = MEMORY');
      await _refreshGuardsIfOutdated();
    },
  );

  Future<void> _ensureV17PinSecurityColumns(Migrator m) async {
    final rows = await customSelect('PRAGMA table_info(profiles)').get();
    final cols = {for (final r in rows) r.read<String>('name')};
    if (!cols.contains('pin_kdf_iterations')) {
      await m.addColumn(profiles, profiles.pinKdfIterations);
    }
    if (!cols.contains('failed_attempts')) {
      await m.addColumn(profiles, profiles.failedAttempts);
    }
    if (!cols.contains('locked_until')) {
      await m.addColumn(profiles, profiles.lockedUntil);
    }
    await customStatement(
      'UPDATE profiles SET pin_kdf_iterations = 120000 '
      'WHERE pin_kdf_iterations IS NULL',
    );
    await customStatement(
      'UPDATE profiles SET failed_attempts = 0 WHERE failed_attempts IS NULL',
    );
  }

  Future<void> _ensureV5ColumnsAndTables(Migrator m) async {
    Future<Set<String>> columnsOf(String tableName) async {
      final rows = await customSelect('PRAGMA table_info($tableName)').get();
      return {for (final r in rows) r.read<String>('name')};
    }

    final catCols = await columnsOf('categories');
    if (!catCols.contains('parent_id')) {
      await m.addColumn(categories, categories.parentId);
    }
    if (!catCols.contains('monthly_budget_cents')) {
      await m.addColumn(categories, categories.monthlyBudgetCents);
    }

    final schedCols = await columnsOf('scheduled_items');
    if (!schedCols.contains('interval_months')) {
      await m.addColumn(scheduledItems, scheduledItems.intervalMonths);
    }

    final txCols = await columnsOf('transactions');
    if (!txCols.contains('encrypted_note')) {
      await m.addColumn(transactions, transactions.encryptedNote);
    }

    final templatesExists = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'templates'",
    ).getSingleOrNull();
    if (templatesExists == null) {
      await m.createTable(templates);
    }
  }

  Future<void> _ensureV6ColumnsAndTables(Migrator m) async {
    final rows = await customSelect('PRAGMA table_info(profiles)').get();
    final existing = {for (final r in rows) r.read<String>('name')};
    if (!existing.contains('smart_alerts_enabled')) {
      await customStatement(
        'ALTER TABLE profiles ADD COLUMN smart_alerts_enabled INTEGER NOT NULL DEFAULT 1',
      );
    }

    final alertLogExists = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'alert_log'",
    ).getSingleOrNull();
    if (alertLogExists == null) {
      await m.createTable(alertLog);
    }
  }

  Future<void> _ensureV7ColumnsAndTables(Migrator m) async {
    Future<Set<String>> columnsOf(String tableName) async {
      final rows = await customSelect('PRAGMA table_info($tableName)').get();
      return {for (final r in rows) r.read<String>('name')};
    }

    final profileCols = await columnsOf('profiles');
    if (!profileCols.contains('preferred_currency')) {
      await m.addColumn(profiles, profiles.preferredCurrency);
    }

    final bankCols = await columnsOf('banks');
    if (!bankCols.contains('last_reconciliation_date')) {
      await m.addColumn(banks, banks.lastReconciliationDate);
    }
    if (!bankCols.contains('last_reconciliation_balance_cents')) {
      await m.addColumn(banks, banks.lastReconciliationBalanceCents);
    }

    final ratesExists = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'exchange_rates'",
    ).getSingleOrNull();
    if (ratesExists == null) {
      await m.createTable(exchangeRates);
    }
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_rates_currency_date '
      'ON exchange_rates(currency, fetched_at DESC)',
    );
  }

  Future<void> _ensureV8ColumnsAndIndexes(Migrator m) async {
    Future<Set<String>> columnsOf(String tableName) async {
      final rows = await customSelect('PRAGMA table_info($tableName)').get();
      return {for (final r in rows) r.read<String>('name')};
    }

    final profileCols = await columnsOf('profiles');
    if (!profileCols.contains('uuid')) {
      await customStatement(
        "ALTER TABLE profiles ADD COLUMN uuid TEXT NOT NULL DEFAULT ''",
      );
    }

    const syncTables = [
      'banks',
      'categories',
      'scheduled_items',
      'templates',
      'transactions',
    ];
    for (final table in syncTables) {
      final cols = await columnsOf(table);
      if (!cols.contains('uuid')) {
        await customStatement(
          "ALTER TABLE $table ADD COLUMN uuid TEXT NOT NULL DEFAULT ''",
        );
      }
      if (!cols.contains('updated_at')) {
        await customStatement(
          'ALTER TABLE $table ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (!cols.contains('deleted_at')) {
        await customStatement(
          'ALTER TABLE $table ADD COLUMN deleted_at INTEGER NULL',
        );
      }
    }

    // Rellena UUID y updated_at para filas existentes (uuid se genera en Dart).
    const uuid = Uuid();
    for (final table in ['profiles', ...syncTables]) {
      final pending = await customSelect(
        "SELECT id FROM $table WHERE uuid IS NULL OR uuid = ''",
      ).get();
      for (final row in pending) {
        final id = row.read<int>('id');
        await customStatement('UPDATE $table SET uuid = ? WHERE id = ?', [
          uuid.v4(),
          id,
        ]);
      }
      if (table != 'profiles') {
        await customStatement(
          'UPDATE $table SET updated_at = CAST(strftime(\'%s\', \'now\') AS INTEGER) '
          'WHERE updated_at IS NULL OR updated_at = 0',
        );
      }
    }
  }

  Future<void> _ensureV9ColumnsAndTables(Migrator m) async {
    Future<Set<String>> columnsOf(String tableName) async {
      final rows = await customSelect('PRAGMA table_info($tableName)').get();
      return {for (final r in rows) r.read<String>('name')};
    }

    final profileCols = await columnsOf('profiles');
    if (!profileCols.contains('profile_type')) {
      await m.addColumn(profiles, profiles.profileType);
    }
    if (!profileCols.contains('business_name')) {
      await m.addColumn(profiles, profiles.businessName);
    }
    if (!profileCols.contains('tax_id')) {
      await m.addColumn(profiles, profiles.taxId);
    }

    final existingTables = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ).get();
    final tableNames = {
      for (final row in existingTables) row.read<String>('name'),
    };
    if (!tableNames.contains('products')) {
      await m.createTable(products);
    }
    if (!tableNames.contains('inventory_movements')) {
      await m.createTable(inventoryMovements);
    }

    // Backfill explícito para perfiles existentes.
    await customStatement(
      "UPDATE profiles SET profile_type = 'personal' "
      "WHERE profile_type IS NULL OR profile_type = ''",
    );
  }

  Future<void> _ensureV10ColumnsAndTables(Migrator m) async {
    final existingTables = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ).get();
    final tableNames = {
      for (final row in existingTables) row.read<String>('name'),
    };
    if (!tableNames.contains('customers')) {
      await m.createTable(customers);
    }
    if (!tableNames.contains('sales')) {
      await m.createTable(sales);
    }
    if (!tableNames.contains('sale_lines')) {
      await m.createTable(saleLines);
    }
  }

  Future<void> _ensureV11ColumnsAndTables(Migrator m) async {
    final existingTables = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ).get();
    final tableNames = {
      for (final row in existingTables) row.read<String>('name'),
    };
    if (!tableNames.contains('suppliers')) {
      await m.createTable(suppliers);
    }
    if (!tableNames.contains('purchases')) {
      await m.createTable(purchases);
    }
    if (!tableNames.contains('purchase_lines')) {
      await m.createTable(purchaseLines);
    }
  }

  Future<void> _ensureV12ColumnsAndTables(Migrator m) async {
    final existingTables = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ).get();
    final tableNames = {
      for (final row in existingTables) row.read<String>('name'),
    };
    if (!tableNames.contains('shipments')) {
      await m.createTable(shipments);
    }
    if (!tableNames.contains('shipment_events')) {
      await m.createTable(shipmentEvents);
    }
  }

  Future<void> _ensureV13SavingsTables(Migrator m) async {
    final existingTables = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ).get();
    final tableNames = {
      for (final row in existingTables) row.read<String>('name'),
    };
    if (!tableNames.contains('savings_goals')) {
      await m.createTable(savingsGoals);
    }
    if (!tableNames.contains('savings_contributions')) {
      await m.createTable(savingsContributions);
    }
  }

  Future<void> _ensureV14DebtTables(Migrator m) async {
    final existingTables = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ).get();
    final tableNames = {
      for (final row in existingTables) row.read<String>('name'),
    };
    if (!tableNames.contains('debts')) {
      await m.createTable(debts);
    }
    if (!tableNames.contains('debt_payments')) {
      await m.createTable(debtPayments);
    }
  }

  /// v15: añade `categories.system_key` (nullable, aditiva). El backfill de
  /// datos se ejecuta en Dart al activar una sesión (`backfillSystemKeys`),
  /// porque los nombres están cifrados y durante una migración no siempre hay
  /// una master key en memoria.
  Future<void> _ensureV15SystemKey(Migrator m) async {
    final rows = await customSelect('PRAGMA table_info(categories)').get();
    final existing = {for (final r in rows) r.read<String>('name')};
    if (!existing.contains('system_key')) {
      await m.addColumn(categories, categories.systemKey);
    }
  }

  /// v16 (QA-2 B2): añade `uuid`, `updated_at` y `deleted_at` a `sale_lines` y
  /// `purchase_lines`, hace backfill de UUID v4 para filas existentes y crea
  /// los índices únicos/parciales correspondientes.
  Future<void> _ensureV16LineSyncColumns(Migrator m) async {
    Future<Set<String>> columnsOf(String tableName) async {
      final rows = await customSelect('PRAGMA table_info($tableName)').get();
      return {for (final r in rows) r.read<String>('name')};
    }

    const uuidGen = Uuid();
    for (final table in const ['sale_lines', 'purchase_lines']) {
      final cols = await columnsOf(table);
      if (!cols.contains('uuid')) {
        await customStatement(
          "ALTER TABLE $table ADD COLUMN uuid TEXT NOT NULL DEFAULT ''",
        );
      }
      if (!cols.contains('updated_at')) {
        await customStatement(
          'ALTER TABLE $table ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (!cols.contains('deleted_at')) {
        await customStatement(
          'ALTER TABLE $table ADD COLUMN deleted_at INTEGER NULL',
        );
      }

      final pending = await customSelect(
        "SELECT id FROM $table WHERE uuid IS NULL OR uuid = ''",
      ).get();
      for (final row in pending) {
        final id = row.read<int>('id');
        await customStatement('UPDATE $table SET uuid = ? WHERE id = ?', [
          uuidGen.v4(),
          id,
        ]);
      }
      await customStatement(
        "UPDATE $table SET updated_at = CAST(strftime('%s', 'now') AS INTEGER) "
        'WHERE updated_at IS NULL OR updated_at = 0',
      );
    }
  }

  /// Mapea nombres históricos de categorías a claves estables de sistema.
  /// Se usa tanto en el backfill v15 como en la resolución por nombre de
  /// `FinancesRepository` para filas legadas.
  static String? systemKeyForLegacyName(String rawName) {
    final normalized = rawName.trim().toLowerCase();
    switch (normalized) {
      case 'ventas':
        return 'sales';
      case 'costo de ventas':
        return 'cost_of_sales';
      case 'préstamos':
      case 'prestamos':
        return 'loan_payment';
      case 'ajuste de reconciliación':
      case 'ajuste de reconciliacion':
        return 'reconcile_adjustment';
      default:
        return null;
    }
  }

  /// Backfill idempotente de `categories.system_key` con la sesión activa.
  ///
  /// Las categorías cuyo nombre fue renombrado no se pueden inferir y quedan
  /// con `system_key = NULL` (siguen funcionando como categorías normales).
  /// Si ya existe una categoría viva con la misma clave y dirección en el
  /// perfil, no se sobrescribe ni se duplica la clave.
  Future<void> backfillSystemKeys(ProfileSession session) async {
    final profileId = session.profileId;
    if (profileId == null || session.isDisposed) return;

    final rows = await customSelect(
      'SELECT id, direction, encrypted_name, system_key '
      'FROM categories WHERE profile_id = ? AND deleted_at IS NULL '
      'ORDER BY id ASC',
      variables: [Variable.withInt(profileId)],
    ).get();

    final assigned = <String>{};
    for (final row in rows) {
      final existingKey = row.readNullable<String>('system_key');
      final direction = row.read<String>('direction');
      if (existingKey != null) {
        assigned.add('$direction:$existingKey');
      }
    }

    for (final row in rows) {
      final existingKey = row.readNullable<String>('system_key');
      if (existingKey != null) continue;

      final blob = row.read<Uint8List>('encrypted_name');
      String decoded;
      try {
        decoded = await session.decryptString(blob);
      } catch (_) {
        // Blob corrupto: se omite; las vistas lo marcarán al listarse.
        continue;
      }
      final key = systemKeyForLegacyName(decoded);
      if (key == null) continue;

      final direction = row.read<String>('direction');
      final token = '$direction:$key';
      if (!assigned.add(token)) continue;

      final id = row.read<int>('id');
      await customStatement(
        'UPDATE categories SET system_key = ? '
        'WHERE id = ? AND system_key IS NULL',
        [key, id],
      );
    }
  }

  Future<void> _ensureProfileColumns(Migrator m) async {
    final rows = await customSelect('PRAGMA table_info(profiles)').get();
    final existing = {for (final r in rows) r.read<String>('name')};
    if (!existing.contains('name')) {
      await customStatement(
        "ALTER TABLE profiles ADD COLUMN name TEXT NOT NULL DEFAULT 'Perfil'",
      );
    }
    if (!existing.contains('encrypted_recovery_code')) {
      await m.addColumn(profiles, profiles.encryptedRecoveryCode);
    }
    if (!existing.contains('encrypted_master_key_with_pin')) {
      await customStatement(
        "ALTER TABLE profiles ADD COLUMN encrypted_master_key_with_pin BLOB NOT NULL DEFAULT X''",
      );
    }
    if (!existing.contains('recovery_salt')) {
      await customStatement(
        "ALTER TABLE profiles ADD COLUMN recovery_salt BLOB NOT NULL DEFAULT X''",
      );
    }
    if (!existing.contains('recovery_code_hash')) {
      await customStatement(
        "ALTER TABLE profiles ADD COLUMN recovery_code_hash BLOB NOT NULL DEFAULT X''",
      );
    }
    if (!existing.contains('encrypted_master_key_with_recovery')) {
      await customStatement(
        "ALTER TABLE profiles ADD COLUMN encrypted_master_key_with_recovery BLOB NOT NULL DEFAULT X''",
      );
    }
  }

  /// Los triggers pueden evolucionar sin cambiar columnas ni versión de
  /// esquema. Si una base existente conserva una versión anterior del trigger
  /// de transacciones (que rechazaba importes cero usados para omitir un mes),
  /// se regeneran los guards al abrir.
  Future<void> _refreshGuardsIfOutdated() async {
    final row = await customSelect(
      "SELECT sql FROM sqlite_master WHERE type = 'trigger' "
      "AND name = 'trg_transactions_validate_insert'",
    ).getSingleOrNull();
    final sql = row?.read<String?>('sql') ?? '';
    final updateRow = await customSelect(
      "SELECT sql FROM sqlite_master WHERE type = 'trigger' "
      "AND name = 'trg_transactions_validate_update'",
    ).getSingleOrNull();
    final updateSql = updateRow?.read<String?>('sql') ?? '';
    final invRow = await customSelect(
      "SELECT sql FROM sqlite_master WHERE type = 'trigger' "
      "AND name = 'trg_inv_validate_out'",
    ).getSingleOrNull();
    final invSql = invRow?.read<String?>('sql') ?? '';
    final customersActiveIndex = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'index' "
      "AND name = 'idx_customers_profile_active'",
    ).getSingleOrNull();
    final upToDate =
        sql.contains('NEW.amount_cents = 0') &&
        updateSql.contains('s.deleted_at IS NULL') &&
        invSql.contains('stock_insufficient') &&
        customersActiveIndex != null;
    if (upToDate) return;
    await _dropTriggers();
    await _createIndexesAndGuards();
  }

  Future<void> _dropTriggers() async {
    const triggerNames = [
      'trg_categories_validate_insert',
      'trg_categories_validate_update',
      'trg_banks_validate_profile_update',
      'trg_profiles_budget_insert',
      'trg_profiles_budget_update',
      'trg_scheduled_validate_insert',
      'trg_scheduled_validate_update',
      'trg_templates_validate_insert',
      'trg_templates_validate_update',
      'trg_transactions_validate_insert',
      'trg_transactions_validate_update',
      'trg_inv_validate_out',
    ];
    for (final name in triggerNames) {
      await customStatement('DROP TRIGGER IF EXISTS $name');
    }
  }

  Future<void> _createIndexesAndGuards() async {
    // Índices estándar para consultas habituales y claves foráneas.
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_banks_profile_active '
      'ON banks(profile_id, is_active)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_categories_profile_direction '
      'ON categories(profile_id, direction)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_categories_profile_parent '
      'ON categories(profile_id, parent_id)',
    );
    // v15: búsqueda de categorías de sistema por clave estable (B10).
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_cat_system_key '
      'ON categories(profile_id, direction, system_key) '
      'WHERE system_key IS NOT NULL',
    );
    // Búsqueda de productos por SKU/código de barras (QA-1 P2).
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_products_sku '
      'ON products(sku) WHERE deleted_at IS NULL',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_products_barcode '
      'ON products(barcode) WHERE deleted_at IS NULL',
    );
    // Enlaces venta/compra -> transacción (QA-1 P2).
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_sales_transaction '
      'ON sales(transaction_id) WHERE deleted_at IS NULL',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_purchases_transaction '
      'ON purchases(transaction_id) WHERE deleted_at IS NULL',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_profile_period '
      'ON transactions(profile_id, period_key)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_templates_profile_usage '
      'ON templates(profile_id, usage_count DESC, id DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_sched_profile_kind_active '
      'ON scheduled_items(profile_id, kind, is_active)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_sched_bank '
      'ON scheduled_items(bank_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_sched_category '
      'ON scheduled_items(category_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_profile_date '
      'ON transactions(profile_id, date DESC, id DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_profile_direction_date '
      'ON transactions(profile_id, direction, date DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_profile_schedule_period '
      'ON transactions(profile_id, scheduled_item_id, period_key)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_profile_ant_date '
      'ON transactions(profile_id, is_ant_expense, date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_profile_bank_date '
      'ON transactions(profile_id, bank_id, date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_profile_category_date '
      'ON transactions(profile_id, category_id, date)',
    );

    // Índices únicos parciales para garantizar unicidad en B-Tree sin EXISTS.
    // Se regeneran para excluir filas con soft-delete.
    await customStatement('DROP INDEX IF EXISTS idx_tx_unique_sched_period');
    await customStatement(
      'CREATE UNIQUE INDEX idx_tx_unique_sched_period '
      'ON transactions(profile_id, scheduled_item_id, direction, period_key) '
      'WHERE scheduled_item_id IS NOT NULL AND period_key IS NOT NULL '
      'AND deleted_at IS NULL',
    );
    await customStatement(
      'DROP INDEX IF EXISTS idx_tx_unique_sched_installment',
    );
    await customStatement(
      'CREATE UNIQUE INDEX idx_tx_unique_sched_installment '
      'ON transactions(profile_id, scheduled_item_id, installment_number) '
      'WHERE scheduled_item_id IS NOT NULL AND installment_number IS NOT NULL '
      'AND deleted_at IS NULL',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_uuid ON profiles(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_banks_uuid ON banks(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_cats_uuid ON categories(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_sched_uuid '
      'ON scheduled_items(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_tx_uuid ON transactions(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_tmpl_uuid ON templates(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_products_uuid ON products(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_inv_uuid '
      'ON inventory_movements(uuid)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_products_profile '
      'ON products(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_inv_prod_date '
      'ON inventory_movements(profile_id, product_id, date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_inv_deleted '
      'ON inventory_movements(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_customers_uuid '
      'ON customers(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_sales_uuid ON sales(uuid)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_customers_profile '
      'ON customers(profile_id, deleted_at)',
    );
    // QA-3 I3: clientes activos por perfil (listCustomers con includeInactive=false).
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_customers_profile_active '
      'ON customers(profile_id, is_active, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_sales_profile_date '
      'ON sales(profile_id, date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_sales_deleted '
      'ON sales(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_salelines_sale '
      'ON sale_lines(sale_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_salelines_product '
      'ON sale_lines(product_id)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_salelines_uuid '
      'ON sale_lines(uuid)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_salelines_deleted '
      'ON sale_lines(sale_id, deleted_at)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_suppliers_uuid '
      'ON suppliers(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_purchases_uuid '
      'ON purchases(uuid)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_suppliers_profile '
      'ON suppliers(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_purchases_profile_date '
      'ON purchases(profile_id, date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_purchases_deleted '
      'ON purchases(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_purchaselines_purchase '
      'ON purchase_lines(purchase_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_purchaselines_product '
      'ON purchase_lines(product_id)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_purchaselines_uuid '
      'ON purchase_lines(uuid)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_purchaselines_deleted '
      'ON purchase_lines(purchase_id, deleted_at)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_shipments_uuid '
      'ON shipments(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_shipment_events_uuid '
      'ON shipment_events(uuid)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_shipments_profile '
      'ON shipments(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_shipments_status '
      'ON shipments(profile_id, status)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_shipment_events_shipment '
      'ON shipment_events(shipment_id, created_at)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_goals_uuid '
      'ON savings_goals(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_contrib_uuid '
      'ON savings_contributions(uuid)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_goals_profile '
      'ON savings_goals(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_goals_profile_active '
      'ON savings_goals(profile_id, is_active, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_contrib_goal_date '
      'ON savings_contributions(goal_id, date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_contrib_goal_deleted '
      'ON savings_contributions(profile_id, goal_id, deleted_at)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_debts_uuid ON debts(uuid)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_debt_payments_uuid '
      'ON debt_payments(uuid)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_debts_profile '
      'ON debts(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_debts_profile_dir '
      'ON debts(profile_id, direction, is_active, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_debt_payments_debt_date '
      'ON debt_payments(debt_id, date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_debt_payments_profile_deleted '
      'ON debt_payments(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_deleted '
      'ON transactions(profile_id, deleted_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tx_updated '
      'ON transactions(profile_id, updated_at)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_alert_log_profile_key '
      'ON alert_log(profile_id, alert_key)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_rates_currency_date '
      'ON exchange_rates(currency, fetched_at DESC)',
    );

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_categories_validate_insert
      BEFORE INSERT ON categories
      BEGIN
        SELECT CASE
          WHEN NEW.direction NOT IN ('income', 'expense')
          THEN RAISE(ABORT, 'La dirección de la categoría no es válida')
        END;
        SELECT CASE
          WHEN NEW.monthly_budget_cents IS NOT NULL AND NEW.monthly_budget_cents < 0
          THEN RAISE(ABORT, 'El presupuesto mensual de la categoría no puede ser negativo')
        END;
        SELECT CASE
          WHEN NEW.parent_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM categories c
            WHERE c.id = NEW.parent_id
              AND c.profile_id = NEW.profile_id
              AND c.direction = NEW.direction
          )
          THEN RAISE(ABORT, 'La categoría padre no corresponde al perfil o dirección')
        END;
      END
    ''');
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_categories_validate_update
      BEFORE UPDATE OF profile_id, direction, parent_id, monthly_budget_cents ON categories
      BEGIN
        SELECT CASE
          WHEN NEW.direction NOT IN ('income', 'expense')
          THEN RAISE(ABORT, 'La dirección de la categoría no es válida')
        END;
        SELECT CASE
          WHEN NEW.monthly_budget_cents IS NOT NULL AND NEW.monthly_budget_cents < 0
          THEN RAISE(ABORT, 'El presupuesto mensual de la categoría no puede ser negativo')
        END;
        SELECT CASE
          WHEN NEW.parent_id IS NOT NULL AND (
            NEW.parent_id = OLD.id OR NOT EXISTS (
              SELECT 1 FROM categories c
              WHERE c.id = NEW.parent_id
                AND c.profile_id = NEW.profile_id
                AND c.direction = NEW.direction
            )
          )
          THEN RAISE(ABORT, 'La categoría padre no es válida para esta categoría')
        END;
        SELECT CASE
          WHEN EXISTS (
            SELECT 1 FROM categories c
            WHERE c.parent_id = OLD.id
              AND (c.profile_id <> NEW.profile_id OR c.direction <> NEW.direction)
          )
          THEN RAISE(ABORT, 'No puedes cambiar el perfil o la dirección de una categoría que tiene subcategorías')
        END;
        SELECT CASE
          WHEN EXISTS (
            SELECT 1 FROM transactions t
            WHERE t.category_id = OLD.id
              AND (t.profile_id <> NEW.profile_id OR t.direction <> NEW.direction)
          )
          THEN RAISE(ABORT, 'No puedes cambiar el perfil o la dirección de una categoría que ya tiene movimientos')
        END;
        SELECT CASE
          WHEN EXISTS (
            SELECT 1 FROM scheduled_items s
            WHERE s.category_id = OLD.id
              AND (s.profile_id <> NEW.profile_id OR
                (s.kind = 'income' AND NEW.direction <> 'income') OR
                (s.kind <> 'income' AND NEW.direction <> 'expense'))
          )
          THEN RAISE(ABORT, 'No puedes cambiar el perfil o la dirección de una categoría que ya está programada')
        END;
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_banks_validate_profile_update
      BEFORE UPDATE OF profile_id ON banks
      BEGIN
        SELECT CASE
          WHEN EXISTS (
            SELECT 1 FROM transactions t
            WHERE t.bank_id = OLD.id AND t.profile_id <> NEW.profile_id
          ) OR EXISTS (
            SELECT 1 FROM scheduled_items s
            WHERE s.bank_id = OLD.id AND s.profile_id <> NEW.profile_id
          ) OR EXISTS (
            SELECT 1 FROM templates tpl
            WHERE tpl.bank_id = OLD.id AND tpl.profile_id <> NEW.profile_id
          )
          THEN RAISE(ABORT, 'No puedes cambiar de perfil un banco que ya tiene movimientos, plantillas o programaciones')
        END;
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_profiles_budget_insert
      BEFORE INSERT ON profiles
      WHEN NEW.monthly_ant_budget_cents IS NOT NULL AND NEW.monthly_ant_budget_cents < 0
      BEGIN
        SELECT RAISE(ABORT, 'El presupuesto mensual no puede ser negativo');
      END
    ''');
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_profiles_budget_update
      BEFORE UPDATE OF monthly_ant_budget_cents ON profiles
      WHEN NEW.monthly_ant_budget_cents IS NOT NULL AND NEW.monthly_ant_budget_cents < 0
      BEGIN
        SELECT RAISE(ABORT, 'El presupuesto mensual no puede ser negativo');
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_scheduled_validate_insert
      BEFORE INSERT ON scheduled_items
      BEGIN
        SELECT CASE
          WHEN NEW.kind NOT IN ('income', 'fixed_expense', 'installment')
          THEN RAISE(ABORT, 'El tipo de programación no es válido')
        END;
        SELECT CASE
          WHEN NEW.amount_cents <= 0
          THEN RAISE(ABORT, 'El importe programado debe ser mayor que cero')
        END;
        SELECT CASE
          WHEN NEW.interval_months < 1
          THEN RAISE(ABORT, 'El intervalo en meses debe ser al menos 1')
        END;
        SELECT CASE
          WHEN NEW.kind IN ('income', 'fixed_expense')
            AND (NEW.day_of_month IS NULL OR NEW.day_of_month < 1 OR NEW.day_of_month > 31)
          THEN RAISE(ABORT, 'El día de la programación debe estar entre 1 y 31')
        END;
        SELECT CASE
          WHEN NEW.kind = 'installment'
            AND (NEW.total_installments IS NULL OR NEW.total_installments <= 0 OR NEW.day_of_month IS NOT NULL)
          THEN RAISE(ABORT, 'La compra debe tener un número válido de cuotas')
        END;
        SELECT CASE
          WHEN NEW.bank_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM banks b
            WHERE b.id = NEW.bank_id AND b.profile_id = NEW.profile_id
          )
          THEN RAISE(ABORT, 'El banco no pertenece al perfil')
        END;
        SELECT CASE
          WHEN NEW.category_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM categories c
            WHERE c.id = NEW.category_id
              AND c.profile_id = NEW.profile_id
              AND c.direction = CASE WHEN NEW.kind = 'income' THEN 'income' ELSE 'expense' END
          )
          THEN RAISE(ABORT, 'La categoría no corresponde al perfil o al tipo de programación')
        END;
      END
    ''');
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_scheduled_validate_update
      BEFORE UPDATE OF profile_id, kind, bank_id, category_id, amount_cents,
        day_of_month, interval_months, total_installments ON scheduled_items
      BEGIN
        SELECT CASE
          WHEN NEW.kind NOT IN ('income', 'fixed_expense', 'installment')
          THEN RAISE(ABORT, 'El tipo de programación no es válido')
        END;
        SELECT CASE
          WHEN NEW.amount_cents <= 0
          THEN RAISE(ABORT, 'El importe programado debe ser mayor que cero')
        END;
        SELECT CASE
          WHEN NEW.interval_months < 1
          THEN RAISE(ABORT, 'El intervalo en meses debe ser al menos 1')
        END;
        SELECT CASE
          WHEN NEW.kind IN ('income', 'fixed_expense')
            AND (NEW.day_of_month IS NULL OR NEW.day_of_month < 1 OR NEW.day_of_month > 31)
          THEN RAISE(ABORT, 'El día de la programación debe estar entre 1 y 31')
        END;
        SELECT CASE
          WHEN NEW.kind = 'installment'
            AND (NEW.total_installments IS NULL OR NEW.total_installments <= 0 OR NEW.day_of_month IS NOT NULL)
          THEN RAISE(ABORT, 'La compra debe tener un número válido de cuotas')
        END;
        SELECT CASE
          WHEN NEW.bank_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM banks b
            WHERE b.id = NEW.bank_id AND b.profile_id = NEW.profile_id
          )
          THEN RAISE(ABORT, 'El banco no pertenece al perfil')
        END;
        SELECT CASE
          WHEN NEW.category_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM categories c
            WHERE c.id = NEW.category_id
              AND c.profile_id = NEW.profile_id
              AND c.direction = CASE WHEN NEW.kind = 'income' THEN 'income' ELSE 'expense' END
          )
          THEN RAISE(ABORT, 'La categoría no corresponde al perfil o al tipo de programación')
        END;
        SELECT CASE
          WHEN EXISTS (
            SELECT 1 FROM transactions t
            WHERE t.scheduled_item_id = OLD.id
              AND (
                t.profile_id <> NEW.profile_id OR
                (NEW.kind = 'income' AND (t.direction <> 'income' OR t.installment_number IS NOT NULL OR t.period_key IS NULL)) OR
                (NEW.kind = 'fixed_expense' AND (t.direction <> 'expense' OR t.installment_number IS NOT NULL OR t.period_key IS NULL)) OR
                (NEW.kind = 'installment' AND (t.direction <> 'expense' OR t.installment_number IS NULL OR t.installment_number < 1 OR t.installment_number > NEW.total_installments))
              )
          )
          THEN RAISE(ABORT, 'La modificación contradice movimientos ya registrados para esta programación')
        END;
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_templates_validate_insert
      BEFORE INSERT ON templates
      BEGIN
        SELECT CASE
          WHEN NEW.direction NOT IN ('income', 'expense')
          THEN RAISE(ABORT, 'La dirección de la plantilla no es válida')
        END;
        SELECT CASE
          WHEN NEW.amount_cents IS NOT NULL AND NEW.amount_cents <= 0
          THEN RAISE(ABORT, 'El importe de la plantilla debe ser mayor que cero')
        END;
        SELECT CASE
          WHEN NEW.is_ant_expense = 1 AND NEW.direction <> 'expense'
          THEN RAISE(ABORT, 'Una plantilla de gasto hormiga debe ser un egreso')
        END;
        SELECT CASE
          WHEN NEW.usage_count < 0
          THEN RAISE(ABORT, 'El contador de usos no puede ser negativo')
        END;
        SELECT CASE
          WHEN NEW.bank_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM banks b
            WHERE b.id = NEW.bank_id AND b.profile_id = NEW.profile_id
          )
          THEN RAISE(ABORT, 'El banco de la plantilla no pertenece al perfil')
        END;
        SELECT CASE
          WHEN NEW.category_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM categories c
            WHERE c.id = NEW.category_id
              AND c.profile_id = NEW.profile_id
              AND c.direction = NEW.direction
          )
          THEN RAISE(ABORT, 'La categoría de la plantilla no corresponde al perfil o dirección')
        END;
      END
    ''');
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_templates_validate_update
      BEFORE UPDATE OF profile_id, bank_id, category_id, direction, amount_cents,
        is_ant_expense, usage_count ON templates
      BEGIN
        SELECT CASE
          WHEN NEW.direction NOT IN ('income', 'expense')
          THEN RAISE(ABORT, 'La dirección de la plantilla no es válida')
        END;
        SELECT CASE
          WHEN NEW.amount_cents IS NOT NULL AND NEW.amount_cents <= 0
          THEN RAISE(ABORT, 'El importe de la plantilla debe ser mayor que cero')
        END;
        SELECT CASE
          WHEN NEW.is_ant_expense = 1 AND NEW.direction <> 'expense'
          THEN RAISE(ABORT, 'Una plantilla de gasto hormiga debe ser un egreso')
        END;
        SELECT CASE
          WHEN NEW.usage_count < 0
          THEN RAISE(ABORT, 'El contador de usos no puede ser negativo')
        END;
        SELECT CASE
          WHEN NEW.bank_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM banks b
            WHERE b.id = NEW.bank_id AND b.profile_id = NEW.profile_id
          )
          THEN RAISE(ABORT, 'El banco de la plantilla no pertenece al perfil')
        END;
        SELECT CASE
          WHEN NEW.category_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM categories c
            WHERE c.id = NEW.category_id
              AND c.profile_id = NEW.profile_id
              AND c.direction = NEW.direction
          )
          THEN RAISE(ABORT, 'La categoría de la plantilla no corresponde al perfil o dirección')
        END;
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_transactions_validate_insert
      BEFORE INSERT ON transactions
      BEGIN
        SELECT CASE
          WHEN NEW.direction NOT IN ('income', 'expense')
          THEN RAISE(ABORT, 'La dirección del movimiento no es válida')
        END;
        SELECT CASE
          WHEN NEW.amount_cents < 0
            OR (NEW.amount_cents = 0 AND (NEW.scheduled_item_id IS NULL OR NEW.period_key IS NULL))
          THEN RAISE(ABORT, 'El importe del movimiento debe ser mayor que cero')
        END;
        SELECT CASE
          WHEN NEW.is_ant_expense = 1 AND NEW.direction <> 'expense'
          THEN RAISE(ABORT, 'Un gasto hormiga debe ser un egreso')
        END;
        SELECT CASE
          WHEN NEW.period_key IS NOT NULL AND (
            length(NEW.period_key) <> 7 OR
            NEW.period_key NOT GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]' OR
            CAST(substr(NEW.period_key, 6, 2) AS INTEGER) NOT BETWEEN 1 AND 12
          )
          THEN RAISE(ABORT, 'El período debe tener formato YYYY-MM')
        END;
        SELECT CASE
          WHEN NEW.bank_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM banks b
            WHERE b.id = NEW.bank_id AND b.profile_id = NEW.profile_id
          )
          THEN RAISE(ABORT, 'El banco no pertenece al perfil')
        END;
        SELECT CASE
          WHEN NEW.category_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM categories c
            WHERE c.id = NEW.category_id
              AND c.profile_id = NEW.profile_id
              AND c.direction = NEW.direction
          )
          THEN RAISE(ABORT, 'La categoría no corresponde al perfil o al movimiento')
        END;
        SELECT CASE
          WHEN NEW.scheduled_item_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM scheduled_items s
            WHERE s.id = NEW.scheduled_item_id
              AND s.profile_id = NEW.profile_id
              AND (
                (s.kind = 'income' AND NEW.direction = 'income' AND NEW.installment_number IS NULL AND NEW.period_key IS NOT NULL) OR
                (s.kind = 'fixed_expense' AND NEW.direction = 'expense' AND NEW.installment_number IS NULL AND NEW.period_key IS NOT NULL) OR
                (s.kind = 'installment' AND NEW.direction = 'expense'
                  AND NEW.installment_number BETWEEN 1 AND s.total_installments)
              )
          )
          THEN RAISE(ABORT, 'El movimiento no coincide con su programación')
        END;
        SELECT CASE
          WHEN NEW.installment_number IS NOT NULL AND NEW.scheduled_item_id IS NULL
          THEN RAISE(ABORT, 'El pago de una cuota debe estar asociado a una compra')
        END;
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_transactions_validate_update
      BEFORE UPDATE OF profile_id, bank_id, category_id, scheduled_item_id,
        direction, amount_cents, is_ant_expense, period_key, installment_number
      ON transactions
      BEGIN
        SELECT CASE
          WHEN NEW.direction NOT IN ('income', 'expense')
          THEN RAISE(ABORT, 'La dirección del movimiento no es válida')
        END;
        SELECT CASE
          WHEN NEW.amount_cents < 0
            OR (NEW.amount_cents = 0 AND (NEW.scheduled_item_id IS NULL OR NEW.period_key IS NULL))
          THEN RAISE(ABORT, 'El importe del movimiento debe ser mayor que cero')
        END;
        SELECT CASE
          WHEN NEW.is_ant_expense = 1 AND NEW.direction <> 'expense'
          THEN RAISE(ABORT, 'Un gasto hormiga debe ser un egreso')
        END;
        SELECT CASE
          WHEN NEW.period_key IS NOT NULL AND (
            length(NEW.period_key) <> 7 OR
            NEW.period_key NOT GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]' OR
            CAST(substr(NEW.period_key, 6, 2) AS INTEGER) NOT BETWEEN 1 AND 12
          )
          THEN RAISE(ABORT, 'El período debe tener formato YYYY-MM')
        END;
        SELECT CASE
          WHEN NEW.bank_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM banks b
            WHERE b.id = NEW.bank_id AND b.profile_id = NEW.profile_id
          )
          THEN RAISE(ABORT, 'El banco no pertenece al perfil')
        END;
        SELECT CASE
          WHEN NEW.category_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM categories c
            WHERE c.id = NEW.category_id
              AND c.profile_id = NEW.profile_id
              AND c.direction = NEW.direction
          )
          THEN RAISE(ABORT, 'La categoría no corresponde al perfil o al movimiento')
        END;
        SELECT CASE
          WHEN NEW.scheduled_item_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM scheduled_items s
            WHERE s.id = NEW.scheduled_item_id
              AND s.profile_id = NEW.profile_id
              AND (
                (s.kind = 'income' AND NEW.direction = 'income' AND NEW.installment_number IS NULL AND NEW.period_key IS NOT NULL) OR
                (s.kind = 'fixed_expense' AND NEW.direction = 'expense' AND NEW.installment_number IS NULL AND NEW.period_key IS NOT NULL) OR
                (s.kind = 'installment' AND NEW.direction = 'expense'
                  AND NEW.installment_number BETWEEN 1 AND s.total_installments)
              )
          )
          THEN RAISE(ABORT, 'El movimiento no coincide con su programación')
        END;
        -- Permite editar movimientos de cuotas huérfanos cuyo padre fue eliminado
        -- (ON DELETE SET NULL), pero impide desligar manualmente una compra viva
        -- o asignar un installment_number nuevo sin scheduled_item_id.
        SELECT CASE
          WHEN NEW.installment_number IS NOT NULL
            AND NEW.scheduled_item_id IS NULL
            AND (
              OLD.installment_number IS NULL OR (
                OLD.scheduled_item_id IS NOT NULL AND EXISTS (
                  SELECT 1 FROM scheduled_items s
                  WHERE s.id = OLD.scheduled_item_id AND s.deleted_at IS NULL
                )
              )
            )
          THEN RAISE(ABORT, 'El pago de una cuota debe estar asociado a una compra')
        END;
      END
    ''');

    // QA-1 B1: el stock nunca puede quedar negativo. La validación ocurre en
    // la misma transacción de escritura que inserta la salida (SQLite serializa
    // escritores), cerrando la ventana de carrera de la validación en Dart.
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_inv_validate_out
      BEFORE INSERT ON inventory_movements
      WHEN NEW.type = 'out' AND NEW.deleted_at IS NULL
      BEGIN
        SELECT CASE
          WHEN COALESCE((
            SELECT SUM(CASE WHEN im.type = 'in' THEN im.quantity ELSE -im.quantity END)
            FROM inventory_movements im
            WHERE im.profile_id = NEW.profile_id
              AND im.product_id = NEW.product_id
              AND im.deleted_at IS NULL
              AND im.type IN ('in', 'out')
          ), 0) < NEW.quantity
          THEN RAISE(ABORT, 'stock_insufficient')
        END;
      END
    ''');
  }

  // ---------------------------------------------------------------------------
  // PERFILES
  // ---------------------------------------------------------------------------

  Future<List<Profile>> getAllProfiles() {
    return (select(profiles)..orderBy([
          (t) => OrderingTerm.desc(t.lastUsedAt),
          (t) => OrderingTerm.desc(t.createdAt),
          (t) => OrderingTerm.desc(t.id),
        ]))
        .get();
  }

  Future<Profile?> getProfileById(int profileId) {
    return (select(
      profiles,
    )..where((t) => t.id.equals(profileId))).getSingleOrNull();
  }

  Future<int> countProfiles() async {
    final countExpr = profiles.id.count();
    final row = await (selectOnly(
      profiles,
    )..addColumns([countExpr])).getSingle();
    return row.read(countExpr) ?? 0;
  }

  Future<int> insertProfile(ProfilesCompanion entry) {
    return into(profiles).insert(entry);
  }

  Future<void> markProfileActiveAndUsed(int profileId) {
    return transaction(() async {
      await update(profiles)
          .write(const ProfilesCompanion(isActive: Value(false)));
      await (update(profiles)..where((t) => t.id.equals(profileId))).write(
        ProfilesCompanion(
          isActive: const Value(true),
          lastUsedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  Future<void> clearActiveProfiles() {
    return update(profiles)
        .write(const ProfilesCompanion(isActive: Value(false)));
  }

  Future<void> updateProfilePin({
    required int profileId,
    required Uint8List salt,
    required Uint8List pinHash,
    required Uint8List encryptedMasterKeyWithPin,
    int? pinKdfIterations,
  }) async {
    await (update(profiles)..where((t) => t.id.equals(profileId))).write(
      ProfilesCompanion(
        salt: Value(salt),
        pinHash: Value(pinHash),
        encryptedMasterKeyWithPin: Value(encryptedMasterKeyWithPin),
        pinKdfIterations: pinKdfIterations == null
            ? const Value.absent()
            : Value(pinKdfIterations),
      ),
    );
  }

  Future<void> updateProfileLockout({
    required int profileId,
    required int failedAttempts,
    required DateTime? lockedUntil,
  }) async {
    await (update(profiles)..where((t) => t.id.equals(profileId))).write(
      ProfilesCompanion(
        failedAttempts: Value(failedAttempts),
        lockedUntil: Value(lockedUntil),
      ),
    );
  }

  Future<void> updateProfileSmartAlertsEnabled(
    int profileId,
    bool enabled,
  ) async {
    await (update(profiles)..where((t) => t.id.equals(profileId))).write(
      ProfilesCompanion(smartAlertsEnabled: Value(enabled)),
    );
  }

  Future<void> updateProfilePreferredCurrency(
    int profileId,
    String currency,
  ) async {
    await (update(profiles)..where((t) => t.id.equals(profileId))).write(
      ProfilesCompanion(preferredCurrency: Value(currency.toUpperCase())),
    );
  }

  /// Actualiza los datos comerciales del perfil (nombre comercial y RIF/NIT).
  Future<void> updateProfileBusinessInfo({
    required int profileId,
    required String? businessName,
    required String? taxId,
  }) async {
    await (update(profiles)..where((t) => t.id.equals(profileId))).write(
      ProfilesCompanion(businessName: Value(businessName), taxId: Value(taxId)),
    );
  }

  Future<void> updateProfileRecovery({
    required int profileId,
    required Uint8List recoverySalt,
    required Uint8List recoveryCodeHash,
    required Uint8List encryptedMasterKeyWithRecovery,
    required Uint8List? encryptedRecoveryCode,
  }) async {
    await (update(profiles)..where((t) => t.id.equals(profileId))).write(
      ProfilesCompanion(
        recoverySalt: Value(recoverySalt),
        recoveryCodeHash: Value(recoveryCodeHash),
        encryptedMasterKeyWithRecovery: Value(encryptedMasterKeyWithRecovery),
        encryptedRecoveryCode: Value(encryptedRecoveryCode),
      ),
    );
  }

  Future<int> deleteProfileById(int profileId) {
    return (delete(profiles)..where((t) => t.id.equals(profileId))).go();
  }

  Future<int> deleteAllProfiles() {
    return delete(profiles).go();
  }

  // ---------------------------------------------------------------------------
  // VALIDACIONES AUXILIARES
  // ---------------------------------------------------------------------------

  static final RegExp _periodKeyPattern = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');

  // validación real = trigger SQL; Dart solo sanity (assert solo en debug).
  void _assertPeriodKeySanity(String periodKey) {
    assert(_periodKeyPattern.hasMatch(periodKey));
  }

  void _validateDateRange(DateTime from, DateTime to) {
    if (!from.isBefore(to)) {
      throw ArgumentError(
        'La fecha inicial debe ser anterior a la fecha final.',
      );
    }
  }

  Future<Profile> _requireProfile(int profileId) async {
    final profile = await getProfileById(profileId);
    if (profile == null) {
      throw StateError('El perfil $profileId no existe.');
    }
    return profile;
  }

  Future<ScheduledItem> _requireScheduledItem({
    required int itemId,
    required int profileId,
    required String expectedKind,
    bool requireActive = true,
  }) async {
    final item =
        await (select(scheduledItems)..where(
              (t) =>
                  t.id.equals(itemId) &
                  t.profileId.equals(profileId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();

    if (item == null) {
      throw StateError('La programación no existe o no pertenece al perfil.');
    }
    if (item.kind != expectedKind) {
      throw StateError('La programación no es de tipo $expectedKind.');
    }
    if (requireActive && !item.isActive) {
      throw StateError('La programación está desactivada.');
    }
    if (item.amountCents <= 0) {
      throw StateError(
        'El importe de la programación debe ser mayor que cero.',
      );
    }
    return item;
  }

  Future<void> _ensureBankBelongsToProfile(int? bankId, int profileId) async {
    if (bankId == null) return;

    final bank =
        await (select(banks)..where(
              (t) =>
                  t.id.equals(bankId) &
                  t.profileId.equals(profileId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();

    if (bank == null) {
      throw ArgumentError('El banco seleccionado no pertenece al perfil.');
    }
  }

  Future<void> _ensureCategoryBelongsToProfile({
    required int? categoryId,
    required int profileId,
    required String direction,
  }) async {
    if (categoryId == null) return;

    final category =
        await (select(categories)..where(
              (t) =>
                  t.id.equals(categoryId) &
                  t.profileId.equals(profileId) &
                  t.direction.equals(direction) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();

    if (category == null) {
      throw ArgumentError(
        'La categoría seleccionada no pertenece al perfil o no corresponde al movimiento.',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // INGRESOS Y GASTOS FIJOS PROGRAMADOS
  // ---------------------------------------------------------------------------

  Future<List<ScheduledItem>> _pendingPeriodItems({
    required int profileId,
    required String kind,
    required String direction,
    required String periodKey,
  }) {
    _assertPeriodKeySanity(periodKey);

    final alreadyRegisteredSubquery = selectOnly(transactions)
      ..addColumns([const Constant(1)])
      ..where(
        transactions.profileId.equals(profileId) &
            transactions.scheduledItemId.equalsExp(scheduledItems.id) &
            transactions.direction.equals(direction) &
            transactions.periodKey.equals(periodKey) &
            transactions.deletedAt.isNull(),
      );

    return (select(scheduledItems)
          ..where(
            (item) =>
                item.profileId.equals(profileId) &
                item.kind.equals(kind) &
                item.isActive.equals(true) &
                item.deletedAt.isNull() &
                notExistsQuery(alreadyRegisteredSubquery),
          )
          ..orderBy([(item) => OrderingTerm.asc(item.dayOfMonth)]))
        .get();
  }

  /// Ingresos activos que todavía no tienen un movimiento registrado
  /// para el período indicado (en una sola consulta SQL).
  Future<List<ScheduledItem>> pendingIncomes(int profileId, String periodKey) {
    return _pendingPeriodItems(
      profileId: profileId,
      kind: 'income',
      direction: 'income',
      periodKey: periodKey,
    );
  }

  /// Gastos fijos activos pendientes de pago para el período indicado.
  Future<List<ScheduledItem>> pendingFixedExpenses(
    int profileId,
    String periodKey,
  ) {
    return _pendingPeriodItems(
      profileId: profileId,
      kind: 'fixed_expense',
      direction: 'expense',
      periodKey: periodKey,
    );
  }

  Future<void> _recordScheduledPeriodMovement({
    required ScheduledItem item,
    required String expectedKind,
    required String direction,
    required DateTime date,
    required String periodKey,
    int? bankId,
    int? categoryId,
    String duplicateMessagePrefix = 'Esta programación ya fue registrada',
  }) async {
    _assertPeriodKeySanity(periodKey);

    await transaction(() async {
      final storedItem = await _requireScheduledItem(
        itemId: item.id,
        profileId: item.profileId,
        expectedKind: expectedKind,
      );

      final selectedBankId = bankId ?? storedItem.bankId;
      final selectedCategoryId = categoryId ?? storedItem.categoryId;

      await _ensureBankBelongsToProfile(selectedBankId, storedItem.profileId);
      await _ensureCategoryBelongsToProfile(
        categoryId: selectedCategoryId,
        profileId: storedItem.profileId,
        direction: direction,
      );

      final alreadyRegistered =
          await (select(transactions)..where(
                (t) =>
                    t.profileId.equals(storedItem.profileId) &
                    t.scheduledItemId.equals(storedItem.id) &
                    t.direction.equals(direction) &
                    t.periodKey.equals(periodKey) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();

      if (alreadyRegistered != null) {
        throw StateError('$duplicateMessagePrefix para $periodKey.');
      }

      await into(transactions).insert(
        TransactionsCompanion.insert(
          profileId: storedItem.profileId,
          bankId: Value(selectedBankId),
          categoryId: Value(selectedCategoryId),
          scheduledItemId: Value(storedItem.id),
          direction: direction,
          amountCents: storedItem.amountCents,
          date: date.toLocal(),
          periodKey: Value(periodKey),
          installmentNumber: const Value(null),
          encryptedDescription: const Value(null),
          uuid: Value(const Uuid().v4()),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  /// Registra el ingreso recibido, conservando el período al que corresponde.
  Future<void> markIncomeReceived({
    required ScheduledItem item,
    required DateTime receivedDate,
    required String periodKey,
    int? bankId,
    int? categoryId,
  }) {
    return _recordScheduledPeriodMovement(
      item: item,
      expectedKind: 'income',
      direction: 'income',
      date: receivedDate,
      periodKey: periodKey,
      bankId: bankId,
      categoryId: categoryId,
      duplicateMessagePrefix: 'Este ingreso ya fue registrado',
    );
  }

  /// Registra el pago de un gasto fijo programado para el período indicado.
  Future<void> markFixedExpensePaid({
    required ScheduledItem item,
    required DateTime paidDate,
    required String periodKey,
    int? bankId,
    int? categoryId,
  }) {
    return _recordScheduledPeriodMovement(
      item: item,
      expectedKind: 'fixed_expense',
      direction: 'expense',
      date: paidDate,
      periodKey: periodKey,
      bankId: bankId,
      categoryId: categoryId,
      duplicateMessagePrefix: 'Este gasto fijo ya fue registrado',
    );
  }

  // ---------------------------------------------------------------------------
  // COMPRAS EN CUOTAS
  // ---------------------------------------------------------------------------

  /// Devuelve el número de cuotas que faltan por pagar.
  Future<int> pendingInstallments(ScheduledItem purchase) async {
    final storedPurchase = await _requireScheduledItem(
      itemId: purchase.id,
      profileId: purchase.profileId,
      expectedKind: 'installment',
      requireActive: false,
    );

    final total = storedPurchase.totalInstallments ?? 0;
    if (total <= 0) return 0;

    final countExpression = transactions.id.count();
    final paid =
        await (selectOnly(transactions)
              ..addColumns([countExpression])
              ..where(
                transactions.profileId.equals(storedPurchase.profileId) &
                    transactions.scheduledItemId.equals(storedPurchase.id) &
                    transactions.direction.equals('expense') &
                    transactions.installmentNumber.isNotNull() &
                    transactions.deletedAt.isNull(),
              ))
            .map((row) => row.read(countExpression) ?? 0)
            .getSingle();

    return (total - paid).clamp(0, total).toInt();
  }

  /// Devuelve los números de cuota pendientes en orden ascendente.
  Future<List<int>> pendingInstallmentNumbers(ScheduledItem purchase) async {
    final storedPurchase = await _requireScheduledItem(
      itemId: purchase.id,
      profileId: purchase.profileId,
      expectedKind: 'installment',
      requireActive: false,
    );

    final total = storedPurchase.totalInstallments ?? 0;
    if (total <= 0) return const [];

    final paidNumbers =
        await (selectOnly(transactions)
              ..addColumns([transactions.installmentNumber])
              ..where(
                transactions.profileId.equals(storedPurchase.profileId) &
                    transactions.scheduledItemId.equals(storedPurchase.id) &
                    transactions.direction.equals('expense') &
                    transactions.installmentNumber.isNotNull() &
                    transactions.deletedAt.isNull(),
              ))
            .map((row) => row.read(transactions.installmentNumber))
            .get();

    final paidSet = paidNumbers.whereType<int>().toSet();
    return [
      for (var n = 1; n <= total; n++)
        if (!paidSet.contains(n)) n,
    ];
  }

  /// Registra una cuota específica dentro de una transacción atómica.
  Future<void> payInstallment({
    required ScheduledItem purchase,
    required int number,
    required DateTime date,
    int? bankId,
  }) async {
    await transaction(() async {
      final storedPurchase = await _requireScheduledItem(
        itemId: purchase.id,
        profileId: purchase.profileId,
        expectedKind: 'installment',
      );

      final total = storedPurchase.totalInstallments ?? 0;
      if (number < 1 || number > total) {
        throw ArgumentError.value(
          number,
          'number',
          'El número de cuota debe estar entre 1 y $total.',
        );
      }

      final selectedBankId = bankId ?? storedPurchase.bankId;
      await _ensureBankBelongsToProfile(
        selectedBankId,
        storedPurchase.profileId,
      );
      await _ensureCategoryBelongsToProfile(
        categoryId: storedPurchase.categoryId,
        profileId: storedPurchase.profileId,
        direction: 'expense',
      );

      final alreadyPaid =
          await (select(transactions)..where(
                (t) =>
                    t.profileId.equals(storedPurchase.profileId) &
                    t.scheduledItemId.equals(storedPurchase.id) &
                    t.installmentNumber.equals(number) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();

      if (alreadyPaid != null) {
        throw StateError('La cuota número $number ya fue registrada.');
      }

      await into(transactions).insert(
        TransactionsCompanion.insert(
          profileId: storedPurchase.profileId,
          bankId: Value(selectedBankId),
          categoryId: Value(storedPurchase.categoryId),
          scheduledItemId: Value(storedPurchase.id),
          direction: 'expense',
          amountCents: storedPurchase.amountCents,
          date: date.toLocal(),
          installmentNumber: Value(number),
          uuid: Value(const Uuid().v4()),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // GASTOS HORMIGA
  // ---------------------------------------------------------------------------

  /// Devuelve el gasto hormiga del mes desglosado por moneda para evitar
  /// mezclar importes de monedas distintas.
  Future<
    List<
      ({String currency, int spentCents, int? budgetCents, double? progress})
    >
  >
  antProgressByCurrency(int profileId, DateTime month) async {
    final profile = await _requireProfile(profileId);
    final localMonth = month.toLocal();
    final from = DateTime(localMonth.year, localMonth.month, 1);
    final to = DateTime(localMonth.year, localMonth.month + 1, 1);

    final currencyExpr = coalesce<String>([
      banks.currency,
      const Constant('SIN_MONEDA'),
    ]);
    final sumExpression = transactions.amountCents.sum();

    final query =
        selectOnly(transactions).join([
            leftOuterJoin(
              banks,
              banks.id.equalsExp(transactions.bankId),
              useColumns: false,
            ),
          ])
          ..addColumns([currencyExpr, sumExpression])
          ..where(
            transactions.profileId.equals(profileId) &
                transactions.direction.equals('expense') &
                transactions.isAntExpense.equals(true) &
                transactions.date.isBiggerOrEqualValue(from) &
                transactions.date.isSmallerThanValue(to) &
                transactions.deletedAt.isNull(),
          )
          ..groupBy([currencyExpr])
          ..orderBy([OrderingTerm.asc(currencyExpr)]);

    final budget = profile.monthlyAntBudgetCents;
    return query.map((row) {
      final spent = row.read(sumExpression) ?? 0;
      return (
        currency: row.read(currencyExpr) ?? 'SIN_MONEDA',
        spentCents: spent,
        budgetCents: budget,
        progress: _computeBudgetProgress(spent, budget),
      );
    }).get();
  }

  /// Devuelve el gasto hormiga del mes en una única moneda o para perfiles
  /// mono-moneda. Si existen varias monedas sin especificar [currency], falla
  /// explícitamente para evitar sumar monedas distintas.
  Future<({int spentCents, int? budgetCents, double? progress})> antProgress(
    int profileId,
    DateTime month, {
    String? currency,
  }) async {
    final profile = await _requireProfile(profileId);
    final byCurrency = await antProgressByCurrency(profileId, month);
    final budget = profile.monthlyAntBudgetCents;

    if (currency != null) {
      for (final entry in byCurrency) {
        if (entry.currency == currency) {
          return (
            spentCents: entry.spentCents,
            budgetCents: entry.budgetCents,
            progress: entry.progress,
          );
        }
      }
      return (
        spentCents: 0,
        budgetCents: budget,
        progress: _computeBudgetProgress(0, budget),
      );
    }

    if (byCurrency.length > 1) {
      throw StateError(
        'Hay gastos hormiga en varias monedas. Usa antProgressByCurrency() o indica currency.',
      );
    }
    if (byCurrency.isEmpty) {
      return (
        spentCents: 0,
        budgetCents: budget,
        progress: _computeBudgetProgress(0, budget),
      );
    }
    final single = byCurrency.single;
    return (
      spentCents: single.spentCents,
      budgetCents: single.budgetCents,
      progress: single.progress,
    );
  }

  double? _computeBudgetProgress(int spent, int? budget) {
    if (budget == null) return null;
    if (budget == 0) return spent == 0 ? 0.0 : 1.0;
    return (spent / budget).clamp(0.0, 1.0).toDouble();
  }

  // ---------------------------------------------------------------------------
  // PROYECCIÓN DE INGRESOS Y GASTOS FIJOS
  // ---------------------------------------------------------------------------

  /// Calcula el restante proyectado por moneda en una sola consulta SQL.
  Future<List<({String currency, int remainingCents})>>
  projectedRemainingByCurrency(int profileId) {
    final currencyExpr = coalesce<String>([
      banks.currency,
      const Constant('SIN_MONEDA'),
    ]);
    final signedAmountExpr = CaseWhenExpression<int>(
      cases: [
        CaseWhen(
          scheduledItems.kind.equals('income'),
          then: scheduledItems.amountCents,
        ),
      ],
      orElse: -scheduledItems.amountCents,
    );
    final remainingExpr = signedAmountExpr.sum();

    final query =
        selectOnly(scheduledItems).join([
            leftOuterJoin(
              banks,
              banks.id.equalsExp(scheduledItems.bankId),
              useColumns: false,
            ),
          ])
          ..addColumns([currencyExpr, remainingExpr])
          ..where(
            scheduledItems.profileId.equals(profileId) &
                scheduledItems.isActive.equals(true) &
                scheduledItems.kind.isIn(['income', 'fixed_expense']) &
                scheduledItems.deletedAt.isNull(),
          )
          ..groupBy([currencyExpr])
          ..orderBy([OrderingTerm.asc(currencyExpr)]);

    return query
        .map(
          (row) => (
            currency: row.read(currencyExpr) ?? 'SIN_MONEDA',
            remainingCents: row.read(remainingExpr) ?? 0,
          ),
        )
        .get();
  }

  /// Método de compatibilidad para pantallas que esperan un único entero.
  @Deprecated(
    'Usa projectedRemainingByCurrency() para conservar la moneda de cada importe.',
  )
  Future<int> projectedRemaining(int profileId) async {
    final byCurrency = await projectedRemainingByCurrency(profileId);
    if (byCurrency.length > 1) {
      throw StateError(
        'Hay programaciones en varias monedas. Usa projectedRemainingByCurrency().',
      );
    }
    return byCurrency.isEmpty ? 0 : byCurrency.single.remainingCents;
  }

  // ---------------------------------------------------------------------------
  // HISTORIAL
  // ---------------------------------------------------------------------------

  Future<List<Transaction>> history(
    int profileId, {
    int limit = 50,
    int offset = 0,
  }) {
    if (limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'Debe ser mayor que cero.');
    }
    if (offset < 0) {
      throw ArgumentError.value(offset, 'offset', 'No puede ser negativo.');
    }

    return (select(transactions)
          ..where((t) => t.profileId.equals(profileId) & t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.date),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(limit, offset: offset))
        .get();
  }

  // ---------------------------------------------------------------------------
  // REPORTES: GASTOS POR CATEGORÍA
  // ---------------------------------------------------------------------------

  Future<List<({int? categoryId, String currency, int total})>>
  expenseByCategory(int profileId, DateTime from, DateTime to) async {
    final localFrom = from.toLocal();
    final localTo = to.toLocal();
    _validateDateRange(localFrom, localTo);
    await _requireProfile(profileId);

    final currencyExpr = coalesce<String>([
      banks.currency,
      const Constant('SIN_MONEDA'),
    ]);
    final sumExpression = transactions.amountCents.sum();

    final query =
        selectOnly(transactions).join([
            leftOuterJoin(
              banks,
              banks.id.equalsExp(transactions.bankId),
              useColumns: false,
            ),
          ])
          ..addColumns([transactions.categoryId, currencyExpr, sumExpression])
          ..where(
            transactions.profileId.equals(profileId) &
                transactions.direction.equals('expense') &
                transactions.date.isBiggerOrEqualValue(localFrom) &
                transactions.date.isSmallerThanValue(localTo) &
                transactions.deletedAt.isNull(),
          )
          ..groupBy([transactions.categoryId, currencyExpr])
          ..orderBy([
            OrderingTerm.asc(currencyExpr),
            OrderingTerm.desc(sumExpression),
          ]);

    return query
        .map(
          (row) => (
            categoryId: row.read(transactions.categoryId),
            currency: row.read(currencyExpr) ?? 'SIN_MONEDA',
            total: row.read(sumExpression) ?? 0,
          ),
        )
        .get();
  }

  // ---------------------------------------------------------------------------
  // REPORTES: SALDO POR BANCO
  // ---------------------------------------------------------------------------

  /// Saldo = saldo inicial + ingresos - egresos, calculado en una sola
  /// consulta SQL sin cargar blobs ni realizar bucles en Dart.
  Future<List<({int bankId, int balance})>> balancesByBank(int profileId) {
    final signedMovementExpr = CaseWhenExpression<int>(
      cases: [
        CaseWhen(
          transactions.direction.equals('income'),
          then: transactions.amountCents,
        ),
        CaseWhen(
          transactions.direction.equals('expense'),
          then: -transactions.amountCents,
        ),
      ],
      orElse: const Constant(0),
    );
    final movementDeltaExpr = coalesce<int>([
      signedMovementExpr.sum(),
      const Constant(0),
    ]);
    final balanceExpr = banks.initialBalanceCents + movementDeltaExpr;

    final query =
        selectOnly(banks).join([
            leftOuterJoin(
              transactions,
              transactions.bankId.equalsExp(banks.id) &
                  transactions.profileId.equals(profileId) &
                  transactions.deletedAt.isNull(),
              useColumns: false,
            ),
          ])
          ..addColumns([banks.id, balanceExpr])
          ..where(banks.profileId.equals(profileId) & banks.deletedAt.isNull())
          ..groupBy([banks.id])
          ..orderBy([OrderingTerm.asc(banks.id)]);

    return query
        .map(
          (row) => (
            bankId: row.read(banks.id)!,
            balance: row.read(balanceExpr) ?? 0,
          ),
        )
        .get();
  }
}

// -----------------------------------------------------------------------------
// CONEXIÓN LOCAL SQLITE
// -----------------------------------------------------------------------------
LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(p.join(directory.path, 'arca.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

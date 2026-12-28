import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart' show SqliteException;
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/currency/exchange_rate_service.dart';
import '../../../core/database/app_database.dart';
import '../../../core/encryption/crypto_service.dart';
import '../../../core/formatters/money_formatter.dart';
import '../../../core/encryption/profile_session.dart';
import '../../profiles/profile_controller.dart';
import '../../sync/sync_service.dart';
import '../domain/finances_models.dart';
import 'export_service.dart';

export '../domain/finances_models.dart';
export '../../sync/sync_service.dart' show ImportReport;

final financesRepositoryProvider = Provider<FinancesRepository?>((ref) {
  final db = ref.watch(databaseProvider);
  final session = ref.watch(profileControllerProvider.select((s) => s.session));
  if (session == null || session.isDisposed || session.profileId == null) {
    return null;
  }
  return FinancesRepository(db: db, session: session);
});

class FinancesRepository {
  final AppDatabase db;
  final ProfileSession session;

  final Map<String, List<Transaction>> _softDeletedBatches = {};
  int _undoCounter = 0;

  FinancesRepository({required this.db, required this.session});

  int get _profileId {
    final id = session.profileId;
    if (session.isDisposed || id == null) {
      throw const ProfileException(
        'Debes desbloquear un perfil para realizar esta acción.',
      );
    }
    return id;
  }

  String _generateUuid() => const Uuid().v4();

  DateTime _now() => DateTime.now();

  Future<T> _guarded<T>(
    Future<T> Function() action, {
    String fallbackMessage = 'Ocurrió un error al procesar la operación.',
  }) async {
    try {
      _profileId;
      return await action();
    } on ProfileException {
      rethrow;
    } on SecretBoxAuthenticationError catch (e) {
      throw ProfileException(
        'No se pudieron descifrar los datos con la sesión actual.',
        cause: e,
      );
    } on CryptoException catch (e) {
      throw ProfileException(
        'Error al cifrar o descifrar la información.',
        cause: e,
      );
    } on SqliteException catch (e) {
      throw ProfileException(
        _extractSqliteUserMessage(e, fallbackMessage),
        cause: e,
      );
    } on ArgumentError catch (e) {
      throw ProfileException(
        e.message?.toString() ?? fallbackMessage,
        cause: e,
      );
    } on StateError catch (e) {
      throw ProfileException(e.message, cause: e);
    } catch (e) {
      throw ProfileException(fallbackMessage, cause: e);
    }
  }

  String _extractSqliteUserMessage(SqliteException e, String fallback) {
    final msg = e.message.trim();
    if (msg.isEmpty) return fallback;
    // QA-1 B1: el trigger de stock aborta con una clave estable.
    if (msg.contains('stock_insufficient')) {
      return 'Stock insuficiente.';
    }
    // SQLite trigger RAISE(ABORT, '...') suele incluir el mensaje legible.
    if (msg.contains('no pertenece') ||
        msg.contains('no corresponde') ||
        msg.contains('No puedes') ||
        msg.contains('La dirección') ||
        msg.contains('El importe') ||
        msg.contains('El presupuesto') ||
        msg.contains('La categoría') ||
        msg.contains('El banco') ||
        msg.contains('La plantilla') ||
        msg.contains('La programación') ||
        msg.contains('La modificación') ||
        msg.contains('El tipo de programación') ||
        msg.contains('El importe programado') ||
        msg.contains('El intervalo') ||
        msg.contains('La compra') ||
        msg.contains('Un gasto hormiga')) {
      return msg;
    }
    return fallback;
  }

  Future<String?> _decryptNullable(Uint8List? blob) async {
    if (blob == null) return null;
    return session.decryptString(blob);
  }

  /// Placeholder mostrado cuando un blob cifrado está corrupto (QA-1 B11).
  static const String undecryptablePlaceholder = '[no descifrable]';

  /// Descifra un texto de forma segura para listados: un blob corrupto no
  /// aborta la carga completa de la lista; se registra el uuid y se usa un
  /// placeholder marcando `decryptionFailed`.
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
          '[FinancesRepository] No se pudo descifrar $field '
          '(uuid=$uuid): $e',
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

  /// Resuelve (o crea) la categoría de sistema identificada por [systemKey]
  /// dentro del perfil y dirección (QA-1 B10).
  ///
  /// 1. Busca por `system_key`, `profile_id`, `direction` y `deleted_at IS NULL`.
  /// 2. Compatibilidad con filas legadas sin `system_key`: busca por nombre
  ///    descifrado normalizado y persiste la clave en la fila encontrada.
  /// 3. Si no existe, la crea con `fallbackName` y `system_key`.
  Future<int> _ensureSystemCategory({
    required int profileId,
    required String systemKey,
    required String direction,
    required String fallbackName,
  }) async {
    final existing =
        await (db.select(db.categories)
              ..where(
                (c) =>
                    c.profileId.equals(profileId) &
                    c.direction.equals(direction) &
                    c.systemKey.equals(systemKey) &
                    c.deletedAt.isNull(),
              )
              ..orderBy([(c) => OrderingTerm.asc(c.id)])
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) return existing.id;

    final legacyRows =
        await (db.select(db.categories)
              ..where(
                (c) =>
                    c.profileId.equals(profileId) &
                    c.direction.equals(direction) &
                    c.systemKey.isNull() &
                    c.deletedAt.isNull(),
              )
              ..orderBy([(c) => OrderingTerm.asc(c.id)]))
            .get();
    for (final row in legacyRows) {
      String decoded;
      try {
        decoded = await session.decryptString(row.encryptedName);
      } catch (_) {
        continue;
      }
      if (AppDatabase.systemKeyForLegacyName(decoded) != systemKey) continue;
      await (db.update(db.categories)..where((c) => c.id.equals(row.id))).write(
        CategoriesCompanion(systemKey: Value(systemKey)),
      );
      return row.id;
    }

    final encryptedName = await session.encryptString(fallbackName);
    final inserted = await db
        .into(db.categories)
        .insertReturning(
          CategoriesCompanion.insert(
            profileId: profileId,
            encryptedName: encryptedName,
            direction: direction,
            systemKey: Value(systemKey),
            uuid: Value(_generateUuid()),
            updatedAt: Value(_now()),
          ),
        );
    return inserted.id;
  }

  void _validateDirection(String direction) {
    if (direction != 'income' && direction != 'expense') {
      throw const ProfileException(
        'El tipo de movimiento debe ser ingreso o gasto.',
      );
    }
  }

  void _validatePageArgs(int limit, int offset) {
    if (limit <= 0) {
      throw const ProfileException('El límite de consulta debe ser positivo.');
    }
    if (offset < 0) {
      throw const ProfileException('El desplazamiento no puede ser negativo.');
    }
  }

  static final RegExp _periodKeyPattern = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');
  static const Set<String> _scheduledKinds = {
    'income',
    'fixed_expense',
    'installment',
  };

  // validación real = trigger SQL; Dart solo sanity (assert solo en debug).
  void _assertPeriodKeySanity(String periodKey) {
    assert(_periodKeyPattern.hasMatch(periodKey));
  }

  String _periodKeyFor(DateTime date) {
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}';
  }

  Future<Map<int, String>> _bankCurrencies(int profileId) async {
    final rows =
        await (db.select(db.banks)..where(
              (b) => b.profileId.equals(profileId) & b.deletedAt.isNull(),
            ))
            .get();
    return {for (final bank in rows) bank.id: bank.currency};
  }

  // ---------------------------------------------------------------------------
  // SEED INICIAL AL CREAR PERFIL
  // ---------------------------------------------------------------------------

  static const _seedIncomes = [
    (name: 'Sueldo', icon: 'payments', color: '#0F766E'),
    (name: 'Extra', icon: 'add_card', color: '#0284C7'),
  ];

  static const _seedExpenses = [
    (name: 'Comida', icon: 'restaurant', color: '#D97706'),
    (name: 'Transporte', icon: 'directions_bus', color: '#2563EB'),
    (name: 'Ocio', icon: 'sports_esports', color: '#7C3AED'),
    (name: 'Servicios', icon: 'receipt_long', color: '#0891B2'),
    (name: 'Salud', icon: 'medical_services', color: '#DC2626'),
    (name: 'Hormigas', icon: 'coffee', color: '#EA580C'),
    (name: 'Otros', icon: 'category', color: '#475569'),
  ];

  static const _businessSeedIncomes = [
    (name: 'Ventas', icon: 'point_of_sale', color: '#0F766E'),
    (name: 'Otros ingresos', icon: 'add_card', color: '#0284C7'),
  ];

  static const _businessSeedExpenses = [
    (name: 'Costo de ventas', icon: 'inventory_2', color: '#B91C1C'),
    (name: 'Nómina', icon: 'groups', color: '#2563EB'),
    (name: 'Alquiler local', icon: 'storefront', color: '#7C3AED'),
    (name: 'Servicios', icon: 'receipt_long', color: '#0891B2'),
    (name: 'Impuestos', icon: 'account_balance', color: '#475569'),
    (name: 'Marketing', icon: 'campaign', color: '#D97706'),
    (name: 'Otros gastos', icon: 'category', color: '#EA580C'),
  ];

  /// Siembra el banco inicial ("Efectivo" VES) y las categorías predeterminadas.
  ///
  /// Para perfiles de empresa usa el catálogo comercial (Ventas / Costo de
  /// ventas, Nómina, etc.). El perfil personal conserva su seed original.
  Future<void> seedDefaultCatalogs({String profileType = 'personal'}) {
    return _guarded(() async {
      final profileId = _profileId;
      final encryptedBank = await session.encryptString('Efectivo');
      final isBusiness = profileType == 'business';
      final seedIncomes = isBusiness ? _businessSeedIncomes : _seedIncomes;
      final seedExpenses = isBusiness ? _businessSeedExpenses : _seedExpenses;

      final encryptedIncomes =
          <({Uint8List name, String icon, String color, String? systemKey})>[];
      for (final item in seedIncomes) {
        encryptedIncomes.add((
          name: await session.encryptString(item.name),
          icon: item.icon,
          color: item.color,
          systemKey: AppDatabase.systemKeyForLegacyName(item.name),
        ));
      }

      final encryptedExpenses =
          <({Uint8List name, String icon, String color, String? systemKey})>[];
      for (final item in seedExpenses) {
        encryptedExpenses.add((
          name: await session.encryptString(item.name),
          icon: item.icon,
          color: item.color,
          systemKey: AppDatabase.systemKeyForLegacyName(item.name),
        ));
      }

      await db.transaction(() async {
        await db
            .into(db.banks)
            .insert(
              BanksCompanion.insert(
                profileId: profileId,
                encryptedName: encryptedBank,
                currency: const Value('VES'),
                initialBalanceCents: const Value(0),
                isActive: const Value(true),
                uuid: Value(_generateUuid()),
                updatedAt: Value(_now()),
              ),
            );

        for (final cat in encryptedIncomes) {
          await db
              .into(db.categories)
              .insert(
                CategoriesCompanion.insert(
                  profileId: profileId,
                  encryptedName: cat.name,
                  direction: 'income',
                  iconName: Value(cat.icon),
                  colorHex: Value(cat.color),
                  systemKey: Value(cat.systemKey),
                  uuid: Value(_generateUuid()),
                  updatedAt: Value(_now()),
                ),
              );
        }

        for (final cat in encryptedExpenses) {
          await db
              .into(db.categories)
              .insert(
                CategoriesCompanion.insert(
                  profileId: profileId,
                  encryptedName: cat.name,
                  direction: 'expense',
                  iconName: Value(cat.icon),
                  colorHex: Value(cat.color),
                  systemKey: Value(cat.systemKey),
                  uuid: Value(_generateUuid()),
                  updatedAt: Value(_now()),
                ),
              );
        }
      });
    }, fallbackMessage: 'No se pudieron inicializar las cuentas y categorías.');
  }

  // ---------------------------------------------------------------------------
  // BANCOS / CUENTAS
  // ---------------------------------------------------------------------------

  Future<List<BankAccount>> listBanks({bool activeOnly = false}) {
    return _guarded(() async {
      final profileId = _profileId;
      final query = db.select(db.banks)
        ..where((b) {
          final base = b.profileId.equals(profileId) & b.deletedAt.isNull();
          return activeOnly ? (base & b.isActive.equals(true)) : base;
        })
        ..orderBy([(b) => OrderingTerm.asc(b.id)]);

      final rows = await query.get();
      if (rows.isEmpty) return const [];

      final balances = await db.balancesByBank(profileId);
      final balanceMap = {for (final b in balances) b.bankId: b.balance};

      final result = <BankAccount>[];
      for (final row in rows) {
        final name = await _decryptTextSafe(
          row.encryptedName,
          field: 'bank.encryptedName',
          uuid: row.uuid,
        );
        result.add(
          BankAccount(
            id: row.id,
            profileId: row.profileId,
            name: name.text,
            currency: row.currency,
            initialBalanceCents: row.initialBalanceCents,
            currentBalanceCents: balanceMap[row.id] ?? row.initialBalanceCents,
            isActive: row.isActive,
            createdAt: row.createdAt,
            lastReconciliationDate: row.lastReconciliationDate,
            lastReconciliationBalanceCents: row.lastReconciliationBalanceCents,
            decryptionFailed: name.failed,
          ),
        );
      }
      return result;
    }, fallbackMessage: 'No se pudieron cargar las cuentas.');
  }

  Future<BankAccount> createBank({
    required String name,
    String currency = 'USD',
    int initialBalanceCents = 0,
    bool isActive = true,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final trimmedName = name.trim();
      if (trimmedName.isEmpty) {
        throw const ProfileException('Ingresa el nombre de la cuenta o banco.');
      }
      final normalizedCurrency = currency.trim().toUpperCase();
      if (normalizedCurrency.isEmpty) {
        throw const ProfileException('Selecciona una moneda válida.');
      }

      final encryptedName = await session.encryptString(trimmedName);
      final inserted = await db
          .into(db.banks)
          .insertReturning(
            BanksCompanion.insert(
              profileId: profileId,
              encryptedName: encryptedName,
              currency: Value(normalizedCurrency),
              initialBalanceCents: Value(initialBalanceCents),
              isActive: Value(isActive),
              uuid: Value(_generateUuid()),
              updatedAt: Value(_now()),
            ),
          );

      return BankAccount(
        id: inserted.id,
        profileId: inserted.profileId,
        name: trimmedName,
        currency: inserted.currency,
        initialBalanceCents: inserted.initialBalanceCents,
        currentBalanceCents: inserted.initialBalanceCents,
        isActive: inserted.isActive,
        createdAt: inserted.createdAt,
      );
    }, fallbackMessage: 'No se pudo crear la cuenta.');
  }

  Future<BankAccount> updateBank({
    required int id,
    String? name,
    String? currency,
    int? initialBalanceCents,
    bool? isActive,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.banks)..where(
                (b) =>
                    b.id.equals(id) &
                    b.profileId.equals(profileId) &
                    b.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La cuenta seleccionada no existe.');
      }

      String decryptedName;
      Uint8List nextEncryptedName;
      if (name != null) {
        final trimmed = name.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException(
            'El nombre de la cuenta no puede estar vacío.',
          );
        }
        decryptedName = trimmed;
        nextEncryptedName = await session.encryptString(trimmed);
      } else {
        decryptedName = await session.decryptString(existing.encryptedName);
        nextEncryptedName = existing.encryptedName;
      }

      final nextCurrency = currency != null
          ? currency.trim().toUpperCase()
          : existing.currency;
      if (nextCurrency.isEmpty) {
        throw const ProfileException('Selecciona una moneda válida.');
      }

      await (db.update(db.banks)..where(
            (b) =>
                b.id.equals(id) &
                b.profileId.equals(profileId) &
                b.deletedAt.isNull(),
          ))
          .write(
            BanksCompanion(
              encryptedName: Value(nextEncryptedName),
              currency: Value(nextCurrency),
              initialBalanceCents: Value(
                initialBalanceCents ?? existing.initialBalanceCents,
              ),
              isActive: Value(isActive ?? existing.isActive),
              updatedAt: Value(_now()),
            ),
          );

      final updated =
          await (db.select(db.banks)..where(
                (b) =>
                    b.id.equals(id) &
                    b.profileId.equals(profileId) &
                    b.deletedAt.isNull(),
              ))
              .getSingle();
      final balances = await db.balancesByBank(profileId);
      final currentBalance = balances
          .where((b) => b.bankId == id)
          .map((b) => b.balance)
          .firstOrNull;

      return BankAccount(
        id: updated.id,
        profileId: updated.profileId,
        name: decryptedName,
        currency: updated.currency,
        initialBalanceCents: updated.initialBalanceCents,
        currentBalanceCents: currentBalance ?? updated.initialBalanceCents,
        isActive: updated.isActive,
        createdAt: updated.createdAt,
        lastReconciliationDate: updated.lastReconciliationDate,
        lastReconciliationBalanceCents: updated.lastReconciliationBalanceCents,
      );
    }, fallbackMessage: 'No se pudo actualizar la cuenta.');
  }

  /// Reconcilia una cuenta con su saldo real dentro de una transacción
  /// inmediata (QA-1 B5).
  ///
  /// Si el saldo calculado difiere del real, registra un movimiento de ajuste
  /// auditable en la categoría de sistema `reconcile_adjustment` en lugar de
  /// reescribir `initial_balance_cents`. Solo actualiza los campos
  /// `last_reconciliation_*` del banco.
  ///
  /// Devuelve la diferencia aplicada (`adjustmentCents`) y el id de la
  /// transacción de ajuste (`transactionId`, null si no hubo diferencia).
  /// Cambio de contrato respecto a versiones previas (ver README).
  Future<({int adjustmentCents, int? transactionId})> reconcileBank({
    required int bankId,
    required int realBalanceCents,
    DateTime? date,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final now = _now();
      final reconciliationDate = (date ?? now).toLocal();
      // Drift/NativeDatabase inicia `db.transaction` con BEGIN IMMEDIATE, por
      // lo que las lecturas y escrituras quedan serializadas entre sesiones.
      return db.transaction<({int adjustmentCents, int? transactionId})>(
        () async {
          final existing =
              await (db.select(db.banks)..where(
                    (b) =>
                        b.id.equals(bankId) &
                        b.profileId.equals(profileId) &
                        b.deletedAt.isNull(),
                  ))
                  .getSingleOrNull();
          if (existing == null) {
            throw const ProfileException('La cuenta seleccionada no existe.');
          }

          final balances = await db.balancesByBank(profileId);
          final reported = balances
              .where((b) => b.bankId == bankId)
              .map((b) => b.balance)
              .firstOrNull;
          final calculatedBalance = reported ?? existing.initialBalanceCents;
          final adjustment = realBalanceCents - calculatedBalance;

          int? transactionId;
          if (adjustment != 0) {
            final direction = adjustment > 0 ? 'income' : 'expense';
            final categoryId = await _ensureSystemCategory(
              profileId: profileId,
              systemKey: 'reconcile_adjustment',
              direction: direction,
              fallbackName: 'Ajuste de reconciliación',
            );
            final encryptedDescription = await session.encryptString(
              'Ajuste de reconciliación',
            );
            final txInsert = await db
                .into(db.transactions)
                .insertReturning(
                  TransactionsCompanion.insert(
                    profileId: profileId,
                    bankId: Value(bankId),
                    categoryId: Value(categoryId),
                    scheduledItemId: const Value(null),
                    direction: direction,
                    isAntExpense: const Value(false),
                    amountCents: adjustment.abs(),
                    date: now.toLocal(),
                    periodKey: const Value(null),
                    installmentNumber: const Value(null),
                    encryptedDescription: Value(encryptedDescription),
                    encryptedNote: const Value(null),
                    createdAt: Value(now),
                    uuid: Value(_generateUuid()),
                    updatedAt: Value(now),
                    deletedAt: const Value(null),
                  ),
                );
            transactionId = txInsert.id;
          }

          await (db.update(db.banks)..where(
                (b) =>
                    b.id.equals(bankId) &
                    b.profileId.equals(profileId) &
                    b.deletedAt.isNull(),
              ))
              .write(
                BanksCompanion(
                  lastReconciliationDate: Value(reconciliationDate),
                  lastReconciliationBalanceCents: Value(realBalanceCents),
                  updatedAt: Value(now),
                ),
              );

          return (adjustmentCents: adjustment, transactionId: transactionId);
        },
      );
    }, fallbackMessage: 'No se pudo reconciliar la cuenta.');
  }

  /// Deshace una reconciliación (acción "Deshacer" del snackbar):
  /// soft-delete del ajuste si existió y restaura los campos
  /// `last_reconciliation_*` previos del banco.
  Future<void> undoReconciliation({
    required int bankId,
    int? transactionId,
    required DateTime? previousReconciliationDate,
    required int? previousReconciliationBalanceCents,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final now = _now();
      await db.transaction(() async {
        final existing =
            await (db.select(db.banks)..where(
                  (b) =>
                      b.id.equals(bankId) &
                      b.profileId.equals(profileId) &
                      b.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (existing == null) {
          throw const ProfileException('La cuenta seleccionada no existe.');
        }
        if (transactionId != null) {
          await (db.update(db.transactions)..where(
                (t) =>
                    t.id.equals(transactionId) &
                    t.profileId.equals(profileId) &
                    t.deletedAt.isNull(),
              ))
              .write(
                TransactionsCompanion(
                  deletedAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
        }
        await (db.update(db.banks)..where(
              (b) =>
                  b.id.equals(bankId) &
                  b.profileId.equals(profileId) &
                  b.deletedAt.isNull(),
            ))
            .write(
              BanksCompanion(
                lastReconciliationDate: Value(previousReconciliationDate),
                lastReconciliationBalanceCents: Value(
                  previousReconciliationBalanceCents,
                ),
                updatedAt: Value(now),
              ),
            );
      });
    }, fallbackMessage: 'No se pudo deshacer la reconciliación.');
  }

  Future<void> setPreferredCurrency(String currency) {
    return _guarded(() async {
      final code = currency.trim().toUpperCase();
      if (!const {'USD', 'VES', 'EUR'}.contains(code)) {
        throw const ProfileException('Selecciona una moneda válida.');
      }
      await db.updateProfilePreferredCurrency(_profileId, code);
    }, fallbackMessage: 'No se pudo actualizar la moneda preferida.');
  }

  Future<void> deleteBank(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      await db.transaction(() async {
        final now = _now();
        final affected =
            await (db.update(db.banks)..where(
                  (b) =>
                      b.id.equals(id) &
                      b.profileId.equals(profileId) &
                      b.deletedAt.isNull(),
                ))
                .write(
                  BanksCompanion(deletedAt: Value(now), updatedAt: Value(now)),
                );
        if (affected == 0) {
          throw const ProfileException('La cuenta seleccionada no existe.');
        }
        // Equivale al antiguo ON DELETE SET NULL de las referencias.
        await (db.update(db.transactions)..where(
              (t) =>
                  t.profileId.equals(profileId) &
                  t.bankId.equals(id) &
                  t.deletedAt.isNull(),
            ))
            .write(
              TransactionsCompanion(
                bankId: const Value(null),
                updatedAt: Value(now),
              ),
            );
        await (db.update(db.scheduledItems)..where(
              (s) =>
                  s.profileId.equals(profileId) &
                  s.bankId.equals(id) &
                  s.deletedAt.isNull(),
            ))
            .write(
              ScheduledItemsCompanion(
                bankId: const Value(null),
                updatedAt: Value(now),
              ),
            );
        await (db.update(db.templates)..where(
              (t) =>
                  t.profileId.equals(profileId) &
                  t.bankId.equals(id) &
                  t.deletedAt.isNull(),
            ))
            .write(
              TemplatesCompanion(
                bankId: const Value(null),
                updatedAt: Value(now),
              ),
            );
      });
    }, fallbackMessage: 'No se pudo eliminar la cuenta.');
  }

  // ---------------------------------------------------------------------------
  // CATEGORÍAS
  // ---------------------------------------------------------------------------

  Future<List<FinanceCategory>> listCategories({
    int? parentId,
    String? direction,
    bool rootsOnly = false,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      if (direction != null) {
        _validateDirection(direction);
      }

      final query = db.select(db.categories)
        ..where((c) {
          Expression<bool> expr =
              c.profileId.equals(profileId) & c.deletedAt.isNull();
          if (direction != null) {
            expr = expr & c.direction.equals(direction);
          }
          if (parentId != null) {
            expr = expr & c.parentId.equals(parentId);
          } else if (rootsOnly) {
            expr = expr & c.parentId.isNull();
          }
          return expr;
        })
        ..orderBy([(c) => OrderingTerm.asc(c.id)]);

      final rows = await query.get();
      final items = <FinanceCategory>[];
      for (final row in rows) {
        final name = await _decryptTextSafe(
          row.encryptedName,
          field: 'category.encryptedName',
          uuid: row.uuid,
        );
        items.add(
          FinanceCategory(
            id: row.id,
            profileId: row.profileId,
            parentId: row.parentId,
            name: name.text,
            direction: row.direction,
            monthlyBudgetCents: row.monthlyBudgetCents,
            colorHex: row.colorHex,
            iconName: row.iconName,
            decryptionFailed: name.failed,
          ),
        );
      }
      items.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return items;
    }, fallbackMessage: 'No se pudieron cargar las categorías.');
  }

  Future<FinanceCategory> createCategory({
    required String name,
    required String direction,
    int? parentId,
    int? monthlyBudgetCents,
    String? colorHex,
    String? iconName,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final trimmedName = name.trim();
      if (trimmedName.isEmpty) {
        throw const ProfileException('Ingresa un nombre para la categoría.');
      }
      _validateDirection(direction);
      if (monthlyBudgetCents != null && monthlyBudgetCents < 0) {
        throw const ProfileException(
          'El presupuesto mensual no puede ser negativo.',
        );
      }

      if (parentId != null) {
        final parent =
            await (db.select(db.categories)..where(
                  (c) =>
                      c.id.equals(parentId) &
                      c.profileId.equals(profileId) &
                      c.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (parent == null) {
          throw const ProfileException('La categoría padre no existe.');
        }
        if (parent.direction != direction) {
          throw const ProfileException(
            'La subcategoría debe tener el mismo tipo que su categoría padre.',
          );
        }
      }

      final encryptedName = await session.encryptString(trimmedName);
      final inserted = await db
          .into(db.categories)
          .insertReturning(
            CategoriesCompanion.insert(
              profileId: profileId,
              parentId: Value(parentId),
              encryptedName: encryptedName,
              direction: direction,
              monthlyBudgetCents: Value(monthlyBudgetCents),
              colorHex: Value(colorHex),
              iconName: Value(iconName),
              uuid: Value(_generateUuid()),
              updatedAt: Value(_now()),
            ),
          );

      return FinanceCategory(
        id: inserted.id,
        profileId: inserted.profileId,
        parentId: inserted.parentId,
        name: trimmedName,
        direction: inserted.direction,
        monthlyBudgetCents: inserted.monthlyBudgetCents,
        colorHex: inserted.colorHex,
        iconName: inserted.iconName,
      );
    }, fallbackMessage: 'No se pudo crear la categoría.');
  }

  Future<FinanceCategory> updateCategory({
    required int id,
    String? name,
    String? direction,
    int? parentId,
    bool clearParentId = false,
    int? monthlyBudgetCents,
    bool clearMonthlyBudget = false,
    String? colorHex,
    bool clearColorHex = false,
    String? iconName,
    bool clearIconName = false,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.categories)..where(
                (c) =>
                    c.id.equals(id) &
                    c.profileId.equals(profileId) &
                    c.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La categoría seleccionada no existe.');
      }

      final nextDirection = direction ?? existing.direction;
      _validateDirection(nextDirection);

      final nextParentId = clearParentId
          ? null
          : (parentId ?? existing.parentId);
      if (nextParentId != null) {
        if (nextParentId == id) {
          throw const ProfileException(
            'Una categoría no puede ser padre de sí misma.',
          );
        }
        await _ensureNoCategoryCycle(
          profileId: profileId,
          categoryId: id,
          proposedParentId: nextParentId,
          expectedDirection: nextDirection,
        );
      }

      final nextBudget = clearMonthlyBudget
          ? null
          : (monthlyBudgetCents ?? existing.monthlyBudgetCents);
      if (nextBudget != null && nextBudget < 0) {
        throw const ProfileException(
          'El presupuesto mensual no puede ser negativo.',
        );
      }

      String decryptedName;
      Uint8List nextEncryptedName;
      if (name != null) {
        final trimmed = name.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException(
            'El nombre de la categoría no puede estar vacío.',
          );
        }
        decryptedName = trimmed;
        nextEncryptedName = await session.encryptString(trimmed);
      } else {
        decryptedName = await session.decryptString(existing.encryptedName);
        nextEncryptedName = existing.encryptedName;
      }

      await (db.update(db.categories)..where(
            (c) =>
                c.id.equals(id) &
                c.profileId.equals(profileId) &
                c.deletedAt.isNull(),
          ))
          .write(
            CategoriesCompanion(
              parentId: Value(nextParentId),
              encryptedName: Value(nextEncryptedName),
              direction: Value(nextDirection),
              monthlyBudgetCents: Value(nextBudget),
              colorHex: Value(
                clearColorHex ? null : (colorHex ?? existing.colorHex),
              ),
              iconName: Value(
                clearIconName ? null : (iconName ?? existing.iconName),
              ),
              updatedAt: Value(_now()),
            ),
          );

      final updated =
          await (db.select(db.categories)..where(
                (c) =>
                    c.id.equals(id) &
                    c.profileId.equals(profileId) &
                    c.deletedAt.isNull(),
              ))
              .getSingle();

      return FinanceCategory(
        id: updated.id,
        profileId: updated.profileId,
        parentId: updated.parentId,
        name: decryptedName,
        direction: updated.direction,
        monthlyBudgetCents: updated.monthlyBudgetCents,
        colorHex: updated.colorHex,
        iconName: updated.iconName,
      );
    }, fallbackMessage: 'No se pudo actualizar la categoría.');
  }

  Future<void> _ensureNoCategoryCycle({
    required int profileId,
    required int categoryId,
    required int proposedParentId,
    required String expectedDirection,
  }) async {
    final all =
        await (db.select(db.categories)..where(
              (c) => c.profileId.equals(profileId) & c.deletedAt.isNull(),
            ))
            .get();
    final byId = {for (final c in all) c.id: c};
    final parent = byId[proposedParentId];
    if (parent == null) {
      throw const ProfileException(
        'La categoría padre seleccionada no existe.',
      );
    }
    if (parent.direction != expectedDirection) {
      throw const ProfileException(
        'La categoría padre debe ser del mismo tipo (ingreso o gasto).',
      );
    }
    int? cursor = proposedParentId;
    final visited = <int>{};
    while (cursor != null) {
      if (cursor == categoryId) {
        throw const ProfileException(
          'No puedes crear una jerarquía circular de categorías.',
        );
      }
      if (!visited.add(cursor)) break;
      cursor = byId[cursor]?.parentId;
    }
  }

  Future<FinanceCategory> setCategoryBudget({
    required int categoryId,
    required int? monthlyBudgetCents,
  }) {
    return updateCategory(
      id: categoryId,
      monthlyBudgetCents: monthlyBudgetCents,
      clearMonthlyBudget: monthlyBudgetCents == null,
    );
  }

  Future<void> deleteCategory(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      await db.transaction(() async {
        final now = _now();
        final affected =
            await (db.update(db.categories)..where(
                  (c) =>
                      c.id.equals(id) &
                      c.profileId.equals(profileId) &
                      c.deletedAt.isNull(),
                ))
                .write(
                  CategoriesCompanion(
                    deletedAt: Value(now),
                    updatedAt: Value(now),
                  ),
                );
        if (affected == 0) {
          throw const ProfileException('La categoría seleccionada no existe.');
        }
        // Equivale a los antiguos ON DELETE SET NULL.
        await (db.update(db.categories)..where(
              (c) =>
                  c.profileId.equals(profileId) &
                  c.parentId.equals(id) &
                  c.deletedAt.isNull(),
            ))
            .write(
              CategoriesCompanion(
                parentId: const Value(null),
                updatedAt: Value(now),
              ),
            );
        await (db.update(db.transactions)..where(
              (t) =>
                  t.profileId.equals(profileId) &
                  t.categoryId.equals(id) &
                  t.deletedAt.isNull(),
            ))
            .write(
              TransactionsCompanion(
                categoryId: const Value(null),
                updatedAt: Value(now),
              ),
            );
        await (db.update(db.scheduledItems)..where(
              (s) =>
                  s.profileId.equals(profileId) &
                  s.categoryId.equals(id) &
                  s.deletedAt.isNull(),
            ))
            .write(
              ScheduledItemsCompanion(
                categoryId: const Value(null),
                updatedAt: Value(now),
              ),
            );
        await (db.update(db.templates)..where(
              (t) =>
                  t.profileId.equals(profileId) &
                  t.categoryId.equals(id) &
                  t.deletedAt.isNull(),
            ))
            .write(
              TemplatesCompanion(
                categoryId: const Value(null),
                updatedAt: Value(now),
              ),
            );
      });
    }, fallbackMessage: 'No se pudo eliminar la categoría.');
  }

  // ---------------------------------------------------------------------------
  // PLANTILLAS
  // ---------------------------------------------------------------------------

  Future<List<TransactionTemplate>> listTemplates({String? direction}) {
    return _guarded(() async {
      final profileId = _profileId;
      if (direction != null) {
        _validateDirection(direction);
      }

      final query = db.select(db.templates)
        ..where((t) {
          final base = t.profileId.equals(profileId) & t.deletedAt.isNull();
          return direction == null
              ? base
              : (base & t.direction.equals(direction));
        })
        ..orderBy([
          (t) => OrderingTerm.desc(t.usageCount),
          (t) => OrderingTerm.desc(t.id),
        ]);

      final rows = await query.get();
      final items = <TransactionTemplate>[];
      for (final row in rows) {
        items.add(await _decryptTemplate(row));
      }
      return items;
    }, fallbackMessage: 'No se pudieron cargar las plantillas.');
  }

  Future<TransactionTemplate> _decryptTemplate(Template row) async {
    final name = await _decryptTextSafe(
      row.encryptedName,
      field: 'template.encryptedName',
      uuid: row.uuid,
    );
    final description = await _decryptNullableSafe(
      row.encryptedDescription,
      field: 'template.encryptedDescription',
      uuid: row.uuid,
    );
    final note = await _decryptNullableSafe(
      row.encryptedNote,
      field: 'template.encryptedNote',
      uuid: row.uuid,
    );
    return TransactionTemplate(
      id: row.id,
      profileId: row.profileId,
      bankId: row.bankId,
      categoryId: row.categoryId,
      direction: row.direction,
      name: name.text,
      amountCents: row.amountCents,
      description: description.text,
      note: note.text,
      isAntExpense: row.isAntExpense,
      usageCount: row.usageCount,
      createdAt: row.createdAt,
      decryptionFailed: name.failed || description.failed || note.failed,
    );
  }

  Future<TransactionTemplate> createTemplate({
    required String name,
    required String direction,
    int? bankId,
    int? categoryId,
    int? amountCents,
    String? description,
    String? note,
    bool isAntExpense = false,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final trimmedName = name.trim();
      if (trimmedName.isEmpty) {
        throw const ProfileException('Ingresa un nombre para la plantilla.');
      }
      _validateDirection(direction);
      if (amountCents != null && amountCents <= 0) {
        throw const ProfileException(
          'El monto de la plantilla debe ser mayor que cero.',
        );
      }
      if (isAntExpense && direction != 'expense') {
        throw const ProfileException(
          'Solo los gastos pueden marcarse como gasto hormiga.',
        );
      }

      await _ensureBankValid(bankId, profileId);
      await _ensureCategoryValid(categoryId, profileId, direction);

      final encryptedName = await session.encryptString(trimmedName);
      final encryptedDesc = await _encryptNullable(description);
      final encryptedNote = await _encryptNullable(note);

      final inserted = await db
          .into(db.templates)
          .insertReturning(
            TemplatesCompanion.insert(
              profileId: profileId,
              bankId: Value(bankId),
              categoryId: Value(categoryId),
              direction: direction,
              encryptedName: encryptedName,
              amountCents: Value(amountCents),
              encryptedDescription: Value(encryptedDesc),
              encryptedNote: Value(encryptedNote),
              isAntExpense: Value(isAntExpense),
              uuid: Value(_generateUuid()),
              updatedAt: Value(_now()),
            ),
          );

      return TransactionTemplate(
        id: inserted.id,
        profileId: inserted.profileId,
        bankId: inserted.bankId,
        categoryId: inserted.categoryId,
        direction: inserted.direction,
        name: trimmedName,
        amountCents: inserted.amountCents,
        description: description?.trim().isEmpty ?? true
            ? null
            : description!.trim(),
        note: note?.trim().isEmpty ?? true ? null : note!.trim(),
        isAntExpense: inserted.isAntExpense,
        usageCount: inserted.usageCount,
        createdAt: inserted.createdAt,
      );
    }, fallbackMessage: 'No se pudo crear la plantilla.');
  }

  Future<TransactionTemplate> updateTemplate({
    required int id,
    String? name,
    String? direction,
    int? bankId,
    bool clearBankId = false,
    int? categoryId,
    bool clearCategoryId = false,
    int? amountCents,
    bool clearAmountCents = false,
    String? description,
    bool clearDescription = false,
    String? note,
    bool clearNote = false,
    bool? isAntExpense,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.templates)..where(
                (t) =>
                    t.id.equals(id) &
                    t.profileId.equals(profileId) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La plantilla seleccionada no existe.');
      }

      final nextDirection = direction ?? existing.direction;
      _validateDirection(nextDirection);

      final nextBankId = clearBankId ? null : (bankId ?? existing.bankId);
      final nextCategoryId = clearCategoryId
          ? null
          : (categoryId ?? existing.categoryId);
      final nextAmount = clearAmountCents
          ? null
          : (amountCents ?? existing.amountCents);
      final nextAnt = nextDirection == 'income'
          ? false
          : (isAntExpense ?? existing.isAntExpense);

      if (nextAmount != null && nextAmount <= 0) {
        throw const ProfileException(
          'El monto de la plantilla debe ser mayor que cero.',
        );
      }

      await _ensureBankValid(nextBankId, profileId);
      await _ensureCategoryValid(nextCategoryId, profileId, nextDirection);

      final nextEncryptedName = name != null
          ? await (() async {
              final trimmed = name.trim();
              if (trimmed.isEmpty) {
                throw const ProfileException(
                  'El nombre de la plantilla no puede estar vacío.',
                );
              }
              return session.encryptString(trimmed);
            })()
          : existing.encryptedName;

      final nextEncryptedDesc = clearDescription
          ? null
          : (description != null
                ? await _encryptNullable(description)
                : existing.encryptedDescription);
      final nextEncryptedNote = clearNote
          ? null
          : (note != null
                ? await _encryptNullable(note)
                : existing.encryptedNote);

      await (db.update(db.templates)..where(
            (t) =>
                t.id.equals(id) &
                t.profileId.equals(profileId) &
                t.deletedAt.isNull(),
          ))
          .write(
            TemplatesCompanion(
              bankId: Value(nextBankId),
              categoryId: Value(nextCategoryId),
              direction: Value(nextDirection),
              encryptedName: Value(nextEncryptedName),
              amountCents: Value(nextAmount),
              encryptedDescription: Value(nextEncryptedDesc),
              encryptedNote: Value(nextEncryptedNote),
              isAntExpense: Value(nextAnt),
              updatedAt: Value(_now()),
            ),
          );

      final updated =
          await (db.select(db.templates)..where(
                (t) =>
                    t.id.equals(id) &
                    t.profileId.equals(profileId) &
                    t.deletedAt.isNull(),
              ))
              .getSingle();
      return _decryptTemplate(updated);
    }, fallbackMessage: 'No se pudo actualizar la plantilla.');
  }

  Future<void> deleteTemplate(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final now = _now();
      final deleted =
          await (db.update(db.templates)..where(
                (t) =>
                    t.id.equals(id) &
                    t.profileId.equals(profileId) &
                    t.deletedAt.isNull(),
              ))
              .write(
                TemplatesCompanion(
                  deletedAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
      if (deleted == 0) {
        throw const ProfileException('La plantilla seleccionada no existe.');
      }
    }, fallbackMessage: 'No se pudo eliminar la plantilla.');
  }

  Future<void> incrementTemplateUsage(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      await db.transaction(() async {
        final existing =
            await (db.select(db.templates)..where(
                  (t) =>
                      t.id.equals(id) &
                      t.profileId.equals(profileId) &
                      t.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (existing == null) {
          throw const ProfileException('La plantilla seleccionada no existe.');
        }
        await (db.update(db.templates)..where(
              (t) =>
                  t.id.equals(id) &
                  t.profileId.equals(profileId) &
                  t.deletedAt.isNull(),
            ))
            .write(
              TemplatesCompanion(
                usageCount: Value(existing.usageCount + 1),
                updatedAt: Value(_now()),
              ),
            );
      });
    }, fallbackMessage: 'No se pudo actualizar el uso de la plantilla.');
  }

  // ---------------------------------------------------------------------------
  // PROGRAMADOS: INGRESOS, GASTOS FIJOS Y CUOTAS
  // ---------------------------------------------------------------------------

  Future<ScheduledItemView> _decryptScheduledItem(
    ScheduledItem row, {
    required Map<int, String> bankCurrencies,
  }) async {
    final name = await _decryptTextSafe(
      row.encryptedName,
      field: 'scheduled_item.encryptedName',
      uuid: row.uuid,
    );
    return ScheduledItemView(
      id: row.id,
      profileId: row.profileId,
      kind: row.kind,
      name: name.text,
      amountCents: row.amountCents,
      dayOfMonth: row.dayOfMonth,
      bankId: row.bankId,
      categoryId: row.categoryId,
      isActive: row.isActive,
      totalInstallments: row.totalInstallments,
      startDate: row.startDate,
      cardLast4: row.cardLast4,
      intervalMonths: row.intervalMonths,
      currency: row.bankId != null
          ? (bankCurrencies[row.bankId] ?? 'USD')
          : 'USD',
      createdAt: row.createdAt,
      decryptionFailed: name.failed,
    );
  }

  Future<List<ScheduledItemView>> listScheduledItems({String? kind}) {
    return _guarded(() async {
      final profileId = _profileId;
      if (kind != null && !_scheduledKinds.contains(kind)) {
        throw const ProfileException('El tipo de programación no es válido.');
      }

      final query = db.select(db.scheduledItems)
        ..where((s) {
          final base = s.profileId.equals(profileId) & s.deletedAt.isNull();
          return kind == null ? base : (base & s.kind.equals(kind));
        })
        ..orderBy([(s) => OrderingTerm.asc(s.id)]);

      final rows = await query.get();
      final bankCurrencies = await _bankCurrencies(profileId);
      final result = <ScheduledItemView>[];
      for (final row in rows) {
        result.add(
          await _decryptScheduledItem(row, bankCurrencies: bankCurrencies),
        );
      }
      return result;
    }, fallbackMessage: 'No se pudieron cargar los programados.');
  }

  Future<ScheduledItemView?> getScheduledItem(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final row =
          await (db.select(db.scheduledItems)..where(
                (s) =>
                    s.id.equals(id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) return null;
      final bankCurrencies = await _bankCurrencies(profileId);
      return _decryptScheduledItem(row, bankCurrencies: bankCurrencies);
    }, fallbackMessage: 'No se pudo cargar el programado.');
  }

  Future<int> createScheduledItem({
    required String kind,
    int? bankId,
    int? categoryId,
    required String name,
    required int amountCents,
    int? dayOfMonth,
    int? totalInstallments,
    DateTime? startDate,
    String? cardLast4,
    bool isActive = true,
    int intervalMonths = 1,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      if (!_scheduledKinds.contains(kind)) {
        throw const ProfileException('El tipo de programación no es válido.');
      }
      final trimmedName = name.trim();
      if (trimmedName.isEmpty) {
        throw const ProfileException('Ingresa un nombre para el programado.');
      }
      if (amountCents <= 0) {
        throw const ProfileException(
          'El importe programado debe ser mayor que cero.',
        );
      }
      if (intervalMonths < 1) {
        throw const ProfileException(
          'El intervalo en meses debe ser al menos 1.',
        );
      }

      int? effectiveDay;
      int? effectiveTotal;
      DateTime? effectiveStart;
      String? effectiveCard;

      if (kind == 'installment') {
        if (totalInstallments == null || totalInstallments <= 0) {
          throw const ProfileException(
            'La compra debe tener un número válido de cuotas.',
          );
        }
        effectiveTotal = totalInstallments;
        effectiveStart = startDate?.toLocal();
        final trimmedCard = cardLast4?.trim();
        effectiveCard = (trimmedCard == null || trimmedCard.isEmpty)
            ? null
            : trimmedCard;
      } else {
        if (dayOfMonth == null || dayOfMonth < 1 || dayOfMonth > 31) {
          throw const ProfileException(
            'El día de la programación debe estar entre 1 y 31.',
          );
        }
        effectiveDay = dayOfMonth;
      }

      await _ensureBankValid(bankId, profileId);
      await _ensureCategoryValid(
        categoryId,
        profileId,
        kind == 'income' ? 'income' : 'expense',
      );

      final encryptedName = await session.encryptString(trimmedName);
      final inserted = await db
          .into(db.scheduledItems)
          .insertReturning(
            ScheduledItemsCompanion.insert(
              profileId: profileId,
              kind: kind,
              bankId: Value(bankId),
              categoryId: Value(categoryId),
              encryptedName: encryptedName,
              amountCents: amountCents,
              dayOfMonth: Value(effectiveDay),
              intervalMonths: Value(intervalMonths),
              isActive: Value(isActive),
              totalInstallments: Value(effectiveTotal),
              startDate: Value(effectiveStart),
              cardLast4: Value(effectiveCard),
              uuid: Value(_generateUuid()),
              updatedAt: Value(_now()),
            ),
          );
      return inserted.id;
    }, fallbackMessage: 'No se pudo crear el programado.');
  }

  Future<void> updateScheduledItem(
    int id, {
    String? kind,
    int? bankId,
    bool clearBankId = false,
    int? categoryId,
    bool clearCategoryId = false,
    String? name,
    int? amountCents,
    int? dayOfMonth,
    bool clearDayOfMonth = false,
    int? totalInstallments,
    bool clearTotalInstallments = false,
    DateTime? startDate,
    bool clearStartDate = false,
    String? cardLast4,
    bool clearCardLast4 = false,
    bool? isActive,
    int? intervalMonths,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.scheduledItems)..where(
                (s) =>
                    s.id.equals(id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La programación seleccionada no existe.');
      }

      final nextKind = kind ?? existing.kind;
      if (!_scheduledKinds.contains(nextKind)) {
        throw const ProfileException('El tipo de programación no es válido.');
      }

      final nextAmount = amountCents ?? existing.amountCents;
      if (nextAmount <= 0) {
        throw const ProfileException(
          'El importe programado debe ser mayor que cero.',
        );
      }

      final nextInterval = intervalMonths ?? existing.intervalMonths;
      if (nextInterval < 1) {
        throw const ProfileException(
          'El intervalo en meses debe ser al menos 1.',
        );
      }

      final existingName = await session.decryptString(existing.encryptedName);
      Uint8List nextEncryptedName;
      if (name != null) {
        final trimmedName = name.trim();
        if (trimmedName.isEmpty) {
          throw const ProfileException(
            'El nombre del programado no puede estar vacío.',
          );
        }
        nextEncryptedName = trimmedName == existingName
            ? existing.encryptedName
            : await session.encryptString(trimmedName);
      } else {
        nextEncryptedName = existing.encryptedName;
      }

      int? nextDay;
      int? nextTotal;
      DateTime? nextStart;
      String? nextCard;

      if (nextKind == 'installment') {
        nextTotal = clearTotalInstallments
            ? null
            : (totalInstallments ?? existing.totalInstallments);
        if (nextTotal == null || nextTotal <= 0) {
          throw const ProfileException(
            'La compra debe tener un número válido de cuotas.',
          );
        }
        if (clearStartDate) {
          nextStart = null;
        } else if (startDate != null) {
          nextStart = startDate.toLocal();
        } else {
          nextStart = existing.startDate;
        }
        if (clearCardLast4) {
          nextCard = null;
        } else if (cardLast4 != null) {
          final trimmedCard = cardLast4.trim();
          nextCard = trimmedCard.isEmpty ? null : trimmedCard;
        } else {
          nextCard = existing.cardLast4;
        }
      } else {
        nextDay = clearDayOfMonth ? null : (dayOfMonth ?? existing.dayOfMonth);
        if (nextDay == null || nextDay < 1 || nextDay > 31) {
          throw const ProfileException(
            'El día de la programación debe estar entre 1 y 31.',
          );
        }
      }

      final nextBankId = clearBankId ? null : (bankId ?? existing.bankId);
      final nextCategoryId = clearCategoryId
          ? null
          : (categoryId ?? existing.categoryId);
      await _ensureBankValid(nextBankId, profileId);
      await _ensureCategoryValid(
        nextCategoryId,
        profileId,
        nextKind == 'income' ? 'income' : 'expense',
      );

      await (db.update(db.scheduledItems)..where(
            (s) =>
                s.id.equals(id) &
                s.profileId.equals(profileId) &
                s.deletedAt.isNull(),
          ))
          .write(
            ScheduledItemsCompanion(
              kind: Value(nextKind),
              bankId: Value(nextBankId),
              categoryId: Value(nextCategoryId),
              encryptedName: Value(nextEncryptedName),
              amountCents: Value(nextAmount),
              dayOfMonth: Value(nextDay),
              intervalMonths: Value(nextInterval),
              isActive: Value(isActive ?? existing.isActive),
              totalInstallments: Value(nextTotal),
              startDate: Value(nextStart),
              cardLast4: Value(nextCard),
              updatedAt: Value(_now()),
            ),
          );
    }, fallbackMessage: 'No se pudo actualizar el programado.');
  }

  Future<void> deleteScheduledItem(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      await db.transaction(() async {
        final now = _now();
        final deleted =
            await (db.update(db.scheduledItems)..where(
                  (s) =>
                      s.id.equals(id) &
                      s.profileId.equals(profileId) &
                      s.deletedAt.isNull(),
                ))
                .write(
                  ScheduledItemsCompanion(
                    deletedAt: Value(now),
                    updatedAt: Value(now),
                  ),
                );
        if (deleted == 0) {
          throw const ProfileException(
            'La programación seleccionada no existe.',
          );
        }
        // Equivale al antiguo ON DELETE SET NULL en los movimientos.
        await (db.update(db.transactions)..where(
              (t) =>
                  t.profileId.equals(profileId) &
                  t.scheduledItemId.equals(id) &
                  t.deletedAt.isNull(),
            ))
            .write(
              TransactionsCompanion(
                scheduledItemId: const Value(null),
                updatedAt: Value(now),
              ),
            );
      });
    }, fallbackMessage: 'No se pudo eliminar el programado.');
  }

  Future<void> setScheduledItemActive(int id, bool active) {
    return _guarded(() async {
      final profileId = _profileId;
      final updated =
          await (db.update(db.scheduledItems)..where(
                (s) =>
                    s.id.equals(id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .write(
                ScheduledItemsCompanion(
                  isActive: Value(active),
                  updatedAt: Value(_now()),
                ),
              );
      if (updated == 0) {
        throw const ProfileException('La programación seleccionada no existe.');
      }
    }, fallbackMessage: 'No se pudo actualizar el programado.');
  }

  Future<List<PendingItemView>> _pendingPeriod(
    String periodKey, {
    required String kind,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _assertPeriodKeySanity(periodKey);

      final rows = kind == 'income'
          ? await db.pendingIncomes(profileId, periodKey)
          : await db.pendingFixedExpenses(profileId, periodKey);
      if (rows.isEmpty) return const <PendingItemView>[];

      final periodParts = periodKey.split('-');
      final targetMonth = DateTime(
        int.parse(periodParts[0]),
        int.parse(periodParts[1]),
        1,
      );
      final bankCurrencies = await _bankCurrencies(profileId);

      final result = <PendingItemView>[];
      for (final row in rows) {
        if (!_matchesInterval(row, targetMonth)) continue;
        final name = await _decryptTextSafe(
          row.encryptedName,
          field: 'scheduled_item.encryptedName',
          uuid: row.uuid,
        );
        result.add(
          PendingItemView(
            id: row.id,
            profileId: row.profileId,
            kind: row.kind,
            name: name.text,
            amountCents: row.amountCents,
            dayOfMonth: row.dayOfMonth,
            bankId: row.bankId,
            categoryId: row.categoryId,
            currency: row.bankId != null
                ? (bankCurrencies[row.bankId] ?? 'USD')
                : 'USD',
            intervalMonths: row.intervalMonths,
            decryptionFailed: name.failed,
          ),
        );
      }
      result.sort((a, b) {
        final aDay = a.dayOfMonth ?? 32;
        final bDay = b.dayOfMonth ?? 32;
        final dayCmp = aDay.compareTo(bDay);
        if (dayCmp != 0) return dayCmp;
        return a.id.compareTo(b.id);
      });
      return result;
    }, fallbackMessage: 'No se pudieron cargar los pendientes.');
  }

  Future<List<PendingItemView>> pendingIncomes(String periodKey) {
    return _pendingPeriod(periodKey, kind: 'income');
  }

  Future<List<PendingItemView>> pendingFixedExpenses(String periodKey) {
    return _pendingPeriod(periodKey, kind: 'fixed_expense');
  }

  Future<List<InstallmentProgressView>> installmentsPending() {
    return _guarded(() async {
      final profileId = _profileId;
      final rows =
          await (db.select(db.scheduledItems)
                ..where(
                  (s) =>
                      s.profileId.equals(profileId) &
                      s.kind.equals('installment') &
                      s.isActive.equals(true) &
                      s.deletedAt.isNull(),
                )
                ..orderBy([(s) => OrderingTerm.asc(s.id)]))
              .get();
      if (rows.isEmpty) return const <InstallmentProgressView>[];

      final ids = rows.map((r) => r.id).toList();
      final paidRows =
          await (db.select(db.transactions)..where(
                (t) =>
                    t.profileId.equals(profileId) &
                    t.scheduledItemId.isIn(ids) &
                    t.direction.equals('expense') &
                    t.installmentNumber.isNotNull() &
                    t.deletedAt.isNull(),
              ))
              .get();
      final paidNumbersByItem = <int, Set<int>>{};
      for (final tx in paidRows) {
        final itemId = tx.scheduledItemId;
        final number = tx.installmentNumber;
        if (itemId == null || number == null) continue;
        paidNumbersByItem.putIfAbsent(itemId, () => <int>{}).add(number);
      }

      final bankCurrencies = await _bankCurrencies(profileId);
      final result = <InstallmentProgressView>[];
      for (final row in rows) {
        final total = row.totalInstallments ?? 0;
        final paidSet = paidNumbersByItem[row.id] ?? const <int>{};
        final paidCount = paidSet.where((n) => n >= 1 && n <= total).length;
        int? nextNumber;
        for (var n = 1; n <= total; n++) {
          if (!paidSet.contains(n)) {
            nextNumber = n;
            break;
          }
        }
        final remainingCount = max(0, total - paidCount);
        final name = await _decryptTextSafe(
          row.encryptedName,
          field: 'scheduled_item.encryptedName',
          uuid: row.uuid,
        );
        result.add(
          InstallmentProgressView(
            id: row.id,
            profileId: row.profileId,
            name: name.text,
            amountCents: row.amountCents,
            paidCount: paidCount,
            totalCount: total,
            nextInstallmentNumber: nextNumber,
            remainingCents: row.amountCents * remainingCount,
            bankId: row.bankId,
            categoryId: row.categoryId,
            currency: row.bankId != null
                ? (bankCurrencies[row.bankId] ?? 'USD')
                : 'USD',
            startDate: row.startDate,
            cardLast4: row.cardLast4,
            intervalMonths: row.intervalMonths,
            decryptionFailed: name.failed,
          ),
        );
      }
      return result;
    }, fallbackMessage: 'No se pudieron cargar las cuotas.');
  }

  Future<Set<int>> overdueIds(DateTime now) {
    return _guarded(() async {
      final localNow = now.toLocal();
      final periodKey = _periodKeyFor(localNow);
      final incomes = await pendingIncomes(periodKey);
      final fixedExpenses = await pendingFixedExpenses(periodKey);
      return <int>{
        for (final item in [...incomes, ...fixedExpenses])
          if (item.dayOfMonth != null && item.dayOfMonth! < localNow.day)
            item.id,
      };
    }, fallbackMessage: 'No se pudieron calcular los vencidos.');
  }

  Future<void> _ensureNoPeriodMovement({
    required ScheduledItem item,
    required String periodKey,
  }) async {
    final existing =
        await (db.select(db.transactions)..where(
              (t) =>
                  t.profileId.equals(item.profileId) &
                  t.scheduledItemId.equals(item.id) &
                  t.periodKey.equals(periodKey) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (existing != null) {
      if (item.kind == 'income') {
        throw ProfileException(
          'Este ingreso ya fue registrado para $periodKey.',
        );
      }
      if (item.kind == 'fixed_expense') {
        throw ProfileException(
          'Este gasto fijo ya fue registrado para $periodKey.',
        );
      }
      throw ProfileException(
        'Esta programación ya fue registrada para $periodKey.',
      );
    }
  }

  /// Marca como cumplido un ingreso o gasto fijo del período indicado,
  /// creando el movimiento real correspondiente. Es idempotente por período.
  Future<FinanceTransaction> markScheduledDone({
    required int scheduledItemId,
    required DateTime date,
    required String periodKey,
    int? bankId,
    int? categoryId,
    String? descriptionOverride,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _assertPeriodKeySanity(periodKey);

      final item =
          await (db.select(db.scheduledItems)..where(
                (s) =>
                    s.id.equals(scheduledItemId) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (item == null) {
        throw const ProfileException('La programación seleccionada no existe.');
      }
      if (item.kind != 'income' && item.kind != 'fixed_expense') {
        throw const ProfileException(
          'Esta programación es una compra en cuotas; usa Pagar cuota.',
        );
      }
      if (!item.isActive) {
        throw const ProfileException('La programación está desactivada.');
      }

      final direction = item.kind == 'income' ? 'income' : 'expense';
      final selectedBankId = bankId ?? item.bankId;
      final selectedCategoryId = categoryId ?? item.categoryId;
      await _ensureBankValid(selectedBankId, profileId);
      await _ensureCategoryValid(selectedCategoryId, profileId, direction);
      await _ensureNoPeriodMovement(item: item, periodKey: periodKey);

      final itemName = await session.decryptString(item.encryptedName);
      final override = descriptionOverride?.trim();
      final description = (override == null || override.isEmpty)
          ? itemName
          : override;
      final encryptedDescription = await _encryptNullable(description);

      final inserted = await db
          .into(db.transactions)
          .insertReturning(
            TransactionsCompanion.insert(
              profileId: profileId,
              bankId: Value(selectedBankId),
              categoryId: Value(selectedCategoryId),
              scheduledItemId: Value(item.id),
              direction: direction,
              isAntExpense: const Value(false),
              amountCents: item.amountCents,
              date: date.toLocal(),
              periodKey: Value(periodKey),
              installmentNumber: const Value(null),
              encryptedDescription: Value(encryptedDescription),
              uuid: Value(_generateUuid()),
              updatedAt: Value(_now()),
            ),
          );
      return _decryptTransaction(inserted);
    }, fallbackMessage: 'No se pudo registrar la programación.');
  }

  /// Omite el período indicado sin afectar saldos: crea un movimiento de
  /// importe cero con nota "omitido" para que deje de figurar como pendiente.
  Future<FinanceTransaction> skipScheduledPeriod({
    required int scheduledItemId,
    required String periodKey,
    DateTime? date,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _assertPeriodKeySanity(periodKey);

      final item =
          await (db.select(db.scheduledItems)..where(
                (s) =>
                    s.id.equals(scheduledItemId) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (item == null) {
        throw const ProfileException('La programación seleccionada no existe.');
      }
      if (item.kind != 'income' && item.kind != 'fixed_expense') {
        throw const ProfileException(
          'Solo los ingresos y gastos fijos se pueden saltar por mes.',
        );
      }
      if (!item.isActive) {
        throw const ProfileException('La programación está desactivada.');
      }
      await _ensureNoPeriodMovement(item: item, periodKey: periodKey);

      final direction = item.kind == 'income' ? 'income' : 'expense';
      final itemName = await session.decryptString(item.encryptedName);
      final encryptedDescription = await _encryptNullable(itemName);
      final encryptedNote = await session.encryptString('omitido');
      final localDate = (date ?? DateTime.now()).toLocal();

      final inserted = await db
          .into(db.transactions)
          .insertReturning(
            TransactionsCompanion.insert(
              profileId: profileId,
              bankId: Value(item.bankId),
              categoryId: Value(item.categoryId),
              scheduledItemId: Value(item.id),
              direction: direction,
              isAntExpense: const Value(false),
              amountCents: 0,
              date: localDate,
              periodKey: Value(periodKey),
              installmentNumber: const Value(null),
              encryptedDescription: Value(encryptedDescription),
              encryptedNote: Value(encryptedNote),
              uuid: Value(_generateUuid()),
              updatedAt: Value(_now()),
            ),
          );
      return _decryptTransaction(inserted);
    }, fallbackMessage: 'No se pudo omitir este período.');
  }

  /// Alias descriptivo para omitir el período actual de un programado.
  Future<FinanceTransaction> skipScheduledItem({
    required int scheduledItemId,
    required String periodKey,
    DateTime? date,
  }) {
    return skipScheduledPeriod(
      scheduledItemId: scheduledItemId,
      periodKey: periodKey,
      date: date,
    );
  }

  /// Registra una cuota específica de una compra en cuotas.
  Future<FinanceTransaction> payInstallment({
    required int scheduledItemId,
    required int installmentNumber,
    required DateTime date,
    int? bankId,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final item =
          await (db.select(db.scheduledItems)..where(
                (s) =>
                    s.id.equals(scheduledItemId) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (item == null) {
        throw const ProfileException('La compra seleccionada no existe.');
      }
      if (item.kind != 'installment') {
        throw const ProfileException(
          'La programación seleccionada no es una compra en cuotas.',
        );
      }
      if (!item.isActive) {
        throw const ProfileException('La programación está desactivada.');
      }

      final total = item.totalInstallments ?? 0;
      if (installmentNumber < 1 || installmentNumber > total) {
        throw ProfileException(
          'El número de cuota debe estar entre 1 y $total.',
        );
      }

      final selectedBankId = bankId ?? item.bankId;
      await _ensureBankValid(selectedBankId, profileId);
      await _ensureCategoryValid(item.categoryId, profileId, 'expense');

      final alreadyPaid =
          await (db.select(db.transactions)..where(
                (t) =>
                    t.profileId.equals(profileId) &
                    t.scheduledItemId.equals(item.id) &
                    t.installmentNumber.equals(installmentNumber) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (alreadyPaid != null) {
        throw ProfileException(
          'La cuota número $installmentNumber ya fue registrada.',
        );
      }

      final itemName = await session.decryptString(item.encryptedName);
      final encryptedDescription = await _encryptNullable(itemName);
      final inserted = await db
          .into(db.transactions)
          .insertReturning(
            TransactionsCompanion.insert(
              profileId: profileId,
              bankId: Value(selectedBankId),
              categoryId: Value(item.categoryId),
              scheduledItemId: Value(item.id),
              direction: 'expense',
              isAntExpense: const Value(false),
              amountCents: item.amountCents,
              date: date.toLocal(),
              periodKey: const Value(null),
              installmentNumber: Value(installmentNumber),
              encryptedDescription: Value(encryptedDescription),
              uuid: Value(_generateUuid()),
              updatedAt: Value(_now()),
            ),
          );
      return _decryptTransaction(inserted);
    }, fallbackMessage: 'No se pudo registrar el pago de la cuota.');
  }

  // ---------------------------------------------------------------------------
  // MOVIMIENTOS / TRANSACCIONES
  // ---------------------------------------------------------------------------

  Future<List<FinanceTransaction>> listTransactions({
    TransactionFilters? filters,
    int limit = 50,
    int offset = 0,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      if (limit <= 0) {
        throw const ProfileException(
          'El límite de consulta debe ser positivo.',
        );
      }
      if (offset < 0) {
        throw const ProfileException(
          'El desplazamiento no puede ser negativo.',
        );
      }

      if (filters?.direction != null) {
        _validateDirection(filters!.direction!);
      }

      Set<int>? categoryIds;
      if (filters?.categoryId != null) {
        if (filters!.includeSubcategories) {
          categoryIds = await _collectCategorySubtreeIds(
            profileId,
            filters.categoryId!,
          );
        } else {
          categoryIds = {filters.categoryId!};
        }
      }

      final fromLocal = filters?.fromDate == null
          ? null
          : DateTime(
              filters!.fromDate!.year,
              filters.fromDate!.month,
              filters.fromDate!.day,
            );
      final toExclusiveLocal = filters?.toDate == null
          ? null
          : DateTime(
              filters!.toDate!.year,
              filters.toDate!.month,
              filters.toDate!.day + 1,
            );

      final query = db.select(db.transactions)
        ..where((t) {
          Expression<bool> expr =
              t.profileId.equals(profileId) & t.deletedAt.isNull();
          if (filters?.direction != null) {
            expr = expr & t.direction.equals(filters!.direction!);
          }
          if (filters?.bankId != null) {
            expr = expr & t.bankId.equals(filters!.bankId!);
          }
          if (categoryIds != null) {
            expr = expr & t.categoryId.isIn(categoryIds);
          }
          if (fromLocal != null) {
            expr = expr & t.date.isBiggerOrEqualValue(fromLocal);
          }
          if (toExclusiveLocal != null) {
            expr = expr & t.date.isSmallerThanValue(toExclusiveLocal);
          }
          if (filters?.isAntExpense != null) {
            expr = expr & t.isAntExpense.equals(filters!.isAntExpense!);
          }
          return expr;
        })
        ..orderBy([
          (t) => OrderingTerm.desc(t.date),
          (t) => OrderingTerm.desc(t.id),
        ]);

      final searchNormalized = filters?.searchQuery?.trim().toLowerCase() ?? '';
      if (searchNormalized.isEmpty) {
        query.limit(limit, offset: offset);
        final rows = await query.get();
        return Future.wait(rows.map(_decryptTransaction));
      }

      // La descripción y la nota están cifradas con AES-GCM: debemos descifrar
      // los candidatos filtrados por SQL para buscar texto en claro.
      final rows = await query.get();
      final matches = <FinanceTransaction>[];
      var skipped = 0;

      for (final row in rows) {
        final decrypted = await _decryptTransaction(row);
        final descMatch =
            decrypted.description?.toLowerCase().contains(searchNormalized) ??
            false;
        final noteMatch =
            decrypted.note?.toLowerCase().contains(searchNormalized) ?? false;
        if (!descMatch && !noteMatch) continue;

        if (skipped < offset) {
          skipped++;
          continue;
        }
        matches.add(decrypted);
        if (matches.length >= limit) break;
      }

      return matches;
    }, fallbackMessage: 'No se pudieron cargar los movimientos.');
  }

  Future<Set<int>> _collectCategorySubtreeIds(
    int profileId,
    int rootCategoryId,
  ) async {
    final all =
        await (db.select(db.categories)..where(
              (c) => c.profileId.equals(profileId) & c.deletedAt.isNull(),
            ))
            .get();
    final childrenByParent = <int, List<int>>{};
    for (final cat in all) {
      if (cat.parentId != null) {
        childrenByParent.putIfAbsent(cat.parentId!, () => []).add(cat.id);
      }
    }
    final result = <int>{};
    final queue = <int>[rootCategoryId];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      if (!result.add(current)) continue;
      final children = childrenByParent[current];
      if (children != null) {
        queue.addAll(children);
      }
    }
    return result;
  }

  Future<FinanceTransaction> _decryptTransaction(Transaction row) async {
    final description = await _decryptNullableSafe(
      row.encryptedDescription,
      field: 'transaction.encryptedDescription',
      uuid: row.uuid,
    );
    final note = await _decryptNullableSafe(
      row.encryptedNote,
      field: 'transaction.encryptedNote',
      uuid: row.uuid,
    );
    return FinanceTransaction(
      id: row.id,
      profileId: row.profileId,
      bankId: row.bankId,
      categoryId: row.categoryId,
      scheduledItemId: row.scheduledItemId,
      direction: row.direction,
      isAntExpense: row.isAntExpense,
      amountCents: row.amountCents,
      date: row.date,
      periodKey: row.periodKey,
      installmentNumber: row.installmentNumber,
      description: description.text,
      note: note.text,
      createdAt: row.createdAt,
      decryptionFailed: description.failed || note.failed,
    );
  }

  Future<FinanceTransaction> createTransaction({
    required String direction,
    required int bankId,
    int? categoryId,
    required int amountCents,
    required DateTime date,
    String? description,
    String? note,
    bool isAntExpense = false,
    int? scheduledItemId,
    String? periodKey,
    int? installmentNumber,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validateDirection(direction);
      if (amountCents <= 0) {
        throw const ProfileException('El monto debe ser mayor que cero.');
      }
      if (isAntExpense && direction != 'expense') {
        throw const ProfileException('Un gasto hormiga debe ser un egreso.');
      }

      await _ensureBankValid(bankId, profileId);
      await _ensureCategoryValid(categoryId, profileId, direction);

      final encryptedDesc = await _encryptNullable(description);
      final encryptedNote = await _encryptNullable(note);
      final localDate = date.toLocal();

      final inserted = await db
          .into(db.transactions)
          .insertReturning(
            TransactionsCompanion.insert(
              profileId: profileId,
              bankId: Value(bankId),
              categoryId: Value(categoryId),
              scheduledItemId: Value(scheduledItemId),
              direction: direction,
              isAntExpense: Value(isAntExpense),
              amountCents: amountCents,
              date: localDate,
              periodKey: Value(periodKey),
              installmentNumber: Value(installmentNumber),
              encryptedDescription: Value(encryptedDesc),
              encryptedNote: Value(encryptedNote),
              uuid: Value(_generateUuid()),
              updatedAt: Value(_now()),
            ),
          );

      return FinanceTransaction(
        id: inserted.id,
        profileId: inserted.profileId,
        bankId: inserted.bankId,
        categoryId: inserted.categoryId,
        scheduledItemId: inserted.scheduledItemId,
        direction: inserted.direction,
        isAntExpense: inserted.isAntExpense,
        amountCents: inserted.amountCents,
        date: inserted.date,
        periodKey: inserted.periodKey,
        installmentNumber: inserted.installmentNumber,
        description: description?.trim().isEmpty ?? true
            ? null
            : description!.trim(),
        note: note?.trim().isEmpty ?? true ? null : note!.trim(),
        createdAt: inserted.createdAt,
      );
    }, fallbackMessage: 'No se pudo guardar el movimiento.');
  }

  Future<FinanceTransaction> duplicateTransaction(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.transactions)..where(
                (t) =>
                    t.id.equals(id) &
                    t.profileId.equals(profileId) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El movimiento seleccionado no existe.');
      }

      final clearDesc = await _decryptNullable(existing.encryptedDescription);
      final clearNote = await _decryptNullable(existing.encryptedNote);
      final reEncryptedDesc = await _encryptNullable(clearDesc);
      final reEncryptedNote = await _encryptNullable(clearNote);

      final now = DateTime.now();
      final inserted = await db
          .into(db.transactions)
          .insertReturning(
            TransactionsCompanion.insert(
              profileId: profileId,
              bankId: Value(existing.bankId),
              categoryId: Value(existing.categoryId),
              // No copiar vínculos de programación para evitar violar índices únicos.
              scheduledItemId: const Value(null),
              direction: existing.direction,
              isAntExpense: Value(existing.isAntExpense),
              amountCents: existing.amountCents,
              date: now,
              periodKey: const Value(null),
              installmentNumber: const Value(null),
              encryptedDescription: Value(reEncryptedDesc),
              encryptedNote: Value(reEncryptedNote),
              uuid: Value(_generateUuid()),
              updatedAt: Value(now),
            ),
          );

      return FinanceTransaction(
        id: inserted.id,
        profileId: inserted.profileId,
        bankId: inserted.bankId,
        categoryId: inserted.categoryId,
        scheduledItemId: inserted.scheduledItemId,
        direction: inserted.direction,
        isAntExpense: inserted.isAntExpense,
        amountCents: inserted.amountCents,
        date: inserted.date,
        periodKey: inserted.periodKey,
        installmentNumber: inserted.installmentNumber,
        description: clearDesc,
        note: clearNote,
        createdAt: inserted.createdAt,
      );
    }, fallbackMessage: 'No se pudo duplicar el movimiento.');
  }

  /// Elimina un movimiento guardando su instantánea en memoria para permitir Deshacer.
  Future<String> deleteTransaction(int id) {
    return deleteTransactions([id]);
  }

  /// Oculta (soft-delete) movimientos y devuelve un token temporal en memoria
  /// para restaurarlos con [restoreDeletedTransactions].
  Future<String> deleteTransactions(List<int> ids) {
    return _guarded(() async {
      final profileId = _profileId;
      if (ids.isEmpty) {
        throw const ProfileException('No hay movimientos seleccionados.');
      }

      final uniqueIds = ids.toSet().toList();
      final now = _now();
      final deletedRows = await db.transaction(() async {
        final rows =
            await (db.select(db.transactions)..where(
                  (t) =>
                      t.profileId.equals(profileId) &
                      t.id.isIn(uniqueIds) &
                      t.deletedAt.isNull(),
                ))
                .get();
        if (rows.isEmpty) {
          throw const ProfileException(
            'Los movimientos seleccionados ya no existen.',
          );
        }
        await (db.update(db.transactions)..where(
              (t) =>
                  t.profileId.equals(profileId) &
                  t.id.isIn(uniqueIds) &
                  t.deletedAt.isNull(),
            ))
            .write(
              TransactionsCompanion(
                deletedAt: Value(now),
                updatedAt: Value(now),
              ),
            );
        return rows;
      });

      final token = 'undo_${++_undoCounter}';
      _softDeletedBatches[token] = deletedRows;
      // Mantener acotada la caché temporal de deshacer.
      if (_softDeletedBatches.length > 10) {
        _softDeletedBatches.remove(_softDeletedBatches.keys.first);
      }
      return token;
    }, fallbackMessage: 'No se pudieron eliminar los movimientos.');
  }

  /// Restaura los movimientos eliminados asociados a [undoToken].
  Future<List<FinanceTransaction>> restoreDeletedTransactions(
    String undoToken,
  ) {
    return _guarded(() async {
      final profileId = _profileId;
      final rows = _softDeletedBatches.remove(undoToken);
      if (rows == null || rows.isEmpty) {
        return const [];
      }

      final restored = <Transaction>[];
      await db.transaction(() async {
        final validBanks =
            (await (db.selectOnly(db.banks)
                      ..addColumns([db.banks.id])
                      ..where(
                        db.banks.profileId.equals(profileId) &
                            db.banks.deletedAt.isNull(),
                      ))
                    .map((r) => r.read(db.banks.id)!)
                    .get())
                .toSet();
        final validCategories =
            (await (db.selectOnly(db.categories)
                      ..addColumns([db.categories.id])
                      ..where(
                        db.categories.profileId.equals(profileId) &
                            db.categories.deletedAt.isNull(),
                      ))
                    .map((r) => r.read(db.categories.id)!)
                    .get())
                .toSet();
        final validSchedules =
            (await (db.selectOnly(db.scheduledItems)
                      ..addColumns([db.scheduledItems.id])
                      ..where(
                        db.scheduledItems.profileId.equals(profileId) &
                            db.scheduledItems.deletedAt.isNull(),
                      ))
                    .map((r) => r.read(db.scheduledItems.id)!)
                    .get())
                .toSet();

        final now = _now();
        for (final row in rows) {
          if (row.profileId != profileId) continue;
          final bankId = (row.bankId != null && validBanks.contains(row.bankId))
              ? row.bankId
              : null;
          final categoryId =
              (row.categoryId != null &&
                  validCategories.contains(row.categoryId))
              ? row.categoryId
              : null;
          final schedId =
              (row.scheduledItemId != null &&
                  validSchedules.contains(row.scheduledItemId))
              ? row.scheduledItemId
              : null;

          final updated =
              await (db.update(db.transactions)..where(
                    (t) => t.id.equals(row.id) & t.profileId.equals(profileId),
                  ))
                  .writeReturning(
                    TransactionsCompanion(
                      bankId: Value(bankId),
                      categoryId: Value(categoryId),
                      scheduledItemId: Value(schedId),
                      periodKey: Value(schedId != null ? row.periodKey : null),
                      installmentNumber: Value(
                        schedId != null ? row.installmentNumber : null,
                      ),
                      deletedAt: const Value(null),
                      updatedAt: Value(now),
                    ),
                  );
          restored.addAll(updated);
        }
      });

      return Future.wait(restored.map(_decryptTransaction));
    }, fallbackMessage: 'No se pudieron restaurar los movimientos.');
  }

  void discardUndo(String undoToken) {
    _softDeletedBatches.remove(undoToken);
  }

  // ---------------------------------------------------------------------------
  // PRESUPUESTOS Y RESUMEN DE INICIO
  // ---------------------------------------------------------------------------

  Future<List<CategoryBudgetProgress>> monthlyBudgetProgress(
    int profileId,
    DateTime month,
  ) {
    return _guarded(() async {
      if (profileId != _profileId) {
        throw const ProfileException(
          'El perfil solicitado no coincide con la sesión activa.',
        );
      }

      final local = month.toLocal();
      final from = DateTime(local.year, local.month, 1);
      final to = DateTime(local.year, local.month + 1, 1);

      final categories = await listCategories();
      final budgeted = categories
          .where((c) => c.monthlyBudgetCents != null)
          .toList();
      if (budgeted.isEmpty) return const [];

      final banks = await listBanks(activeOnly: true);
      final defaultCurrency = banks.isNotEmpty ? banks.first.currency : 'USD';

      final expenses = await db.expenseByCategory(profileId, from, to);

      final parentById = <int, int?>{
        for (final c in categories) c.id: c.parentId,
      };
      // Acumula el gasto de subcategorías hacia sus categorías padre.
      final spentByCategoryAndCurrency = <int, Map<String, int>>{};
      for (final row in expenses) {
        int? cursor = row.categoryId;
        final visited = <int>{};
        while (cursor != null && visited.add(cursor)) {
          final byCurrency = spentByCategoryAndCurrency.putIfAbsent(
            cursor,
            () => {},
          );
          byCurrency[row.currency] =
              (byCurrency[row.currency] ?? 0) + row.total;
          cursor = parentById[cursor];
        }
      }

      final result = <CategoryBudgetProgress>[];
      for (final cat in budgeted) {
        final budget = cat.monthlyBudgetCents!;
        final byCurrency = spentByCategoryAndCurrency[cat.id];
        if (byCurrency == null || byCurrency.isEmpty) {
          result.add(
            CategoryBudgetProgress(
              category: cat,
              currency: defaultCurrency,
              spentCents: 0,
              budgetCents: budget,
            ),
          );
        } else {
          final sortedCurrencies = byCurrency.keys.toList()..sort();
          for (final currency in sortedCurrencies) {
            result.add(
              CategoryBudgetProgress(
                category: cat,
                currency: currency,
                spentCents: byCurrency[currency] ?? 0,
                budgetCents: budget,
              ),
            );
          }
        }
      }

      result.sort((a, b) {
        final cmp = b.rawProgress.compareTo(a.rawProgress);
        if (cmp != 0) return cmp;
        return a.category.name.toLowerCase().compareTo(
          b.category.name.toLowerCase(),
        );
      });
      return result;
    }, fallbackMessage: 'No se pudo calcular el progreso de presupuestos.');
  }

  // ---------------------------------------------------------------------------
  // ALERTAS INTELIGENTES
  // ---------------------------------------------------------------------------

  static const double _spendIncreaseThreshold = 1.2;

  /// Calcula las alertas inteligentes del perfil para el mes indicado,
  /// omitiendo las que ya fueron descartadas (registradas en `alert_log`).
  /// [now] permite fijar la fecha actual en pruebas.
  Future<List<SmartAlert>> computeSmartAlerts(
    int profileId,
    DateTime month, {
    DateTime? now,
  }) {
    return _guarded(() async {
      if (profileId != _profileId) {
        throw const ProfileException(
          'El perfil solicitado no coincide con la sesión activa.',
        );
      }

      final local = month.toLocal();
      final year = local.year;
      final monthNumber = local.month;
      final periodKey =
          '${year.toString().padLeft(4, '0')}-'
          '${monthNumber.toString().padLeft(2, '0')}';
      final from = DateTime(year, monthNumber, 1);
      final to = DateTime(year, monthNumber + 1, 1);
      final previousFrom = DateTime(year, monthNumber - 1, 1);
      final previousTo = from;

      final profile = await db.getProfileById(profileId);
      if (profile == null) {
        throw const ProfileException('El perfil ya no existe.');
      }

      final categories = await listCategories();
      final parentById = <int, int?>{
        for (final category in categories) category.id: category.parentId,
      };

      Future<Map<int, int>> spentByCategory(
        DateTime rangeFrom,
        DateTime rangeTo,
      ) async {
        final rows = await db.expenseByCategory(profileId, rangeFrom, rangeTo);
        final totals = <int, int>{};
        for (final row in rows) {
          int? cursor = row.categoryId;
          final visited = <int>{};
          while (cursor != null && visited.add(cursor)) {
            totals[cursor] = (totals[cursor] ?? 0) + row.total;
            cursor = parentById[cursor];
          }
        }
        return totals;
      }

      final currentSpent = await spentByCategory(from, to);
      final previousSpent = await spentByCategory(previousFrom, previousTo);

      final activeBanks = await listBanks(activeOnly: true);
      final defaultCurrency = activeBanks.isNotEmpty
          ? activeBanks.first.currency
          : 'USD';

      final alerts = <SmartAlert>[];

      // El aumento de gasto solo se muestra a partir del día 10 cuando se
      // evalúa el mes en curso. En meses ya cerrados no aplica la espera.
      final today = (now ?? DateTime.now()).toLocal();
      final isCurrentMonth = today.year == year && today.month == monthNumber;
      final canEvaluateSpendIncrease = !isCurrentMonth || today.day >= 10;

      if (canEvaluateSpendIncrease) {
        for (final category in categories) {
          if (category.direction != 'expense') continue;
          final previous = previousSpent[category.id] ?? 0;
          final current = currentSpent[category.id] ?? 0;
          if (previous <= 0) continue;
          if (current > previous * _spendIncreaseThreshold) {
            final percent = ((current / previous - 1) * 100).round();
            alerts.add(
              SmartAlert(
                alertKey: 'spend_increase:$periodKey:${category.id}',
                type: 'spend_increase',
                categoryId: category.id,
                currency: defaultCurrency,
                message: 'Gastas +$percent% en ${category.name} vs mes pasado',
              ),
            );
          }
        }
      }

      for (final category in categories) {
        if (category.direction != 'expense') continue;
        final budget = category.monthlyBudgetCents;
        if (budget == null) continue;
        final spent = currentSpent[category.id] ?? 0;
        if (spent > budget) {
          final excess = spent - budget;
          alerts.add(
            SmartAlert(
              alertKey: 'budget_exceeded:$periodKey:${category.id}',
              type: 'budget_exceeded',
              categoryId: category.id,
              currency: defaultCurrency,
              message:
                  'Superaste el presupuesto de ${category.name} en '
                  '${MoneyFormatter.formatCents(excess, currency: defaultCurrency)}',
            ),
          );
        }
      }

      final antBudget = profile.monthlyAntBudgetCents;
      if (antBudget != null) {
        final summary = await antBudgetSummary(local);
        if (!summary.hasMissingRate && summary.spentCents > antBudget) {
          final excess = summary.spentCents - antBudget;
          final currency = summary.currency;
          alerts.add(
            SmartAlert(
              alertKey: 'ant_budget_exceeded:$periodKey',
              type: 'ant_budget_exceeded',
              currency: currency,
              message:
                  'Gastos hormiga pasaron el tope en '
                  '${MoneyFormatter.formatCents(excess, currency: currency)}',
            ),
          );
        }
      }

      if (alerts.isEmpty) return alerts;

      final shownRows = await (db.select(
        db.alertLog,
      )..where((a) => a.profileId.equals(profileId))).get();
      final shownKeys = {for (final row in shownRows) row.alertKey};
      return alerts
          .where((alert) => !shownKeys.contains(alert.alertKey))
          .toList(growable: false);
    }, fallbackMessage: 'No se pudieron calcular las alertas.');
  }

  /// Registra que una alerta ya fue mostrada/descartada para el perfil.
  Future<void> markAlertShown(int profileId, String alertKey) {
    return _guarded(() async {
      if (profileId != _profileId) {
        throw const ProfileException(
          'El perfil solicitado no coincide con la sesión activa.',
        );
      }
      final key = alertKey.trim();
      if (key.isEmpty) {
        throw const ProfileException('La alerta no es válida.');
      }
      await db
          .into(db.alertLog)
          .insert(
            AlertLogCompanion.insert(profileId: profileId, alertKey: key),
            mode: InsertMode.insertOrIgnore,
          );
    }, fallbackMessage: 'No se pudo registrar la alerta.');
  }

  Future<void> setSmartAlertsEnabled(bool enabled) {
    return _guarded(() async {
      final profileId = _profileId;
      await db.updateProfileSmartAlertsEnabled(profileId, enabled);
    }, fallbackMessage: 'No se pudo actualizar la preferencia de alertas.');
  }

  Future<HomeDashboardSummary> getHomeSummary(DateTime month) {
    return _guarded(() async {
      final profileId = _profileId;
      final local = month.toLocal();
      final from = DateTime(local.year, local.month, 1);
      final to = DateTime(local.year, local.month + 1, 1);
      final periodKey =
          '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}';

      final bankRows =
          await (db.select(db.banks)..where(
                (b) => b.profileId.equals(profileId) & b.deletedAt.isNull(),
              ))
              .get();
      final bankCurrency = <int, String>{
        for (final b in bankRows) b.id: b.currency,
      };
      final activeCurrencies = <String>{
        for (final b in bankRows)
          if (b.isActive) b.currency,
      };

      // Movimientos reales del mes agrupados por moneda y dirección.
      final currencyExpr = coalesce<String>([
        db.banks.currency,
        const Constant('USD'),
      ]);
      final sumExpr = db.transactions.amountCents.sum();
      final monthlyQuery =
          db.selectOnly(db.transactions).join([
              leftOuterJoin(
                db.banks,
                db.banks.id.equalsExp(db.transactions.bankId),
                useColumns: false,
              ),
            ])
            ..addColumns([currencyExpr, db.transactions.direction, sumExpr])
            ..where(
              db.transactions.profileId.equals(profileId) &
                  db.transactions.deletedAt.isNull() &
                  db.transactions.date.isBiggerOrEqualValue(from) &
                  db.transactions.date.isSmallerThanValue(to),
            )
            ..groupBy([currencyExpr, db.transactions.direction]);

      final actualIncomeByCurrency = <String, int>{};
      final actualExpenseByCurrency = <String, int>{};
      for (final row in await monthlyQuery.get()) {
        final curr = row.read(currencyExpr) ?? 'USD';
        final dir = row.read(db.transactions.direction);
        final total = row.read(sumExpr) ?? 0;
        if (dir == 'income') {
          actualIncomeByCurrency[curr] =
              (actualIncomeByCurrency[curr] ?? 0) + total;
        } else if (dir == 'expense') {
          actualExpenseByCurrency[curr] =
              (actualExpenseByCurrency[curr] ?? 0) + total;
        }
      }

      // Programaciones pendientes del mes (respetando intervalMonths).
      final pendingIncomeRows = await db.pendingIncomes(profileId, periodKey);
      final pendingExpenseRows = await db.pendingFixedExpenses(
        profileId,
        periodKey,
      );

      final pendingIncomeByCurrency = <String, int>{};
      for (final item in pendingIncomeRows) {
        if (!_matchesInterval(item, local)) continue;
        final curr =
            (item.bankId != null ? bankCurrency[item.bankId!] : null) ?? 'USD';
        pendingIncomeByCurrency[curr] =
            (pendingIncomeByCurrency[curr] ?? 0) + item.amountCents;
      }

      final pendingFixedByCurrency = <String, int>{};
      final pendingFixedItems = <PendingScheduledItem>[];
      for (final item in pendingExpenseRows) {
        if (!_matchesInterval(item, local)) continue;
        final curr =
            (item.bankId != null ? bankCurrency[item.bankId!] : null) ?? 'USD';
        pendingFixedByCurrency[curr] =
            (pendingFixedByCurrency[curr] ?? 0) + item.amountCents;
        final pendingName = await _decryptTextSafe(
          item.encryptedName,
          field: 'scheduled_item.encryptedName',
          uuid: item.uuid,
        );
        pendingFixedItems.add(
          PendingScheduledItem(
            id: item.id,
            profileId: item.profileId,
            kind: item.kind,
            bankId: item.bankId,
            categoryId: item.categoryId,
            name: pendingName.text,
            amountCents: item.amountCents,
            dayOfMonth: item.dayOfMonth,
            intervalMonths: item.intervalMonths,
            currency: curr,
            decryptionFailed: pendingName.failed,
          ),
        );
      }

      // Saldo total en cuentas por moneda.
      final balances = await db.balancesByBank(profileId);
      final accountBalanceByCurrency = <String, int>{};
      for (final bal in balances) {
        final curr = bankCurrency[bal.bankId] ?? 'USD';
        accountBalanceByCurrency[curr] =
            (accountBalanceByCurrency[curr] ?? 0) + bal.balance;
      }

      final allCurrencies = <String>{
        ...activeCurrencies,
        ...actualIncomeByCurrency.keys,
        ...actualExpenseByCurrency.keys,
        ...pendingIncomeByCurrency.keys,
        ...pendingFixedByCurrency.keys,
        ...accountBalanceByCurrency.keys,
      };
      if (allCurrencies.isEmpty) {
        allCurrencies.add('USD');
      }

      final sortedCurrencies = allCurrencies.toList()
        ..sort((a, b) {
          if (a == 'USD') return -1;
          if (b == 'USD') return 1;
          return a.compareTo(b);
        });

      final summaries = sortedCurrencies.map((curr) {
        final expectedIncome =
            (actualIncomeByCurrency[curr] ?? 0) +
            (pendingIncomeByCurrency[curr] ?? 0);
        final expectedFixed = pendingFixedByCurrency[curr] ?? 0;
        final actualExpense = actualExpenseByCurrency[curr] ?? 0;
        final remaining = expectedIncome - expectedFixed - actualExpense;
        return CurrencyBalanceSummary(
          currency: curr,
          expectedIncomeCents: expectedIncome,
          expectedFixedExpenseCents: expectedFixed,
          actualExpenseCents: actualExpense,
          remainingCents: remaining,
          accountsBalanceCents: accountBalanceByCurrency[curr] ?? 0,
        );
      }).toList();

      final budgets = await monthlyBudgetProgress(profileId, local);
      final recent = await listTransactions(limit: 5);

      return HomeDashboardSummary(
        month: DateTime(local.year, local.month, 1),
        periodKey: periodKey,
        currencySummaries: summaries,
        pendingFixedExpenses: pendingFixedItems,
        budgetProgress: budgets,
        recentTransactions: recent,
      );
    }, fallbackMessage: 'No se pudo cargar el resumen de inicio.');
  }

  bool _matchesInterval(ScheduledItem item, DateTime targetMonth) {
    final interval = max(1, item.intervalMonths);
    if (interval == 1 || item.startDate == null) return true;
    final start = item.startDate!.toLocal();
    final diffMonths =
        (targetMonth.year - start.year) * 12 +
        (targetMonth.month - start.month);
    return diffMonths >= 0 && diffMonths % interval == 0;
  }

  Future<void> markFixedExpensePaid(
    PendingScheduledItem pending, {
    DateTime? paidDate,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final item =
          await (db.select(db.scheduledItems)..where(
                (s) =>
                    s.id.equals(pending.id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (item == null) {
        throw const ProfileException('El gasto fijo seleccionado no existe.');
      }
      final date = (paidDate ?? DateTime.now()).toLocal();
      final periodKey =
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';

      await db.markFixedExpensePaid(
        item: item,
        paidDate: date,
        periodKey: periodKey,
      );
    }, fallbackMessage: 'No se pudo registrar el pago del gasto fijo.');
  }

  // ---------------------------------------------------------------------------
  // REPORTES DE GRÁFICAS Y PROYECCIONES (FASE 4D)
  // ---------------------------------------------------------------------------

  Future<List<({int? categoryId, String categoryName, int totalCents})>>
  expensesByCategory(DateTime from, DateTime to) {
    return _expensesByCategoryRange(from, to, antOnly: false);
  }

  Future<List<({int? categoryId, String categoryName, int totalCents})>>
  antExpensesByCategory(DateTime from, DateTime to) {
    return _expensesByCategoryRange(from, to, antOnly: true);
  }

  Future<List<({int? categoryId, String categoryName, int totalCents})>>
  _expensesByCategoryRange(
    DateTime from,
    DateTime to, {
    required bool antOnly,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final localFrom = from.toLocal();
      final localTo = to.toLocal();
      if (!localTo.isAfter(localFrom)) {
        throw const ProfileException(
          'El rango de fechas debe tener un inicio anterior al fin.',
        );
      }

      final sumExpr = db.transactions.amountCents.sum();
      Expression<bool> condition =
          db.transactions.profileId.equals(profileId) &
          db.transactions.deletedAt.isNull() &
          db.transactions.direction.equals('expense') &
          db.transactions.date.isBiggerOrEqualValue(localFrom) &
          db.transactions.date.isSmallerThanValue(localTo);
      if (antOnly) {
        condition = condition & db.transactions.isAntExpense.equals(true);
      }

      final rows =
          await (db.selectOnly(db.transactions)
                ..addColumns([db.transactions.categoryId, sumExpr])
                ..where(condition)
                ..groupBy([db.transactions.categoryId])
                ..orderBy([
                  OrderingTerm.desc(sumExpr),
                  OrderingTerm.asc(db.transactions.categoryId),
                ]))
              .get();
      if (rows.isEmpty) return const [];

      final categoryIds = <int>{
        for (final row in rows)
          if (row.read(db.transactions.categoryId) != null)
            row.read(db.transactions.categoryId)!,
      };
      final namesById = <int, String>{};
      if (categoryIds.isNotEmpty) {
        final categoryRows =
            await (db.select(db.categories)..where(
                  (c) =>
                      c.profileId.equals(profileId) &
                      c.id.isIn(categoryIds) &
                      c.deletedAt.isNull(),
                ))
                .get();
        for (final category in categoryRows) {
          final name = await _decryptTextSafe(
            category.encryptedName,
            field: 'category.encryptedName',
            uuid: category.uuid,
          );
          namesById[category.id] = name.text;
        }
      }

      return rows
          .map((row) {
            final categoryId = row.read(db.transactions.categoryId);
            return (
              categoryId: categoryId,
              categoryName: categoryId == null
                  ? 'Sin categoría'
                  : (namesById[categoryId] ?? 'Sin categoría'),
              totalCents: row.read(sumExpr) ?? 0,
            );
          })
          .toList(growable: false);
    }, fallbackMessage: 'No se pudieron calcular los gastos por categoría.');
  }

  Future<List<({String monthKey, int incomeCents, int expenseCents})>>
  incomeExpenseByMonth({int months = 6, DateTime? now}) {
    return _guarded(
      () async {
        if (months <= 0) {
          throw const ProfileException(
            'La cantidad de meses debe ser mayor que cero.',
          );
        }
        final profileId = _profileId;
        final today = (now ?? DateTime.now()).toLocal();

        final keys = <String>[];
        final incomeByMonth = <String, int>{};
        final expenseByMonth = <String, int>{};
        for (var offset = months - 1; offset >= 0; offset--) {
          final monthDate = DateTime(today.year, today.month - offset, 1);
          final key = _periodKeyFor(monthDate);
          keys.add(key);
          incomeByMonth[key] = 0;
          expenseByMonth[key] = 0;
        }

        final from = DateTime(today.year, today.month - (months - 1), 1);
        final to = DateTime(today.year, today.month + 1, 1);
        final keySet = keys.toSet();

        final rows =
            await (db.select(db.transactions)..where(
                  (t) =>
                      t.profileId.equals(profileId) &
                      t.deletedAt.isNull() &
                      (t.direction.equals('income') |
                          t.direction.equals('expense')) &
                      ((t.date.isBiggerOrEqualValue(from) &
                              t.date.isSmallerThanValue(to)) |
                          t.periodKey.isIn(keySet)),
                ))
                .get();

        for (final row in rows) {
          final rawKey = row.periodKey;
          final key = rawKey != null && _periodKeyPattern.hasMatch(rawKey)
              ? rawKey
              : _periodKeyFor(row.date);
          if (!incomeByMonth.containsKey(key)) continue;
          if (row.direction == 'income') {
            incomeByMonth[key] = incomeByMonth[key]! + row.amountCents;
          } else {
            expenseByMonth[key] = expenseByMonth[key]! + row.amountCents;
          }
        }

        return [
          for (final key in keys)
            (
              monthKey: key,
              incomeCents: incomeByMonth[key] ?? 0,
              expenseCents: expenseByMonth[key] ?? 0,
            ),
        ];
      },
      fallbackMessage:
          'No se pudieron calcular los ingresos y gastos mensuales.',
    );
  }

  Future<({int fixedCents, int variableCents, int antCents})>
  fixedVsVariableByMonth(DateTime month) {
    return _guarded(() async {
      final profileId = _profileId;
      final local = month.toLocal();
      final from = DateTime(local.year, local.month, 1);
      final to = DateTime(local.year, local.month + 1, 1);

      // 1) Gastos fijos: egresos vinculados a una programación fixed_expense.
      final fixedSum = db.transactions.amountCents.sum();
      final fixedRow =
          await (db.selectOnly(db.transactions).join([
                  innerJoin(
                    db.scheduledItems,
                    db.scheduledItems.id.equalsExp(
                      db.transactions.scheduledItemId,
                    ),
                    useColumns: false,
                  ),
                ])
                ..addColumns([fixedSum])
                ..where(
                  db.transactions.profileId.equals(profileId) &
                      db.transactions.deletedAt.isNull() &
                      db.transactions.direction.equals('expense') &
                      db.transactions.date.isBiggerOrEqualValue(from) &
                      db.transactions.date.isSmallerThanValue(to) &
                      db.scheduledItems.profileId.equals(profileId) &
                      db.scheduledItems.deletedAt.isNull() &
                      db.scheduledItems.kind.equals('fixed_expense'),
                ))
              .getSingleOrNull();
      final fixedCents = fixedRow?.read(fixedSum) ?? 0;

      // 2) Gastos hormiga que no cuentan también como fijos.
      final fixedScheduleIds =
          await (db.selectOnly(db.scheduledItems)
                ..addColumns([db.scheduledItems.id])
                ..where(
                  db.scheduledItems.profileId.equals(profileId) &
                      db.scheduledItems.deletedAt.isNull() &
                      db.scheduledItems.kind.equals('fixed_expense'),
                ))
              .map((row) => row.read(db.scheduledItems.id)!)
              .get();
      Expression<bool> antCondition =
          db.transactions.profileId.equals(profileId) &
          db.transactions.deletedAt.isNull() &
          db.transactions.direction.equals('expense') &
          db.transactions.isAntExpense.equals(true) &
          db.transactions.date.isBiggerOrEqualValue(from) &
          db.transactions.date.isSmallerThanValue(to);
      if (fixedScheduleIds.isNotEmpty) {
        antCondition =
            antCondition &
            (db.transactions.scheduledItemId.isNull() |
                db.transactions.scheduledItemId.isNotIn(fixedScheduleIds));
      }
      final antSum = db.transactions.amountCents.sum();
      final antRow =
          await (db.selectOnly(db.transactions)
                ..addColumns([antSum])
                ..where(antCondition))
              .getSingleOrNull();
      final antCents = antRow?.read(antSum) ?? 0;

      // 3) Variables: el resto de los egresos del mes.
      final total = await _sumMonthExpenses(profileId, from, to);
      final variableCents = max(0, total - fixedCents - antCents);
      return (
        fixedCents: fixedCents,
        variableCents: variableCents,
        antCents: antCents,
      );
    }, fallbackMessage: 'No se pudo clasificar el gasto del mes.');
  }

  Future<({int currentCents, int previousCents, double? percentChange})>
  monthComparison(DateTime month) {
    return _guarded(() async {
      final profileId = _profileId;
      final local = month.toLocal();
      final currentFrom = DateTime(local.year, local.month, 1);
      final currentTo = DateTime(local.year, local.month + 1, 1);
      final previousFrom = DateTime(local.year, local.month - 1, 1);
      final previousTo = currentFrom;

      final currentCents = await _sumMonthExpenses(
        profileId,
        currentFrom,
        currentTo,
      );
      final previousCents = await _sumMonthExpenses(
        profileId,
        previousFrom,
        previousTo,
      );
      final percentChange = previousCents == 0
          ? null
          : (currentCents - previousCents) / previousCents * 100.0;
      return (
        currentCents: currentCents,
        previousCents: previousCents,
        percentChange: percentChange,
      );
    }, fallbackMessage: 'No se pudo comparar el gasto mensual.');
  }

  Future<
    ({
      int spentSoFarCents,
      int projectedCents,
      int daysElapsed,
      int daysInMonth,
    })
  >
  projectionEndOfMonth(DateTime month, {DateTime? now}) {
    return _guarded(() async {
      final profileId = _profileId;
      final local = month.toLocal();
      final year = local.year;
      final monthNumber = local.month;
      final monthStart = DateTime(year, monthNumber, 1);
      final nextMonthStart = DateTime(year, monthNumber + 1, 1);
      final daysInMonth = DateTime(year, monthNumber + 1, 0).day;
      final today = (now ?? DateTime.now()).toLocal();
      final monthIndex = year * 12 + monthNumber;
      final currentIndex = today.year * 12 + today.month;

      if (monthIndex > currentIndex) {
        return (
          spentSoFarCents: 0,
          projectedCents: 0,
          daysElapsed: 0,
          daysInMonth: daysInMonth,
        );
      }

      final int daysElapsed;
      final DateTime rangeEnd;
      if (monthIndex == currentIndex) {
        daysElapsed = today.day;
        rangeEnd = DateTime(today.year, today.month, today.day + 1);
      } else {
        daysElapsed = daysInMonth;
        rangeEnd = nextMonthStart;
      }

      final spentSoFarCents = await _sumMonthExpenses(
        profileId,
        monthStart,
        rangeEnd,
      );
      final projectedCents = daysElapsed == 0
          ? 0
          : (spentSoFarCents / daysElapsed * daysInMonth).round();
      return (
        spentSoFarCents: spentSoFarCents,
        projectedCents: projectedCents,
        daysElapsed: daysElapsed,
        daysInMonth: daysInMonth,
      );
    }, fallbackMessage: 'No se pudo calcular la proyección del mes.');
  }

  Future<int> _sumMonthExpenses(
    int profileId,
    DateTime from,
    DateTime to,
  ) async {
    final sumExpr = db.transactions.amountCents.sum();
    final row =
        await (db.selectOnly(db.transactions)
              ..addColumns([sumExpr])
              ..where(
                db.transactions.profileId.equals(profileId) &
                    db.transactions.deletedAt.isNull() &
                    db.transactions.direction.equals('expense') &
                    db.transactions.date.isBiggerOrEqualValue(from) &
                    db.transactions.date.isSmallerThanValue(to),
              ))
            .getSingleOrNull();
    return row?.read(sumExpr) ?? 0;
  }

  Future<void> _ensureBankValid(int? bankId, int profileId) async {
    if (bankId == null) return;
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
        'La cuenta seleccionada no pertenece a este perfil.',
      );
    }
  }

  Future<void> _ensureCategoryValid(
    int? categoryId,
    int profileId,
    String direction,
  ) async {
    if (categoryId == null) return;
    final cat =
        await (db.select(db.categories)..where(
              (c) =>
                  c.id.equals(categoryId) &
                  c.profileId.equals(profileId) &
                  c.direction.equals(direction) &
                  c.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (cat == null) {
      throw const ProfileException(
        'La categoría seleccionada no corresponde al movimiento.',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // ALMACÉN: PRODUCTOS
  // ---------------------------------------------------------------------------

  String? _cleanOptionalText(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  String _normalizeProductUnit(String unit) {
    final value = unit.trim().toLowerCase();
    switch (value) {
      case 'unit':
      case 'unidad':
      case 'u':
        return 'unit';
      case 'kg':
      case 'kilogramo':
        return 'kg';
      case 'l':
      case 'liter':
      case 'litro':
      case 'litros':
        return 'l';
      case 'box':
      case 'caja':
      case 'cajas':
        return 'box';
      default:
        throw const ProfileException('La unidad del producto no es válida.');
    }
  }

  Future<void> _ensureProductCategoryValid(
    int? categoryId,
    int profileId,
  ) async {
    if (categoryId == null) return;
    final category =
        await (db.select(db.categories)..where(
              (c) =>
                  c.id.equals(categoryId) &
                  c.profileId.equals(profileId) &
                  c.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (category == null) {
      throw const ProfileException('La categoría seleccionada no existe.');
    }
  }

  /// Stock actual por producto del perfil. Una sola consulta a los movimientos
  /// no eliminados; se suma en Dart (in = +quantity, out = -quantity).
  Future<Map<int, int>> _stocksByProduct(int profileId) async {
    final rows =
        await (db.select(db.inventoryMovements)..where(
              (m) => m.profileId.equals(profileId) & m.deletedAt.isNull(),
            ))
            .get();
    final stocks = <int, int>{};
    for (final row in rows) {
      final delta = row.type == 'in'
          ? row.quantity
          : (row.type == 'out' ? -row.quantity : 0);
      stocks[row.productId] = (stocks[row.productId] ?? 0) + delta;
    }
    return stocks;
  }

  Future<int> _stockForProduct(int profileId, int productId) async {
    final rows =
        await (db.select(db.inventoryMovements)..where(
              (m) =>
                  m.profileId.equals(profileId) &
                  m.productId.equals(productId) &
                  m.deletedAt.isNull(),
            ))
            .get();
    var stock = 0;
    for (final row in rows) {
      if (row.type == 'in') {
        stock += row.quantity;
      } else if (row.type == 'out') {
        stock -= row.quantity;
      }
    }
    return stock;
  }

  Future<List<ProductView>> _buildProductViews(
    int profileId,
    List<Product> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final stocks = await _stocksByProduct(profileId);

    final categoryRows = await (db.select(
      db.categories,
    )..where((c) => c.profileId.equals(profileId))).get();
    final categoryNames = <int, String>{};
    final failedCategoryIds = <int>{};
    for (final category in categoryRows) {
      final decoded = await _decryptTextSafe(
        category.encryptedName,
        field: 'category.encryptedName',
        uuid: category.uuid,
      );
      categoryNames[category.id] = decoded.text;
      if (decoded.failed) failedCategoryIds.add(category.id);
    }

    final views = <ProductView>[];
    for (final row in rows) {
      final description = await _decryptNullableSafe(
        row.encryptedDescription,
        field: 'product.encryptedDescription',
        uuid: row.uuid,
      );
      final name = await _decryptTextSafe(
        row.encryptedName,
        field: 'product.encryptedName',
        uuid: row.uuid,
      );
      views.add(
        ProductView(
          id: row.id,
          uuid: row.uuid,
          name: name.text,
          description: description.text,
          sku: row.sku,
          barcode: row.barcode,
          categoryId: row.categoryId,
          categoryName: row.categoryId == null
              ? null
              : categoryNames[row.categoryId],
          costCents: row.costCents,
          priceCents: row.priceCents,
          minStock: row.minStock,
          unit: row.unit,
          isActive: row.isActive,
          currentStock: stocks[row.id] ?? 0,
          decryptionFailed:
              name.failed ||
              description.failed ||
              (row.categoryId != null &&
                  failedCategoryIds.contains(row.categoryId)),
        ),
      );
    }
    views.sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (byName != 0) return byName;
      final exact = a.name.compareTo(b.name);
      if (exact != 0) return exact;
      return a.id.compareTo(b.id);
    });
    return views;
  }

  Future<List<ProductView>> _listProductsInternal(
    int profileId, {
    required bool includeInactive,
  }) async {
    final query = db.select(db.products)
      ..where((p) {
        Expression<bool> expr =
            p.profileId.equals(profileId) & p.deletedAt.isNull();
        if (!includeInactive) {
          expr = expr & p.isActive.equals(true);
        }
        return expr;
      });
    final rows = await query.get();
    return _buildProductViews(profileId, rows);
  }

  /// Lista una página de productos del perfil. Excluye soft-deleted; por
  /// defecto también los inactivos. El orden SQL es estable por `id DESC` y
  /// cada página se ordena por nombre descifrado ASC.
  Future<({List<ProductView> items, bool hasMore})> listProducts({
    bool includeInactive = false,
    int limit = 50,
    int offset = 0,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validatePageArgs(limit, offset);
      final query = db.select(db.products)
        ..where((p) {
          Expression<bool> expr =
              p.profileId.equals(profileId) & p.deletedAt.isNull();
          if (!includeInactive) {
            expr = expr & p.isActive.equals(true);
          }
          return expr;
        })
        ..orderBy([(p) => OrderingTerm.desc(p.id)])
        ..limit(limit + 1, offset: offset);
      final rows = await query.get();
      final hasMore = rows.length > limit;
      final pageRows = hasMore
          ? rows.take(limit).toList(growable: false)
          : rows;
      final views = await _buildProductViews(profileId, pageRows);
      return (items: views, hasMore: hasMore);
    }, fallbackMessage: 'No se pudieron cargar los productos.');
  }

  Future<ProductView?> getProduct(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final row =
          await (db.select(db.products)..where(
                (p) =>
                    p.id.equals(id) &
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) return null;
      final views = await _buildProductViews(profileId, [row]);
      return views.isEmpty ? null : views.single;
    }, fallbackMessage: 'No se pudo cargar el producto.');
  }

  Future<int> createProduct({
    required String name,
    String? description,
    String? sku,
    String? barcode,
    int? categoryId,
    int costCents = 0,
    int priceCents = 0,
    int minStock = 0,
    String unit = 'unit',
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final trimmedName = name.trim();
      if (trimmedName.isEmpty) {
        throw const ProfileException('Ingresa un nombre para el producto.');
      }
      if (costCents < 0) {
        throw const ProfileException('El costo no puede ser negativo.');
      }
      if (priceCents < 0) {
        throw const ProfileException('El precio no puede ser negativo.');
      }
      if (minStock < 0) {
        throw const ProfileException('El stock mínimo no puede ser negativo.');
      }
      final normalizedUnit = _normalizeProductUnit(unit);
      await _ensureProductCategoryValid(categoryId, profileId);

      final encryptedName = await session.encryptString(trimmedName);
      final encryptedDescription = await _encryptNullable(description);
      final now = _now();
      return db
          .into(db.products)
          .insert(
            ProductsCompanion.insert(
              profileId: profileId,
              uuid: _generateUuid(),
              encryptedName: encryptedName,
              encryptedDescription: Value(encryptedDescription),
              sku: Value(_cleanOptionalText(sku)),
              barcode: Value(_cleanOptionalText(barcode)),
              categoryId: Value(categoryId),
              costCents: Value(costCents),
              priceCents: Value(priceCents),
              minStock: Value(minStock),
              unit: Value(normalizedUnit),
              isActive: const Value(true),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo crear el producto.');
  }

  Future<void> updateProduct(
    int id, {
    String? name,
    String? description,
    bool clearDescription = false,
    String? sku,
    bool clearSku = false,
    String? barcode,
    bool clearBarcode = false,
    int? categoryId,
    bool clearCategoryId = false,
    int? costCents,
    int? priceCents,
    int? minStock,
    String? unit,
    bool? isActive,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.products)..where(
                (p) =>
                    p.id.equals(id) &
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El producto seleccionado no existe.');
      }

      var nextEncryptedName = existing.encryptedName;
      if (name != null) {
        final trimmed = name.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException(
            'El nombre del producto no puede estar vacío.',
          );
        }
        nextEncryptedName = await session.encryptString(trimmed);
      }

      final Uint8List? nextEncryptedDescription;
      if (clearDescription) {
        nextEncryptedDescription = null;
      } else if (description != null) {
        nextEncryptedDescription = await _encryptNullable(description);
      } else {
        nextEncryptedDescription = existing.encryptedDescription;
      }

      final nextSku = clearSku
          ? null
          : (sku != null ? _cleanOptionalText(sku) : existing.sku);
      final nextBarcode = clearBarcode
          ? null
          : (barcode != null ? _cleanOptionalText(barcode) : existing.barcode);

      final nextCategoryId = clearCategoryId
          ? null
          : (categoryId ?? existing.categoryId);
      await _ensureProductCategoryValid(nextCategoryId, profileId);

      if (costCents != null && costCents < 0) {
        throw const ProfileException('El costo no puede ser negativo.');
      }
      if (priceCents != null && priceCents < 0) {
        throw const ProfileException('El precio no puede ser negativo.');
      }
      if (minStock != null && minStock < 0) {
        throw const ProfileException('El stock mínimo no puede ser negativo.');
      }
      final nextUnit = unit == null
          ? existing.unit
          : _normalizeProductUnit(unit);

      await (db.update(db.products)..where(
            (p) =>
                p.id.equals(id) &
                p.profileId.equals(profileId) &
                p.deletedAt.isNull(),
          ))
          .write(
            ProductsCompanion(
              encryptedName: Value(nextEncryptedName),
              encryptedDescription: Value(nextEncryptedDescription),
              sku: Value(nextSku),
              barcode: Value(nextBarcode),
              categoryId: Value(nextCategoryId),
              costCents: Value(costCents ?? existing.costCents),
              priceCents: Value(priceCents ?? existing.priceCents),
              minStock: Value(minStock ?? existing.minStock),
              unit: Value(nextUnit),
              isActive: Value(isActive ?? existing.isActive),
              updatedAt: Value(_now()),
            ),
          );
    }, fallbackMessage: 'No se pudo actualizar el producto.');
  }

  /// Soft-delete del producto. Los movimientos de inventario no se borran:
  /// conservan su `productId` para reportes históricos.
  Future<void> deleteProduct(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.products)..where(
                (p) =>
                    p.id.equals(id) &
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El producto seleccionado no existe.');
      }
      final now = _now();
      await (db.update(
        db.products,
      )..where((p) => p.id.equals(id) & p.profileId.equals(profileId))).write(
        ProductsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    }, fallbackMessage: 'No se pudo eliminar el producto.');
  }

  Future<void> setProductActive(int id, bool active) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.products)..where(
                (p) =>
                    p.id.equals(id) &
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El producto seleccionado no existe.');
      }
      await (db.update(
        db.products,
      )..where((p) => p.id.equals(id) & p.profileId.equals(profileId))).write(
        ProductsCompanion(isActive: Value(active), updatedAt: Value(_now())),
      );
    }, fallbackMessage: 'No se pudo actualizar el estado del producto.');
  }

  /// Productos activos con `minStock > 0` y stock actual `<= minStock`.
  Future<List<ProductView>> lowStockProducts() {
    return _guarded(() async {
      final profileId = _profileId;
      final products = await _listProductsInternal(
        profileId,
        includeInactive: false,
      );
      return products
          .where((p) => p.minStock > 0 && p.currentStock <= p.minStock)
          .toList(growable: false);
    }, fallbackMessage: 'No se pudieron cargar los productos con bajo stock.');
  }

  // ---------------------------------------------------------------------------
  // ALMACÉN: MOVIMIENTOS DE INVENTARIO
  // ---------------------------------------------------------------------------

  /// Lista movimientos no eliminados ordenados por fecha DESC.
  ///
  /// Sin filtros aplica un límite por defecto de 200; con filtros devuelve
  /// todos los resultados. `[from, to)` es un rango semiabierto sobre `date`.
  /// Pasar `limit <= 0` desactiva el límite (usado por "Ver todo").
  Future<List<MovementView>> listMovements({
    int? productId,
    DateTime? from,
    DateTime? to,
    int? limit,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final fromLocal = from?.toLocal();
      final toLocal = to?.toLocal();
      final query = db.select(db.inventoryMovements)
        ..where((m) {
          Expression<bool> expr =
              m.profileId.equals(profileId) & m.deletedAt.isNull();
          if (productId != null) {
            expr = expr & m.productId.equals(productId);
          }
          if (fromLocal != null) {
            expr = expr & m.date.isBiggerOrEqualValue(fromLocal);
          }
          if (toLocal != null) {
            expr = expr & m.date.isSmallerThanValue(toLocal);
          }
          return expr;
        })
        ..orderBy([
          (m) => OrderingTerm.desc(m.date),
          (m) => OrderingTerm.desc(m.id),
        ]);

      final hasFilters =
          productId != null || fromLocal != null || toLocal != null;
      final effectiveLimit = limit ?? (hasFilters ? null : 200);
      if (effectiveLimit != null && effectiveLimit > 0) {
        query.limit(effectiveLimit);
      }

      final rows = await query.get();
      if (rows.isEmpty) return const <MovementView>[];

      final productIds = rows.map((r) => r.productId).toSet();
      final productRows =
          await (db.select(db.products)..where(
                (p) => p.profileId.equals(profileId) & p.id.isIn(productIds),
              ))
              .get();
      final productNames = <int, String>{};
      final failedProductIds = <int>{};
      for (final product in productRows) {
        final decoded = await _decryptTextSafe(
          product.encryptedName,
          field: 'product.encryptedName',
          uuid: product.uuid,
        );
        productNames[product.id] = decoded.text;
        if (decoded.failed) failedProductIds.add(product.id);
      }

      final movements = <MovementView>[];
      for (final row in rows) {
        final note = await _decryptNullableSafe(
          row.encryptedNote,
          field: 'inventory_movement.encryptedNote',
          uuid: row.uuid,
        );
        movements.add(
          MovementView(
            id: row.id,
            uuid: row.uuid,
            productId: row.productId,
            productName:
                productNames[row.productId] ?? 'Producto no disponible',
            type: row.type,
            quantity: row.quantity,
            unitCostCents: row.unitCostCents,
            date: row.date,
            referenceType: row.referenceType,
            referenceId: row.referenceId,
            note: note.text,
            decryptionFailed:
                note.failed || failedProductIds.contains(row.productId),
          ),
        );
      }
      return movements;
    }, fallbackMessage: 'No se pudieron cargar los movimientos de inventario.');
  }

  /// Registra un movimiento de inventario.
  ///
  /// `type` debe ser `in`, `out` o `adjust`. Para `adjust`, [quantity] es el
  /// delta con signo: si es positivo se guarda como `in`; si es negativo se
  /// guarda como `out` con la cantidad absoluta. Las salidas verifican stock
  /// suficiente y lanzan `ProfileException('Stock insuficiente: hay X, ...')`.
  Future<int> addMovement({
    required int productId,
    required String type,
    required int quantity,
    int? unitCostCents,
    DateTime? date,
    String? referenceType,
    int? referenceId,
    String? note,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      if (type != 'in' && type != 'out' && type != 'adjust') {
        throw const ProfileException(
          'El tipo de movimiento debe ser entrada, salida o ajuste.',
        );
      }
      if (unitCostCents != null && unitCostCents < 0) {
        throw const ProfileException(
          'El costo unitario no puede ser negativo.',
        );
      }

      final product =
          await (db.select(db.products)..where(
                (p) =>
                    p.id.equals(productId) &
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (product == null) {
        throw const ProfileException('El producto seleccionado no existe.');
      }

      String storedType;
      int storedQuantity;
      if (type == 'adjust') {
        if (quantity == 0) {
          throw const ProfileException('El ajuste de stock no puede ser cero.');
        }
        if (quantity > 0) {
          storedType = 'in';
          storedQuantity = quantity;
        } else {
          storedType = 'out';
          storedQuantity = -quantity;
        }
      } else {
        if (quantity <= 0) {
          throw const ProfileException('La cantidad debe ser mayor que cero.');
        }
        storedType = type;
        storedQuantity = quantity;
      }

      final now = _now();
      final movementDate = (date ?? now).toLocal();
      final encryptedNote = await _encryptNullable(note);

      // Transacción inmediata (BEGIN IMMEDIATE): la validación de stock y la
      // inserción de la salida se ejecutan sin ventana de carrera entre
      // escritores; el trigger `trg_inv_validate_out` revalida en SQLite
      // (QA-1 B1).
      return db.transaction<int>(() async {
        if (storedType == 'out') {
          final currentStock = await _stockForProduct(profileId, productId);
          if (currentStock < storedQuantity) {
            throw ProfileException(
              'Stock insuficiente: hay $currentStock, '
              'intentas sacar $storedQuantity',
            );
          }
        }

        return db
            .into(db.inventoryMovements)
            .insert(
              InventoryMovementsCompanion.insert(
                profileId: profileId,
                uuid: _generateUuid(),
                productId: productId,
                type: storedType,
                quantity: storedQuantity,
                unitCostCents: Value(unitCostCents),
                date: movementDate,
                referenceType: Value(_cleanOptionalText(referenceType)),
                referenceId: Value(referenceId),
                encryptedNote: Value(encryptedNote),
                createdAt: Value(now),
                updatedAt: Value(now),
                deletedAt: const Value(null),
              ),
            );
      });
    }, fallbackMessage: 'No se pudo registrar el movimiento de inventario.');
  }

  /// Soft-delete de un movimiento (usado por "Deshacer" tras registrar).
  Future<void> deleteMovement(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.inventoryMovements)..where(
                (m) =>
                    m.id.equals(id) &
                    m.profileId.equals(profileId) &
                    m.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) return;
      final now = _now();
      await (db.update(
        db.inventoryMovements,
      )..where((m) => m.id.equals(id) & m.profileId.equals(profileId))).write(
        InventoryMovementsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    }, fallbackMessage: 'No se pudo deshacer el movimiento.');
  }

  Future<int> stockForProduct(int productId) {
    return _guarded(() async {
      final profileId = _profileId;
      return _stockForProduct(profileId, productId);
    }, fallbackMessage: 'No se pudo calcular el stock del producto.');
  }

  /// Stock actual de todos los productos no eliminados del perfil, en batch.
  Future<Map<int, int>> allStocks() {
    return _guarded(() async {
      final profileId = _profileId;
      final products =
          await (db.select(db.products)..where(
                (p) => p.profileId.equals(profileId) & p.deletedAt.isNull(),
              ))
              .get();
      final stocks = await _stocksByProduct(profileId);
      return {
        for (final product in products) product.id: stocks[product.id] ?? 0,
      };
    }, fallbackMessage: 'No se pudieron calcular los stocks.');
  }

  // ---------------------------------------------------------------------------
  // CLIENTES (fase 7.2a)
  // ---------------------------------------------------------------------------

  Future<List<CustomerView>> _buildCustomerViews(List<Customer> rows) async {
    final views = <CustomerView>[];
    for (final row in rows) {
      final name = await _decryptTextSafe(
        row.encryptedName,
        field: 'customer.encryptedName',
        uuid: row.uuid,
      );
      final phone = await _decryptNullableSafe(
        row.encryptedPhone,
        field: 'customer.encryptedPhone',
        uuid: row.uuid,
      );
      final email = await _decryptNullableSafe(
        row.encryptedEmail,
        field: 'customer.encryptedEmail',
        uuid: row.uuid,
      );
      final notes = await _decryptNullableSafe(
        row.encryptedNotes,
        field: 'customer.encryptedNotes',
        uuid: row.uuid,
      );
      views.add(
        CustomerView(
          id: row.id,
          uuid: row.uuid,
          name: name.text,
          phone: phone.text,
          email: email.text,
          notes: notes.text,
          isActive: row.isActive,
          decryptionFailed:
              name.failed || phone.failed || email.failed || notes.failed,
        ),
      );
    }
    views.sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (byName != 0) return byName;
      final exact = a.name.compareTo(b.name);
      if (exact != 0) return exact;
      return a.id.compareTo(b.id);
    });
    return views;
  }

  Future<({List<CustomerView> items, bool hasMore})> listCustomers({
    bool includeInactive = false,
    int limit = 50,
    int offset = 0,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validatePageArgs(limit, offset);
      final query = db.select(db.customers)
        ..where((c) {
          Expression<bool> expr =
              c.profileId.equals(profileId) & c.deletedAt.isNull();
          if (!includeInactive) {
            expr = expr & c.isActive.equals(true);
          }
          return expr;
        })
        ..orderBy([(c) => OrderingTerm.desc(c.id)])
        ..limit(limit + 1, offset: offset);
      final rows = await query.get();
      final hasMore = rows.length > limit;
      final pageRows = hasMore
          ? rows.take(limit).toList(growable: false)
          : rows;
      final views = await _buildCustomerViews(pageRows);
      return (items: views, hasMore: hasMore);
    }, fallbackMessage: 'No se pudieron cargar los clientes.');
  }

  Future<CustomerView?> getCustomer(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final row =
          await (db.select(db.customers)..where(
                (c) =>
                    c.id.equals(id) &
                    c.profileId.equals(profileId) &
                    c.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) return null;
      final views = await _buildCustomerViews([row]);
      return views.isEmpty ? null : views.single;
    }, fallbackMessage: 'No se pudo cargar el cliente.');
  }

  Future<int> createCustomer({
    required String name,
    String? phone,
    String? email,
    String? notes,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final trimmedName = name.trim();
      if (trimmedName.isEmpty) {
        throw const ProfileException('Ingresa un nombre para el cliente.');
      }
      final now = _now();
      final encryptedName = await session.encryptString(trimmedName);
      final encryptedPhone = await _encryptNullable(phone);
      final encryptedEmail = await _encryptNullable(email);
      final encryptedNotes = await _encryptNullable(notes);
      return db
          .into(db.customers)
          .insert(
            CustomersCompanion.insert(
              profileId: profileId,
              uuid: _generateUuid(),
              encryptedName: encryptedName,
              encryptedPhone: Value(encryptedPhone),
              encryptedEmail: Value(encryptedEmail),
              encryptedNotes: Value(encryptedNotes),
              isActive: const Value(true),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo crear el cliente.');
  }

  Future<void> updateCustomer(
    int id, {
    String? name,
    String? phone,
    bool clearPhone = false,
    String? email,
    bool clearEmail = false,
    String? notes,
    bool clearNotes = false,
    bool? isActive,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.customers)..where(
                (c) =>
                    c.id.equals(id) &
                    c.profileId.equals(profileId) &
                    c.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El cliente seleccionado no existe.');
      }

      var nextEncryptedName = existing.encryptedName;
      if (name != null) {
        final trimmed = name.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException(
            'El nombre del cliente no puede estar vacío.',
          );
        }
        nextEncryptedName = await session.encryptString(trimmed);
      }
      final nextPhone = clearPhone
          ? null
          : (phone != null
                ? await _encryptNullable(phone)
                : existing.encryptedPhone);
      final nextEmail = clearEmail
          ? null
          : (email != null
                ? await _encryptNullable(email)
                : existing.encryptedEmail);
      final nextNotes = clearNotes
          ? null
          : (notes != null
                ? await _encryptNullable(notes)
                : existing.encryptedNotes);

      await (db.update(db.customers)..where(
            (c) =>
                c.id.equals(id) &
                c.profileId.equals(profileId) &
                c.deletedAt.isNull(),
          ))
          .write(
            CustomersCompanion(
              encryptedName: Value(nextEncryptedName),
              encryptedPhone: Value(nextPhone),
              encryptedEmail: Value(nextEmail),
              encryptedNotes: Value(nextNotes),
              isActive: Value(isActive ?? existing.isActive),
              updatedAt: Value(_now()),
            ),
          );
    }, fallbackMessage: 'No se pudo actualizar el cliente.');
  }

  Future<void> deleteCustomer(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.customers)..where(
                (c) =>
                    c.id.equals(id) &
                    c.profileId.equals(profileId) &
                    c.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El cliente seleccionado no existe.');
      }
      final now = _now();
      await (db.update(
        db.customers,
      )..where((c) => c.id.equals(id) & c.profileId.equals(profileId))).write(
        CustomersCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    }, fallbackMessage: 'No se pudo eliminar el cliente.');
  }

  Future<void> setCustomerActive(int id, bool active) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.customers)..where(
                (c) =>
                    c.id.equals(id) &
                    c.profileId.equals(profileId) &
                    c.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El cliente seleccionado no existe.');
      }
      await (db.update(
        db.customers,
      )..where((c) => c.id.equals(id) & c.profileId.equals(profileId))).write(
        CustomersCompanion(isActive: Value(active), updatedAt: Value(_now())),
      );
    }, fallbackMessage: 'No se pudo actualizar el estado del cliente.');
  }

  // ---------------------------------------------------------------------------
  // VENTAS (fase 7.2a)
  // ---------------------------------------------------------------------------

  Future<List<SaleView>> _buildSaleViews(int profileId, List<Sale> rows) async {
    if (rows.isEmpty) return const [];
    final saleIds = rows.map((s) => s.id).toList(growable: false);

    final lineRows =
        await (db.select(db.saleLines)
              ..where((l) => l.saleId.isIn(saleIds) & l.deletedAt.isNull())
              ..orderBy([(l) => OrderingTerm.asc(l.id)]))
            .get();

    final productIds = lineRows.map((l) => l.productId).toSet();
    final productNames = <int, String>{};
    final failedProductIds = <int>{};
    if (productIds.isNotEmpty) {
      final products =
          await (db.select(db.products)..where(
                (p) => p.profileId.equals(profileId) & p.id.isIn(productIds),
              ))
              .get();
      for (final product in products) {
        final decoded = await _decryptTextSafe(
          product.encryptedName,
          field: 'product.encryptedName',
          uuid: product.uuid,
        );
        productNames[product.id] = decoded.text;
        if (decoded.failed) failedProductIds.add(product.id);
      }
    }

    final customerIds = rows.map((s) => s.customerId).whereType<int>().toSet();
    final customerNames = <int, String>{};
    final failedCustomerIds = <int>{};
    if (customerIds.isNotEmpty) {
      final customers =
          await (db.select(db.customers)..where(
                (c) => c.profileId.equals(profileId) & c.id.isIn(customerIds),
              ))
              .get();
      for (final customer in customers) {
        final decoded = await _decryptTextSafe(
          customer.encryptedName,
          field: 'customer.encryptedName',
          uuid: customer.uuid,
        );
        customerNames[customer.id] = decoded.text;
        if (decoded.failed) failedCustomerIds.add(customer.id);
      }
    }

    final bankIds = rows.map((s) => s.bankId).toSet();
    final bankInfo = <int, ({String name, String currency, bool failed})>{};
    if (bankIds.isNotEmpty) {
      final banks =
          await (db.select(db.banks)..where(
                (b) => b.profileId.equals(profileId) & b.id.isIn(bankIds),
              ))
              .get();
      for (final bank in banks) {
        final decoded = await _decryptTextSafe(
          bank.encryptedName,
          field: 'bank.encryptedName',
          uuid: bank.uuid,
        );
        bankInfo[bank.id] = (
          name: decoded.text,
          currency: bank.currency,
          failed: decoded.failed,
        );
      }
    }

    final linesBySale = <int, List<SaleLineView>>{};
    for (final line in lineRows) {
      linesBySale
          .putIfAbsent(line.saleId, () => [])
          .add(
            SaleLineView(
              productId: line.productId,
              productName:
                  productNames[line.productId] ?? 'Producto no disponible',
              quantity: line.quantity,
              unitPriceCents: line.unitPriceCents,
              lineTotalCents: line.lineTotalCents,
              decryptionFailed: failedProductIds.contains(line.productId),
            ),
          );
    }

    final views = <SaleView>[];
    for (final row in rows) {
      final bank = bankInfo[row.bankId];
      final notes = await _decryptNullableSafe(
        row.encryptedNotes,
        field: 'sale.encryptedNotes',
        uuid: row.uuid,
      );
      final lines = linesBySale[row.id] ?? const <SaleLineView>[];
      views.add(
        SaleView(
          id: row.id,
          uuid: row.uuid,
          date: row.date,
          customerId: row.customerId,
          customerName: row.customerId == null
              ? null
              : customerNames[row.customerId],
          bankId: row.bankId,
          bankName: bank?.name ?? 'Cuenta no disponible',
          bankCurrency: bank?.currency ?? 'USD',
          transactionId: row.transactionId,
          subtotalCents: row.subtotalCents,
          taxCents: row.taxCents,
          totalCents: row.totalCents,
          isPaid: row.isPaid,
          paidDate: row.paidDate,
          notes: notes.text,
          lines: lines,
          createdAt: row.createdAt,
          decryptionFailed:
              notes.failed ||
              (bank?.failed ?? false) ||
              (row.customerId != null &&
                  failedCustomerIds.contains(row.customerId)) ||
              lines.any((l) => l.decryptionFailed),
        ),
      );
    }
    return views;
  }

  Future<({List<SaleView> items, bool hasMore})> listSales({
    DateTime? from,
    DateTime? to,
    int? customerId,
    bool onlyUnpaid = false,
    int limit = 50,
    int offset = 0,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validatePageArgs(limit, offset);
      final fromLocal = from?.toLocal();
      final toLocal = to?.toLocal();

      final query = db.select(db.sales)
        ..where((s) {
          Expression<bool> expr =
              s.profileId.equals(profileId) & s.deletedAt.isNull();
          if (fromLocal != null) {
            expr = expr & s.date.isBiggerOrEqualValue(fromLocal);
          }
          if (toLocal != null) {
            expr = expr & s.date.isSmallerThanValue(toLocal);
          }
          if (customerId != null) {
            expr = expr & s.customerId.equals(customerId);
          }
          if (onlyUnpaid) {
            expr = expr & s.isPaid.equals(false);
          }
          return expr;
        })
        ..orderBy([
          (s) => OrderingTerm.desc(s.date),
          (s) => OrderingTerm.desc(s.id),
        ])
        ..limit(limit + 1, offset: offset);

      final rows = await query.get();
      final hasMore = rows.length > limit;
      final pageRows = hasMore
          ? rows.take(limit).toList(growable: false)
          : rows;
      final views = await _buildSaleViews(profileId, pageRows);
      return (items: views, hasMore: hasMore);
    }, fallbackMessage: 'No se pudieron cargar las ventas.');
  }

  Future<SaleView?> getSale(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final row =
          await (db.select(db.sales)..where(
                (s) =>
                    s.id.equals(id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) return null;
      final views = await _buildSaleViews(profileId, [row]);
      return views.isEmpty ? null : views.single;
    }, fallbackMessage: 'No se pudo cargar la venta.');
  }

  /// Crea una venta de forma atómica: valida stock, inserta cabecera/líneas,
  /// registra salidas de inventario y crea la transacción de ingreso asociada.
  ///
  /// Si cualquier paso falla, toda la transacción de base de datos hace
  /// rollback (no queda venta huérfana ni stock descontado a medias).
  Future<({int saleId, int transactionId})> createSale({
    required int bankId,
    int? customerId,
    required DateTime date,
    required List<({int productId, int quantity, int unitPriceCents})> lines,
    int taxCents = 0,
    bool isPaid = true,
    DateTime? paidDate,
    String? notes,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      if (lines.isEmpty) {
        throw const ProfileException('Agrega al menos un producto a la venta.');
      }
      if (taxCents < 0) {
        throw const ProfileException('El impuesto no puede ser negativo.');
      }
      for (final line in lines) {
        if (line.quantity <= 0) {
          throw const ProfileException(
            'La cantidad de cada línea debe ser mayor que cero.',
          );
        }
        if (line.unitPriceCents < 0) {
          throw const ProfileException('El precio no puede ser negativo.');
        }
      }

      final localDate = date.toLocal();
      final now = _now();

      // Pre-cifrado fuera de la transacción para no mezclar trabajo async
      // pesado con la conexión; si algo falla no se persiste nada.
      final saleUuid = _generateUuid();
      final encryptedNotes = await _encryptNullable(notes);

      // Transacción con semántica inmediata (Drift/NativeDatabase inicia con
      // BEGIN IMMEDIATE): la validación de banco, stock y la inserción de
      // salidas quedan serializadas y el trigger `trg_inv_validate_out` actúa
      // como última barrera contra stock negativo (QA-1 B1).
      return db.transaction<({int saleId, int transactionId})>(() async {
        // 1. Validar banco y cliente.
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
            'La cuenta seleccionada no pertenece a este perfil.',
          );
        }
        if (customerId != null) {
          final customer =
              await (db.select(db.customers)..where(
                    (c) =>
                        c.id.equals(customerId) &
                        c.profileId.equals(profileId) &
                        c.deletedAt.isNull(),
                  ))
                  .getSingleOrNull();
          if (customer == null) {
            throw const ProfileException(
              'El cliente seleccionado no pertenece a este perfil.',
            );
          }
        }

        // 2. Validar productos y stock suficiente por producto agregado.
        final productIds = lines.map((l) => l.productId).toSet();
        final productRows =
            await (db.select(db.products)..where(
                  (p) =>
                      p.profileId.equals(profileId) &
                      p.id.isIn(productIds) &
                      p.deletedAt.isNull(),
                ))
                .get();
        final productsById = {for (final p in productRows) p.id: p};
        final productNames = <int, String>{};
        for (final line in lines) {
          if (!productsById.containsKey(line.productId)) {
            throw const ProfileException('El producto seleccionado no existe.');
          }
        }
        for (final entry in productsById.entries) {
          final decoded = await _decryptTextSafe(
            entry.value.encryptedName,
            field: 'product.encryptedName',
            uuid: entry.value.uuid,
          );
          productNames[entry.key] = decoded.text;
        }

        final stocks = await _stocksByProduct(profileId);
        final requested = <int, int>{};
        for (final line in lines) {
          requested[line.productId] =
              (requested[line.productId] ?? 0) + line.quantity;
        }
        for (final entry in requested.entries) {
          final available = stocks[entry.key] ?? 0;
          if (entry.value > available) {
            final name = productNames[entry.key] ?? 'Producto';
            throw ProfileException(
              'Stock insuficiente para $name: hay $available, '
              'pides ${entry.value}',
            );
          }
        }

        // 3. Calcular totales.
        var subtotalCents = 0;
        for (final line in lines) {
          subtotalCents += line.quantity * line.unitPriceCents;
        }
        final totalCents = subtotalCents + taxCents;
        if (totalCents <= 0) {
          throw const ProfileException(
            'El total de la venta debe ser mayor que cero.',
          );
        }

        // 4. Insertar cabecera de venta.
        final saleInsert = await db
            .into(db.sales)
            .insertReturning(
              SalesCompanion.insert(
                profileId: profileId,
                uuid: saleUuid,
                customerId: Value(customerId),
                bankId: bankId,
                transactionId: const Value(null),
                date: localDate,
                subtotalCents: subtotalCents,
                taxCents: Value(taxCents),
                totalCents: totalCents,
                isPaid: Value(isPaid),
                paidDate: Value(
                  isPaid ? (paidDate ?? localDate).toLocal() : null,
                ),
                encryptedNotes: Value(encryptedNotes),
                createdAt: Value(now),
                updatedAt: Value(now),
                deletedAt: const Value(null),
              ),
            );
        final saleId = saleInsert.id;

        // 5. Insertar líneas y 6. movimientos de inventario (salidas).
        for (final line in lines) {
          final lineTotal = line.quantity * line.unitPriceCents;
          await db
              .into(db.saleLines)
              .insert(
                SaleLinesCompanion.insert(
                  saleId: saleId,
                  productId: line.productId,
                  quantity: line.quantity,
                  unitPriceCents: line.unitPriceCents,
                  lineTotalCents: lineTotal,
                  uuid: _generateUuid(),
                  updatedAt: Value(now),
                  deletedAt: const Value(null),
                ),
              );
          await db
              .into(db.inventoryMovements)
              .insert(
                InventoryMovementsCompanion.insert(
                  profileId: profileId,
                  uuid: _generateUuid(),
                  productId: line.productId,
                  type: 'out',
                  quantity: line.quantity,
                  unitCostCents: const Value(null),
                  date: localDate,
                  referenceType: const Value('sale'),
                  referenceId: Value(saleId),
                  encryptedNote: const Value(null),
                  createdAt: Value(now),
                  updatedAt: Value(now),
                  deletedAt: const Value(null),
                ),
              );
        }

        // 7. Buscar/crear categoría de sistema "Ventas" (income) por clave
        // estable, con fallback legado por nombre (QA-1 B10).
        final ventasCategoryId = await _ensureSystemCategory(
          profileId: profileId,
          systemKey: 'sales',
          direction: 'income',
          fallbackName: 'Ventas',
        );

        // 8. Insertar transacción de ingreso.
        final shortUuid = saleUuid.length >= 8
            ? saleUuid.substring(0, 8)
            : saleUuid;
        final encryptedDescription = await session.encryptString(
          'Venta #$shortUuid',
        );
        final txInsert = await db
            .into(db.transactions)
            .insertReturning(
              TransactionsCompanion.insert(
                profileId: profileId,
                bankId: Value(bankId),
                categoryId: Value(ventasCategoryId),
                scheduledItemId: const Value(null),
                direction: 'income',
                isAntExpense: const Value(false),
                amountCents: totalCents,
                date: localDate,
                periodKey: const Value(null),
                installmentNumber: const Value(null),
                encryptedDescription: Value(encryptedDescription),
                encryptedNote: const Value(null),
                createdAt: Value(now),
                uuid: Value(_generateUuid()),
                updatedAt: Value(now),
                deletedAt: const Value(null),
              ),
            );

        // 9. Vincular venta con transacción.
        await (db.update(db.sales)..where((s) => s.id.equals(saleId))).write(
          SalesCompanion(transactionId: Value(txInsert.id)),
        );

        return (saleId: saleId, transactionId: txInsert.id);
      });
    }, fallbackMessage: 'No se pudo crear la venta.');
  }

  /// Elimina lógicamente una venta y revierte su efecto:
  /// - soft-delete de la venta y su transacción asociada,
  /// - borrado físico de las líneas,
  /// - soft-delete de los movimientos de inventario de la venta (el stock
  ///   vuelve a subir porque dejan de contar).
  Future<void> deleteSale(int saleId) {
    return _guarded(() async {
      final profileId = _profileId;
      final now = _now();
      await db.transaction(() async {
        final sale =
            await (db.select(db.sales)..where(
                  (s) =>
                      s.id.equals(saleId) &
                      s.profileId.equals(profileId) &
                      s.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (sale == null) {
          throw const ProfileException('La venta seleccionada no existe.');
        }

        await (db.update(db.sales)..where(
              (s) => s.id.equals(saleId) & s.profileId.equals(profileId),
            ))
            .write(
              SalesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
            );

        // QA-2 B2: soft-delete de las líneas (no DELETE físico).
        await (db.update(
          db.saleLines,
        )..where((l) => l.saleId.equals(saleId) & l.deletedAt.isNull())).write(
          SaleLinesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );

        await (db.update(db.inventoryMovements)..where(
              (m) =>
                  m.profileId.equals(profileId) &
                  m.referenceType.equals('sale') &
                  m.referenceId.equals(saleId) &
                  m.deletedAt.isNull(),
            ))
            .write(
              InventoryMovementsCompanion(
                deletedAt: Value(now),
                updatedAt: Value(now),
              ),
            );

        if (sale.transactionId != null) {
          await (db.update(db.transactions)..where(
                (t) =>
                    t.id.equals(sale.transactionId!) &
                    t.profileId.equals(profileId) &
                    t.deletedAt.isNull(),
              ))
              .write(
                TransactionsCompanion(
                  deletedAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
        }
      });
    }, fallbackMessage: 'No se pudo eliminar la venta.');
  }

  Future<void> markSalePaid(int saleId, {DateTime? paidDate}) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.sales)..where(
                (s) =>
                    s.id.equals(saleId) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La venta seleccionada no existe.');
      }
      final now = _now();
      await (db.update(db.sales)
            ..where((s) => s.id.equals(saleId) & s.profileId.equals(profileId)))
          .write(
            SalesCompanion(
              isPaid: const Value(true),
              paidDate: Value((paidDate ?? now).toLocal()),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo marcar la venta como pagada.');
  }

  Future<void> markSaleUnpaid(int saleId) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.sales)..where(
                (s) =>
                    s.id.equals(saleId) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La venta seleccionada no existe.');
      }
      final now = _now();
      await (db.update(db.sales)
            ..where((s) => s.id.equals(saleId) & s.profileId.equals(profileId)))
          .write(
            SalesCompanion(
              isPaid: const Value(false),
              paidDate: const Value(null),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo marcar la venta como pendiente.');
  }

  /// Totales de ventas por mes para los últimos [months] meses (ascendente).
  /// Excluye ventas con soft-delete.
  Future<List<({String monthKey, int totalCents, int count})>> salesByMonth({
    int months = 6,
    DateTime? now,
  }) {
    return _guarded(() async {
      if (months <= 0) {
        throw const ProfileException(
          'La cantidad de meses debe ser mayor que cero.',
        );
      }
      final profileId = _profileId;
      final today = (now ?? DateTime.now()).toLocal();
      final keys = <String>[];
      final totalByMonth = <String, int>{};
      final countByMonth = <String, int>{};
      for (var offset = months - 1; offset >= 0; offset--) {
        final monthDate = DateTime(today.year, today.month - offset, 1);
        final key = _periodKeyFor(monthDate);
        keys.add(key);
        totalByMonth[key] = 0;
        countByMonth[key] = 0;
      }
      final from = DateTime(today.year, today.month - (months - 1), 1);
      final to = DateTime(today.year, today.month + 1, 1);
      final rows =
          await (db.select(db.sales)..where(
                (s) =>
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull() &
                    s.date.isBiggerOrEqualValue(from) &
                    s.date.isSmallerThanValue(to),
              ))
              .get();
      for (final row in rows) {
        final key = _periodKeyFor(row.date);
        if (!totalByMonth.containsKey(key)) continue;
        totalByMonth[key] = totalByMonth[key]! + row.totalCents;
        countByMonth[key] = countByMonth[key]! + 1;
      }
      return [
        for (final key in keys)
          (
            monthKey: key,
            totalCents: totalByMonth[key] ?? 0,
            count: countByMonth[key] ?? 0,
          ),
      ];
    }, fallbackMessage: 'No se pudieron calcular las ventas por mes.');
  }

  // ---------------------------------------------------------------------------
  // PROVEEDORES (fase 7.2b)
  // ---------------------------------------------------------------------------

  Future<List<SupplierView>> _buildSupplierViews(List<Supplier> rows) async {
    final views = <SupplierView>[];
    for (final row in rows) {
      final name = await _decryptTextSafe(
        row.encryptedName,
        field: 'supplier.encryptedName',
        uuid: row.uuid,
      );
      final phone = await _decryptNullableSafe(
        row.encryptedPhone,
        field: 'supplier.encryptedPhone',
        uuid: row.uuid,
      );
      final email = await _decryptNullableSafe(
        row.encryptedEmail,
        field: 'supplier.encryptedEmail',
        uuid: row.uuid,
      );
      final notes = await _decryptNullableSafe(
        row.encryptedNotes,
        field: 'supplier.encryptedNotes',
        uuid: row.uuid,
      );
      views.add(
        SupplierView(
          id: row.id,
          uuid: row.uuid,
          name: name.text,
          phone: phone.text,
          email: email.text,
          notes: notes.text,
          isActive: row.isActive,
          decryptionFailed:
              name.failed || phone.failed || email.failed || notes.failed,
        ),
      );
    }
    views.sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (byName != 0) return byName;
      final exact = a.name.compareTo(b.name);
      if (exact != 0) return exact;
      return a.id.compareTo(b.id);
    });
    return views;
  }

  Future<({List<SupplierView> items, bool hasMore})> listSuppliers({
    bool includeInactive = false,
    int limit = 50,
    int offset = 0,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validatePageArgs(limit, offset);
      final query = db.select(db.suppliers)
        ..where((s) {
          Expression<bool> expr =
              s.profileId.equals(profileId) & s.deletedAt.isNull();
          if (!includeInactive) {
            expr = expr & s.isActive.equals(true);
          }
          return expr;
        })
        ..orderBy([(s) => OrderingTerm.desc(s.id)])
        ..limit(limit + 1, offset: offset);
      final rows = await query.get();
      final hasMore = rows.length > limit;
      final pageRows = hasMore
          ? rows.take(limit).toList(growable: false)
          : rows;
      final views = await _buildSupplierViews(pageRows);
      return (items: views, hasMore: hasMore);
    }, fallbackMessage: 'No se pudieron cargar los proveedores.');
  }

  Future<SupplierView?> getSupplier(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final row =
          await (db.select(db.suppliers)..where(
                (s) =>
                    s.id.equals(id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) return null;
      final views = await _buildSupplierViews([row]);
      return views.isEmpty ? null : views.single;
    }, fallbackMessage: 'No se pudo cargar el proveedor.');
  }

  Future<int> createSupplier({
    required String name,
    String? phone,
    String? email,
    String? notes,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final trimmedName = name.trim();
      if (trimmedName.isEmpty) {
        throw const ProfileException('Ingresa un nombre para el proveedor.');
      }
      final now = _now();
      final encryptedName = await session.encryptString(trimmedName);
      final encryptedPhone = await _encryptNullable(phone);
      final encryptedEmail = await _encryptNullable(email);
      final encryptedNotes = await _encryptNullable(notes);
      return db
          .into(db.suppliers)
          .insert(
            SuppliersCompanion.insert(
              profileId: profileId,
              uuid: _generateUuid(),
              encryptedName: encryptedName,
              encryptedPhone: Value(encryptedPhone),
              encryptedEmail: Value(encryptedEmail),
              encryptedNotes: Value(encryptedNotes),
              isActive: const Value(true),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo crear el proveedor.');
  }

  Future<void> updateSupplier(
    int id, {
    String? name,
    String? phone,
    bool clearPhone = false,
    String? email,
    bool clearEmail = false,
    String? notes,
    bool clearNotes = false,
    bool? isActive,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.suppliers)..where(
                (s) =>
                    s.id.equals(id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El proveedor seleccionado no existe.');
      }

      var nextEncryptedName = existing.encryptedName;
      if (name != null) {
        final trimmed = name.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException(
            'El nombre del proveedor no puede estar vacío.',
          );
        }
        nextEncryptedName = await session.encryptString(trimmed);
      }
      final nextPhone = clearPhone
          ? null
          : (phone != null
                ? await _encryptNullable(phone)
                : existing.encryptedPhone);
      final nextEmail = clearEmail
          ? null
          : (email != null
                ? await _encryptNullable(email)
                : existing.encryptedEmail);
      final nextNotes = clearNotes
          ? null
          : (notes != null
                ? await _encryptNullable(notes)
                : existing.encryptedNotes);

      await (db.update(db.suppliers)..where(
            (s) =>
                s.id.equals(id) &
                s.profileId.equals(profileId) &
                s.deletedAt.isNull(),
          ))
          .write(
            SuppliersCompanion(
              encryptedName: Value(nextEncryptedName),
              encryptedPhone: Value(nextPhone),
              encryptedEmail: Value(nextEmail),
              encryptedNotes: Value(nextNotes),
              isActive: Value(isActive ?? existing.isActive),
              updatedAt: Value(_now()),
            ),
          );
    }, fallbackMessage: 'No se pudo actualizar el proveedor.');
  }

  Future<void> deleteSupplier(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.suppliers)..where(
                (s) =>
                    s.id.equals(id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El proveedor seleccionado no existe.');
      }
      final now = _now();
      await (db.update(
        db.suppliers,
      )..where((s) => s.id.equals(id) & s.profileId.equals(profileId))).write(
        SuppliersCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    }, fallbackMessage: 'No se pudo eliminar el proveedor.');
  }

  Future<void> setSupplierActive(int id, bool active) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.suppliers)..where(
                (s) =>
                    s.id.equals(id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El proveedor seleccionado no existe.');
      }
      await (db.update(
        db.suppliers,
      )..where((s) => s.id.equals(id) & s.profileId.equals(profileId))).write(
        SuppliersCompanion(isActive: Value(active), updatedAt: Value(_now())),
      );
    }, fallbackMessage: 'No se pudo actualizar el estado del proveedor.');
  }

  // ---------------------------------------------------------------------------
  // COMPRAS (fase 7.2b)
  // ---------------------------------------------------------------------------

  Future<List<PurchaseView>> _buildPurchaseViews(
    int profileId,
    List<Purchase> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final purchaseIds = rows.map((p) => p.id).toList(growable: false);

    final lineRows =
        await (db.select(db.purchaseLines)
              ..where(
                (l) => l.purchaseId.isIn(purchaseIds) & l.deletedAt.isNull(),
              )
              ..orderBy([(l) => OrderingTerm.asc(l.id)]))
            .get();

    final productIds = lineRows.map((l) => l.productId).toSet();
    final productNames = <int, String>{};
    final failedProductIds = <int>{};
    if (productIds.isNotEmpty) {
      final products =
          await (db.select(db.products)..where(
                (p) => p.profileId.equals(profileId) & p.id.isIn(productIds),
              ))
              .get();
      for (final product in products) {
        final decoded = await _decryptTextSafe(
          product.encryptedName,
          field: 'product.encryptedName',
          uuid: product.uuid,
        );
        productNames[product.id] = decoded.text;
        if (decoded.failed) failedProductIds.add(product.id);
      }
    }

    final supplierIds = rows.map((p) => p.supplierId).whereType<int>().toSet();
    final supplierNames = <int, String>{};
    final failedSupplierIds = <int>{};
    if (supplierIds.isNotEmpty) {
      final suppliers =
          await (db.select(db.suppliers)..where(
                (s) => s.profileId.equals(profileId) & s.id.isIn(supplierIds),
              ))
              .get();
      for (final supplier in suppliers) {
        final decoded = await _decryptTextSafe(
          supplier.encryptedName,
          field: 'supplier.encryptedName',
          uuid: supplier.uuid,
        );
        supplierNames[supplier.id] = decoded.text;
        if (decoded.failed) failedSupplierIds.add(supplier.id);
      }
    }

    final bankIds = rows.map((p) => p.bankId).toSet();
    final bankInfo = <int, ({String name, String currency, bool failed})>{};
    if (bankIds.isNotEmpty) {
      final banks =
          await (db.select(db.banks)..where(
                (b) => b.profileId.equals(profileId) & b.id.isIn(bankIds),
              ))
              .get();
      for (final bank in banks) {
        final decoded = await _decryptTextSafe(
          bank.encryptedName,
          field: 'bank.encryptedName',
          uuid: bank.uuid,
        );
        bankInfo[bank.id] = (
          name: decoded.text,
          currency: bank.currency,
          failed: decoded.failed,
        );
      }
    }

    final linesByPurchase = <int, List<PurchaseLineView>>{};
    for (final line in lineRows) {
      linesByPurchase
          .putIfAbsent(line.purchaseId, () => [])
          .add(
            PurchaseLineView(
              productId: line.productId,
              productName:
                  productNames[line.productId] ?? 'Producto no disponible',
              quantity: line.quantity,
              unitCostCents: line.unitCostCents,
              lineTotalCents: line.lineTotalCents,
              decryptionFailed: failedProductIds.contains(line.productId),
            ),
          );
    }

    final views = <PurchaseView>[];
    for (final row in rows) {
      final bank = bankInfo[row.bankId];
      final notes = await _decryptNullableSafe(
        row.encryptedNotes,
        field: 'purchase.encryptedNotes',
        uuid: row.uuid,
      );
      final lines = linesByPurchase[row.id] ?? const <PurchaseLineView>[];
      views.add(
        PurchaseView(
          id: row.id,
          uuid: row.uuid,
          date: row.date,
          supplierId: row.supplierId,
          supplierName: row.supplierId == null
              ? null
              : supplierNames[row.supplierId],
          bankId: row.bankId,
          bankName: bank?.name ?? 'Cuenta no disponible',
          bankCurrency: bank?.currency ?? 'USD',
          transactionId: row.transactionId,
          subtotalCents: row.subtotalCents,
          taxCents: row.taxCents,
          totalCents: row.totalCents,
          isPaid: row.isPaid,
          paidDate: row.paidDate,
          notes: notes.text,
          lines: lines,
          createdAt: row.createdAt,
          decryptionFailed:
              notes.failed ||
              (bank?.failed ?? false) ||
              (row.supplierId != null &&
                  failedSupplierIds.contains(row.supplierId)) ||
              lines.any((l) => l.decryptionFailed),
        ),
      );
    }
    return views;
  }

  Future<({List<PurchaseView> items, bool hasMore})> listPurchases({
    DateTime? from,
    DateTime? to,
    int? supplierId,
    bool onlyUnpaid = false,
    int limit = 50,
    int offset = 0,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validatePageArgs(limit, offset);
      final fromLocal = from?.toLocal();
      final toLocal = to?.toLocal();

      final query = db.select(db.purchases)
        ..where((p) {
          Expression<bool> expr =
              p.profileId.equals(profileId) & p.deletedAt.isNull();
          if (fromLocal != null) {
            expr = expr & p.date.isBiggerOrEqualValue(fromLocal);
          }
          if (toLocal != null) {
            expr = expr & p.date.isSmallerThanValue(toLocal);
          }
          if (supplierId != null) {
            expr = expr & p.supplierId.equals(supplierId);
          }
          if (onlyUnpaid) {
            expr = expr & p.isPaid.equals(false);
          }
          return expr;
        })
        ..orderBy([
          (p) => OrderingTerm.desc(p.date),
          (p) => OrderingTerm.desc(p.id),
        ])
        ..limit(limit + 1, offset: offset);

      final rows = await query.get();
      final hasMore = rows.length > limit;
      final pageRows = hasMore
          ? rows.take(limit).toList(growable: false)
          : rows;
      final views = await _buildPurchaseViews(profileId, pageRows);
      return (items: views, hasMore: hasMore);
    }, fallbackMessage: 'No se pudieron cargar las compras.');
  }

  Future<PurchaseView?> getPurchase(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final row =
          await (db.select(db.purchases)..where(
                (p) =>
                    p.id.equals(id) &
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) return null;
      final views = await _buildPurchaseViews(profileId, [row]);
      return views.isEmpty ? null : views.single;
    }, fallbackMessage: 'No se pudo cargar la compra.');
  }

  /// Crea una compra de forma atómica: valida productos activos, inserta
  /// cabecera/líneas, registra entradas de inventario y crea la transacción
  /// de egreso asociada. No valida stock (comprar aumenta existencias).
  Future<({int purchaseId, int transactionId})> createPurchase({
    required int bankId,
    int? supplierId,
    required DateTime date,
    required List<({int productId, int quantity, int unitCostCents})> lines,
    int taxCents = 0,
    bool isPaid = true,
    DateTime? paidDate,
    String? notes,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      if (lines.isEmpty) {
        throw const ProfileException(
          'Agrega al menos un producto a la compra.',
        );
      }
      if (taxCents < 0) {
        throw const ProfileException('El impuesto no puede ser negativo.');
      }
      for (final line in lines) {
        if (line.quantity <= 0) {
          throw const ProfileException(
            'La cantidad de cada línea debe ser mayor que cero.',
          );
        }
        if (line.unitCostCents < 0) {
          throw const ProfileException('El costo no puede ser negativo.');
        }
      }

      final localDate = date.toLocal();
      final now = _now();
      final purchaseUuid = _generateUuid();
      final encryptedNotes = await _encryptNullable(notes);

      // Transacción con semántica inmediata (BEGIN IMMEDIATE): evita carreras
      // entre compras/ventas concurrentes sobre el mismo producto (QA-1 B1).
      return db.transaction<({int purchaseId, int transactionId})>(() async {
        // 1. Validar banco y proveedor.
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
            'La cuenta seleccionada no pertenece a este perfil.',
          );
        }
        if (supplierId != null) {
          final supplier =
              await (db.select(db.suppliers)..where(
                    (s) =>
                        s.id.equals(supplierId) &
                        s.profileId.equals(profileId) &
                        s.deletedAt.isNull(),
                  ))
                  .getSingleOrNull();
          if (supplier == null) {
            throw const ProfileException(
              'El proveedor seleccionado no pertenece a este perfil.',
            );
          }
        }

        // 2. Validar productos existentes y activos (sin validar stock).
        final productIds = lines.map((l) => l.productId).toSet();
        final productRows =
            await (db.select(db.products)..where(
                  (p) =>
                      p.profileId.equals(profileId) &
                      p.id.isIn(productIds) &
                      p.deletedAt.isNull() &
                      p.isActive.equals(true),
                ))
                .get();
        final activeIds = productRows.map((p) => p.id).toSet();
        for (final line in lines) {
          if (!activeIds.contains(line.productId)) {
            throw ProfileException('Producto no encontrado: ${line.productId}');
          }
        }

        // 3. Calcular totales.
        var subtotalCents = 0;
        for (final line in lines) {
          subtotalCents += line.quantity * line.unitCostCents;
        }
        final totalCents = subtotalCents + taxCents;
        if (totalCents <= 0) {
          throw const ProfileException(
            'El total de la compra debe ser mayor que cero.',
          );
        }

        // 4. Insertar cabecera de compra.
        final purchaseInsert = await db
            .into(db.purchases)
            .insertReturning(
              PurchasesCompanion.insert(
                profileId: profileId,
                uuid: purchaseUuid,
                supplierId: Value(supplierId),
                bankId: bankId,
                transactionId: const Value(null),
                date: localDate,
                subtotalCents: subtotalCents,
                taxCents: Value(taxCents),
                totalCents: totalCents,
                isPaid: Value(isPaid),
                paidDate: Value(
                  isPaid ? (paidDate ?? localDate).toLocal() : null,
                ),
                encryptedNotes: Value(encryptedNotes),
                createdAt: Value(now),
                updatedAt: Value(now),
                deletedAt: const Value(null),
              ),
            );
        final purchaseId = purchaseInsert.id;

        // 5. Insertar líneas y 6. movimientos de inventario (entradas).
        for (final line in lines) {
          final lineTotal = line.quantity * line.unitCostCents;
          await db
              .into(db.purchaseLines)
              .insert(
                PurchaseLinesCompanion.insert(
                  purchaseId: purchaseId,
                  productId: line.productId,
                  quantity: line.quantity,
                  unitCostCents: line.unitCostCents,
                  lineTotalCents: lineTotal,
                  uuid: _generateUuid(),
                  updatedAt: Value(now),
                  deletedAt: const Value(null),
                ),
              );
          await db
              .into(db.inventoryMovements)
              .insert(
                InventoryMovementsCompanion.insert(
                  profileId: profileId,
                  uuid: _generateUuid(),
                  productId: line.productId,
                  type: 'in',
                  quantity: line.quantity,
                  unitCostCents: Value(line.unitCostCents),
                  date: localDate,
                  referenceType: const Value('purchase'),
                  referenceId: Value(purchaseId),
                  encryptedNote: const Value(null),
                  createdAt: Value(now),
                  updatedAt: Value(now),
                  deletedAt: const Value(null),
                ),
              );
        }

        // 7. Buscar/crear categoría de sistema "Costo de ventas" (expense) por
        // clave estable, con fallback legado por nombre (QA-1 B10).
        final costoVentasCategoryId = await _ensureSystemCategory(
          profileId: profileId,
          systemKey: 'cost_of_sales',
          direction: 'expense',
          fallbackName: 'Costo de ventas',
        );

        // 8. Insertar transacción de egreso.
        final shortUuid = purchaseUuid.length >= 8
            ? purchaseUuid.substring(0, 8)
            : purchaseUuid;
        final encryptedDescription = await session.encryptString(
          'Compra #$shortUuid',
        );
        final txInsert = await db
            .into(db.transactions)
            .insertReturning(
              TransactionsCompanion.insert(
                profileId: profileId,
                bankId: Value(bankId),
                categoryId: Value(costoVentasCategoryId),
                scheduledItemId: const Value(null),
                direction: 'expense',
                isAntExpense: const Value(false),
                amountCents: totalCents,
                date: localDate,
                periodKey: const Value(null),
                installmentNumber: const Value(null),
                encryptedDescription: Value(encryptedDescription),
                encryptedNote: const Value(null),
                createdAt: Value(now),
                uuid: Value(_generateUuid()),
                updatedAt: Value(now),
                deletedAt: const Value(null),
              ),
            );

        // 9. Vincular compra con transacción.
        await (db.update(db.purchases)..where((p) => p.id.equals(purchaseId)))
            .write(PurchasesCompanion(transactionId: Value(txInsert.id)));

        return (purchaseId: purchaseId, transactionId: txInsert.id);
      });
    }, fallbackMessage: 'No se pudo crear la compra.');
  }

  /// Elimina lógicamente una compra y revierte su efecto:
  /// - soft-delete de la compra y su transacción asociada,
  /// - borrado físico de las líneas,
  /// - soft-delete de los movimientos de inventario de la compra (el stock
  ///   vuelve a bajar porque dejan de contar las entradas).
  Future<void> deletePurchase(int purchaseId) {
    return _guarded(() async {
      final profileId = _profileId;
      final now = _now();
      await db.transaction(() async {
        final purchase =
            await (db.select(db.purchases)..where(
                  (p) =>
                      p.id.equals(purchaseId) &
                      p.profileId.equals(profileId) &
                      p.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (purchase == null) {
          throw const ProfileException('La compra seleccionada no existe.');
        }

        await (db.update(db.purchases)..where(
              (p) => p.id.equals(purchaseId) & p.profileId.equals(profileId),
            ))
            .write(
              PurchasesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
            );

        // QA-2 B2: soft-delete de las líneas (no DELETE físico).
        await (db.update(db.purchaseLines)..where(
              (l) => l.purchaseId.equals(purchaseId) & l.deletedAt.isNull(),
            ))
            .write(
              PurchaseLinesCompanion(
                deletedAt: Value(now),
                updatedAt: Value(now),
              ),
            );

        await (db.update(db.inventoryMovements)..where(
              (m) =>
                  m.profileId.equals(profileId) &
                  m.referenceType.equals('purchase') &
                  m.referenceId.equals(purchaseId) &
                  m.deletedAt.isNull(),
            ))
            .write(
              InventoryMovementsCompanion(
                deletedAt: Value(now),
                updatedAt: Value(now),
              ),
            );

        if (purchase.transactionId != null) {
          await (db.update(db.transactions)..where(
                (t) =>
                    t.id.equals(purchase.transactionId!) &
                    t.profileId.equals(profileId) &
                    t.deletedAt.isNull(),
              ))
              .write(
                TransactionsCompanion(
                  deletedAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
        }
      });
    }, fallbackMessage: 'No se pudo eliminar la compra.');
  }

  Future<void> markPurchasePaid(int purchaseId, {DateTime? paidDate}) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.purchases)..where(
                (p) =>
                    p.id.equals(purchaseId) &
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La compra seleccionada no existe.');
      }
      final now = _now();
      await (db.update(db.purchases)..where(
            (p) => p.id.equals(purchaseId) & p.profileId.equals(profileId),
          ))
          .write(
            PurchasesCompanion(
              isPaid: const Value(true),
              paidDate: Value((paidDate ?? now).toLocal()),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo marcar la compra como pagada.');
  }

  Future<void> markPurchaseUnpaid(int purchaseId) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.purchases)..where(
                (p) =>
                    p.id.equals(purchaseId) &
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La compra seleccionada no existe.');
      }
      final now = _now();
      await (db.update(db.purchases)..where(
            (p) => p.id.equals(purchaseId) & p.profileId.equals(profileId),
          ))
          .write(
            PurchasesCompanion(
              isPaid: const Value(false),
              paidDate: const Value(null),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo marcar la compra como pendiente.');
  }

  /// Totales de compras por mes para los últimos [months] meses (ascendente).
  /// Excluye compras con soft-delete.
  Future<List<({String monthKey, int totalCents, int count})>>
  purchasesByMonth({int months = 6, DateTime? now}) {
    return _guarded(() async {
      if (months <= 0) {
        throw const ProfileException(
          'La cantidad de meses debe ser mayor que cero.',
        );
      }
      final profileId = _profileId;
      final today = (now ?? DateTime.now()).toLocal();
      final keys = <String>[];
      final totalByMonth = <String, int>{};
      final countByMonth = <String, int>{};
      for (var offset = months - 1; offset >= 0; offset--) {
        final monthDate = DateTime(today.year, today.month - offset, 1);
        final key = _periodKeyFor(monthDate);
        keys.add(key);
        totalByMonth[key] = 0;
        countByMonth[key] = 0;
      }
      final from = DateTime(today.year, today.month - (months - 1), 1);
      final to = DateTime(today.year, today.month + 1, 1);
      final rows =
          await (db.select(db.purchases)..where(
                (p) =>
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull() &
                    p.date.isBiggerOrEqualValue(from) &
                    p.date.isSmallerThanValue(to),
              ))
              .get();
      for (final row in rows) {
        final key = _periodKeyFor(row.date);
        if (!totalByMonth.containsKey(key)) continue;
        totalByMonth[key] = totalByMonth[key]! + row.totalCents;
        countByMonth[key] = countByMonth[key]! + 1;
      }
      return [
        for (final key in keys)
          (
            monthKey: key,
            totalCents: totalByMonth[key] ?? 0,
            count: countByMonth[key] ?? 0,
          ),
      ];
    }, fallbackMessage: 'No se pudieron calcular las compras por mes.');
  }

  // ---------------------------------------------------------------------------
  // ENVÍOS (fase 7.3)
  // ---------------------------------------------------------------------------

  static const Set<String> _shipmentStatuses = {
    'pending',
    'picked_up',
    'in_transit',
    'delivered',
    'failed',
    'returned',
  };

  static const List<String> _shortMonthNames = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  void _validateShipmentStatus(String status) {
    if (!_shipmentStatuses.contains(status)) {
      throw const ProfileException('El estado del envío no es válido.');
    }
  }

  String _saleShortLabel(DateTime date) {
    final local = date.toLocal();
    return 'Venta ${local.day} ${_shortMonthNames[local.month - 1]}';
  }

  Future<List<ShipmentView>> _buildShipmentViews(
    int profileId,
    List<Shipment> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final shipmentIds = rows.map((s) => s.id).toList(growable: false);
    final eventRows =
        await (db.select(db.shipmentEvents)
              ..where((e) => e.shipmentId.isIn(shipmentIds))
              ..orderBy([
                (e) => OrderingTerm.asc(e.createdAt),
                (e) => OrderingTerm.asc(e.id),
              ]))
            .get();

    final eventsByShipment = <int, List<ShipmentEventView>>{};
    for (final event in eventRows) {
      final note = await _decryptNullableSafe(
        event.encryptedNote,
        field: 'shipment_event.encryptedNote',
        uuid: event.uuid,
      );
      eventsByShipment
          .putIfAbsent(event.shipmentId, () => [])
          .add(
            ShipmentEventView(
              status: event.status,
              note: note.text,
              createdAt: event.createdAt,
              decryptionFailed: note.failed,
            ),
          );
    }

    final saleIds = rows.map((s) => s.saleId).whereType<int>().toSet();
    final saleDates = <int, DateTime>{};
    if (saleIds.isNotEmpty) {
      final sales =
          await (db.select(db.sales)..where(
                (s) => s.profileId.equals(profileId) & s.id.isIn(saleIds),
              ))
              .get();
      for (final sale in sales) {
        saleDates[sale.id] = sale.date;
      }
    }

    final views = <ShipmentView>[];
    for (final row in rows) {
      final saleDate = row.saleId == null ? null : saleDates[row.saleId];
      final recipientName = await _decryptTextSafe(
        row.encryptedRecipientName,
        field: 'shipment.encryptedRecipientName',
        uuid: row.uuid,
      );
      final address = await _decryptTextSafe(
        row.encryptedAddress,
        field: 'shipment.encryptedAddress',
        uuid: row.uuid,
      );
      final notes = await _decryptNullableSafe(
        row.encryptedNotes,
        field: 'shipment.encryptedNotes',
        uuid: row.uuid,
      );
      final events = eventsByShipment[row.id] ?? const <ShipmentEventView>[];
      views.add(
        ShipmentView(
          id: row.id,
          uuid: row.uuid,
          saleId: row.saleId,
          saleShortLabel: saleDate == null ? null : _saleShortLabel(saleDate),
          carrier: row.carrier,
          trackingNumber: row.trackingNumber,
          recipientName: recipientName.text,
          address: address.text,
          notes: notes.text,
          status: row.status,
          costCents: row.costCents,
          isPaid: row.isPaid,
          shippedDate: row.shippedDate,
          estimatedDeliveryDate: row.estimatedDeliveryDate,
          deliveredDate: row.deliveredDate,
          createdAt: row.createdAt,
          events: events,
          decryptionFailed:
              recipientName.failed ||
              address.failed ||
              notes.failed ||
              events.any((e) => e.decryptionFailed),
        ),
      );
    }
    return views;
  }

  Future<({List<ShipmentView> items, bool hasMore})> listShipments({
    String? status,
    DateTime? from,
    DateTime? to,
    String? search,
    int limit = 50,
    int offset = 0,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validatePageArgs(limit, offset);
      if (status != null) _validateShipmentStatus(status);
      final fromLocal = from?.toLocal();
      final toLocal = to?.toLocal();

      final query = db.select(db.shipments)
        ..where((s) {
          Expression<bool> expr =
              s.profileId.equals(profileId) & s.deletedAt.isNull();
          if (status != null) {
            expr = expr & s.status.equals(status);
          }
          if (fromLocal != null) {
            expr = expr & s.createdAt.isBiggerOrEqualValue(fromLocal);
          }
          if (toLocal != null) {
            expr = expr & s.createdAt.isSmallerThanValue(toLocal);
          }
          return expr;
        })
        ..orderBy([
          (s) => OrderingTerm.desc(s.createdAt),
          (s) => OrderingTerm.desc(s.id),
        ]);

      final rows = await query.get();
      var views = await _buildShipmentViews(profileId, rows);

      final term = search?.trim().toLowerCase();
      if (term != null && term.isNotEmpty) {
        views = views
            .where((shipment) {
              return shipment.carrier.toLowerCase().contains(term) ||
                  (shipment.trackingNumber?.toLowerCase().contains(term) ??
                      false) ||
                  shipment.recipientName.toLowerCase().contains(term);
            })
            .toList(growable: false);
      }

      if (offset >= views.length) {
        return (items: const <ShipmentView>[], hasMore: false);
      }
      final end = (offset + limit) > views.length
          ? views.length
          : offset + limit;
      return (items: views.sublist(offset, end), hasMore: end < views.length);
    }, fallbackMessage: 'No se pudieron cargar los envíos.');
  }

  Future<ShipmentView?> getShipment(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final row =
          await (db.select(db.shipments)..where(
                (s) =>
                    s.id.equals(id) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) return null;
      final views = await _buildShipmentViews(profileId, [row]);
      return views.isEmpty ? null : views.single;
    }, fallbackMessage: 'No se pudo cargar el envío.');
  }

  Future<int> createShipment({
    int? saleId,
    required String carrier,
    String? trackingNumber,
    required String recipientName,
    required String address,
    String? notes,
    required int costCents,
    bool isPaid = false,
    DateTime? estimatedDeliveryDate,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final trimmedCarrier = carrier.trim();
      final trimmedRecipient = recipientName.trim();
      final trimmedAddress = address.trim();
      if (trimmedCarrier.isEmpty) {
        throw const ProfileException('Ingresa el transportista.');
      }
      if (trimmedRecipient.isEmpty) {
        throw const ProfileException('Ingresa el nombre del destinatario.');
      }
      if (trimmedAddress.isEmpty) {
        throw const ProfileException('Ingresa la dirección de entrega.');
      }
      if (costCents < 0) {
        throw const ProfileException(
          'El costo del envío no puede ser negativo.',
        );
      }
      final now = _now();
      return db.transaction<int>(() async {
        if (saleId != null) {
          final sale =
              await (db.select(db.sales)..where(
                    (s) =>
                        s.id.equals(saleId) &
                        s.profileId.equals(profileId) &
                        s.deletedAt.isNull(),
                  ))
                  .getSingleOrNull();
          if (sale == null) {
            throw const ProfileException(
              'La venta seleccionada no pertenece a este perfil.',
            );
          }
        }

        final encryptedRecipient = await session.encryptString(
          trimmedRecipient,
        );
        final encryptedAddress = await session.encryptString(trimmedAddress);
        final encryptedNotes = await _encryptNullable(notes);
        final uuid = _generateUuid();
        final shipmentId = await db
            .into(db.shipments)
            .insert(
              ShipmentsCompanion.insert(
                profileId: profileId,
                uuid: uuid,
                saleId: Value(saleId),
                carrier: trimmedCarrier,
                trackingNumber: Value(_cleanOptionalText(trackingNumber)),
                encryptedRecipientName: encryptedRecipient,
                encryptedAddress: encryptedAddress,
                encryptedNotes: Value(encryptedNotes),
                status: 'pending',
                costCents: Value(costCents),
                isPaid: Value(isPaid),
                shippedDate: const Value(null),
                estimatedDeliveryDate: Value(estimatedDeliveryDate?.toLocal()),
                deliveredDate: const Value(null),
                createdAt: Value(now),
                updatedAt: Value(now),
                deletedAt: const Value(null),
              ),
            );

        await db
            .into(db.shipmentEvents)
            .insert(
              ShipmentEventsCompanion.insert(
                shipmentId: shipmentId,
                uuid: _generateUuid(),
                status: 'pending',
                encryptedNote: const Value(null),
                createdAt: Value(now),
              ),
            );
        return shipmentId;
      });
    }, fallbackMessage: 'No se pudo crear el envío.');
  }

  Future<void> updateShipment(
    int shipmentId, {
    String? carrier,
    String? trackingNumber,
    bool clearTrackingNumber = false,
    String? recipientName,
    String? address,
    String? notes,
    bool clearNotes = false,
    int? costCents,
    bool? isPaid,
    DateTime? estimatedDeliveryDate,
    bool clearEstimatedDeliveryDate = false,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.shipments)..where(
                (s) =>
                    s.id.equals(shipmentId) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El envío seleccionado no existe.');
      }
      if (costCents != null && costCents < 0) {
        throw const ProfileException(
          'El costo del envío no puede ser negativo.',
        );
      }

      var nextCarrier = existing.carrier;
      if (carrier != null) {
        final trimmed = carrier.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException('Ingresa el transportista.');
        }
        nextCarrier = trimmed;
      }

      var nextEncryptedRecipient = existing.encryptedRecipientName;
      if (recipientName != null) {
        final trimmed = recipientName.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException('Ingresa el nombre del destinatario.');
        }
        nextEncryptedRecipient = await session.encryptString(trimmed);
      }

      var nextEncryptedAddress = existing.encryptedAddress;
      if (address != null) {
        final trimmed = address.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException('Ingresa la dirección de entrega.');
        }
        nextEncryptedAddress = await session.encryptString(trimmed);
      }

      final nextTracking = clearTrackingNumber
          ? null
          : (trackingNumber != null
                ? _cleanOptionalText(trackingNumber)
                : existing.trackingNumber);
      final nextNotes = clearNotes
          ? null
          : (notes != null
                ? await _encryptNullable(notes)
                : existing.encryptedNotes);
      final nextEstimated = clearEstimatedDeliveryDate
          ? null
          : (estimatedDeliveryDate?.toLocal() ??
                existing.estimatedDeliveryDate);

      await (db.update(db.shipments)..where(
            (s) =>
                s.id.equals(shipmentId) &
                s.profileId.equals(profileId) &
                s.deletedAt.isNull(),
          ))
          .write(
            ShipmentsCompanion(
              carrier: Value(nextCarrier),
              trackingNumber: Value(nextTracking),
              encryptedRecipientName: Value(nextEncryptedRecipient),
              encryptedAddress: Value(nextEncryptedAddress),
              encryptedNotes: Value(nextNotes),
              costCents: Value(costCents ?? existing.costCents),
              isPaid: Value(isPaid ?? existing.isPaid),
              estimatedDeliveryDate: Value(nextEstimated),
              updatedAt: Value(_now()),
            ),
          );
    }, fallbackMessage: 'No se pudo actualizar el envío.');
  }

  Future<void> changeShipmentStatus(
    int shipmentId, {
    required String newStatus,
    String? note,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validateShipmentStatus(newStatus);
      final now = _now();
      await db.transaction(() async {
        final existing =
            await (db.select(db.shipments)..where(
                  (s) =>
                      s.id.equals(shipmentId) &
                      s.profileId.equals(profileId) &
                      s.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (existing == null) {
          throw const ProfileException('El envío seleccionado no existe.');
        }

        var nextShipped = existing.shippedDate;
        if ((newStatus == 'in_transit' || newStatus == 'delivered') &&
            nextShipped == null) {
          nextShipped = now;
        }
        final nextDelivered = newStatus == 'delivered'
            ? now
            : existing.deliveredDate;

        await (db.update(db.shipments)..where(
              (s) =>
                  s.id.equals(shipmentId) &
                  s.profileId.equals(profileId) &
                  s.deletedAt.isNull(),
            ))
            .write(
              ShipmentsCompanion(
                status: Value(newStatus),
                updatedAt: Value(now),
                shippedDate: Value(nextShipped),
                deliveredDate: Value(nextDelivered),
              ),
            );

        final encryptedNote = await _encryptNullable(note);
        await db
            .into(db.shipmentEvents)
            .insert(
              ShipmentEventsCompanion.insert(
                shipmentId: shipmentId,
                uuid: _generateUuid(),
                status: newStatus,
                encryptedNote: Value(encryptedNote),
                createdAt: Value(now),
              ),
            );
      });
    }, fallbackMessage: 'No se pudo actualizar el estado del envío.');
  }

  Future<void> deleteShipment(int shipmentId) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.shipments)..where(
                (s) =>
                    s.id.equals(shipmentId) &
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El envío seleccionado no existe.');
      }
      final now = _now();
      await (db.update(db.shipments)..where(
            (s) =>
                s.id.equals(shipmentId) &
                s.profileId.equals(profileId) &
                s.deletedAt.isNull(),
          ))
          .write(
            ShipmentsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
          );
    }, fallbackMessage: 'No se pudo eliminar el envío.');
  }

  Future<List<ShipmentView>> shipmentsBySale(int saleId) {
    return _guarded(() async {
      final profileId = _profileId;
      final rows =
          await (db.select(db.shipments)
                ..where(
                  (s) =>
                      s.profileId.equals(profileId) &
                      s.saleId.equals(saleId) &
                      s.deletedAt.isNull(),
                )
                ..orderBy([
                  (s) => OrderingTerm.desc(s.createdAt),
                  (s) => OrderingTerm.desc(s.id),
                ]))
              .get();
      return _buildShipmentViews(profileId, rows);
    }, fallbackMessage: 'No se pudieron cargar los envíos de la venta.');
  }

  // ---------------------------------------------------------------------------
  // REPORTES DE NEGOCIO (fase 7.3)
  // ---------------------------------------------------------------------------

  Future<Map<int, ({int quantity, int revenue})>> _productSalesAggregates(
    int profileId, {
    DateTime? from,
    DateTime? to,
  }) async {
    final fromLocal = from?.toLocal();
    final toLocal = to?.toLocal();
    final salesQuery = db.select(db.sales)
      ..where((s) {
        Expression<bool> expr =
            s.profileId.equals(profileId) & s.deletedAt.isNull();
        if (fromLocal != null) {
          expr = expr & s.date.isBiggerOrEqualValue(fromLocal);
        }
        if (toLocal != null) {
          expr = expr & s.date.isSmallerThanValue(toLocal);
        }
        return expr;
      });
    final salesRows = await salesQuery.get();
    if (salesRows.isEmpty) return const {};
    final saleIds = salesRows.map((s) => s.id).toList(growable: false);
    final lines = await (db.select(
      db.saleLines,
    )..where((l) => l.saleId.isIn(saleIds) & l.deletedAt.isNull())).get();
    final agg = <int, ({int quantity, int revenue})>{};
    for (final line in lines) {
      final prev = agg[line.productId] ?? (quantity: 0, revenue: 0);
      agg[line.productId] = (
        quantity: prev.quantity + line.quantity,
        revenue: prev.revenue + line.lineTotalCents,
      );
    }
    return agg;
  }

  Future<Map<int, String>> _productNamesByIds(
    int profileId,
    Set<int> productIds,
  ) async {
    if (productIds.isEmpty) return const {};
    final rows =
        await (db.select(db.products)..where(
              (p) => p.profileId.equals(profileId) & p.id.isIn(productIds),
            ))
            .get();
    final names = <int, String>{};
    for (final row in rows) {
      final decoded = await _decryptTextSafe(
        row.encryptedName,
        field: 'product.encryptedName',
        uuid: row.uuid,
      );
      names[row.id] = decoded.text;
    }
    return names;
  }

  Future<
    List<
      ({int productId, String productName, int quantitySold, int revenueCents})
    >
  >
  topProductsByRevenue({DateTime? from, DateTime? to, int limit = 10}) {
    return _guarded(
      () async {
        if (limit <= 0) {
          throw const ProfileException(
            'El límite de productos debe ser mayor que cero.',
          );
        }
        final profileId = _profileId;
        final agg = await _productSalesAggregates(
          profileId,
          from: from,
          to: to,
        );
        final names = await _productNamesByIds(profileId, agg.keys.toSet());
        final items = [
          for (final entry in agg.entries)
            (
              productId: entry.key,
              productName: names[entry.key] ?? 'Producto no disponible',
              quantitySold: entry.value.quantity,
              revenueCents: entry.value.revenue,
            ),
        ];
        items.sort((a, b) {
          final byRevenue = b.revenueCents.compareTo(a.revenueCents);
          if (byRevenue != 0) return byRevenue;
          final byQty = b.quantitySold.compareTo(a.quantitySold);
          if (byQty != 0) return byQty;
          return a.productId.compareTo(b.productId);
        });
        return items.take(limit).toList(growable: false);
      },
      fallbackMessage: 'No se pudieron calcular los productos top por ingreso.',
    );
  }

  Future<
    List<
      ({int productId, String productName, int quantitySold, int revenueCents})
    >
  >
  topProductsByQuantity({DateTime? from, DateTime? to, int limit = 10}) {
    return _guarded(
      () async {
        if (limit <= 0) {
          throw const ProfileException(
            'El límite de productos debe ser mayor que cero.',
          );
        }
        final profileId = _profileId;
        final agg = await _productSalesAggregates(
          profileId,
          from: from,
          to: to,
        );
        final names = await _productNamesByIds(profileId, agg.keys.toSet());
        final items = [
          for (final entry in agg.entries)
            (
              productId: entry.key,
              productName: names[entry.key] ?? 'Producto no disponible',
              quantitySold: entry.value.quantity,
              revenueCents: entry.value.revenue,
            ),
        ];
        items.sort((a, b) {
          final byQty = b.quantitySold.compareTo(a.quantitySold);
          if (byQty != 0) return byQty;
          final byRevenue = b.revenueCents.compareTo(a.revenueCents);
          if (byRevenue != 0) return byRevenue;
          return a.productId.compareTo(b.productId);
        });
        return items.take(limit).toList(growable: false);
      },
      fallbackMessage:
          'No se pudieron calcular los productos top por cantidad.',
    );
  }

  /// Márgenes por producto activo usando el `costCents` ACTUAL del producto
  /// (no el costo histórico de la línea de venta). Limitación documentada.
  Future<
    List<
      ({
        int productId,
        String productName,
        int costCents,
        int priceCents,
        double unitMarginPercent,
        int soldQuantity,
        int totalRevenueCents,
        int estimatedMarginCents,
      })
    >
  >
  productMargins({DateTime? from, DateTime? to}) {
    return _guarded(() async {
      final profileId = _profileId;
      final productRows =
          await (db.select(db.products)..where(
                (p) =>
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull() &
                    p.isActive.equals(true),
              ))
              .get();
      final agg = await _productSalesAggregates(profileId, from: from, to: to);
      final result =
          <
            ({
              int productId,
              String productName,
              int costCents,
              int priceCents,
              double unitMarginPercent,
              int soldQuantity,
              int totalRevenueCents,
              int estimatedMarginCents,
            })
          >[];
      for (final product in productRows) {
        final decodedName = await _decryptTextSafe(
          product.encryptedName,
          field: 'product.encryptedName',
          uuid: product.uuid,
        );
        final name = decodedName.text;
        final sold = agg[product.id] ?? (quantity: 0, revenue: 0);
        final unitMarginPercent = product.priceCents > 0
            ? ((product.priceCents - product.costCents) / product.priceCents) *
                  100.0
            : 0.0;
        final estimatedMargin =
            sold.revenue - sold.quantity * product.costCents;
        result.add((
          productId: product.id,
          productName: name,
          costCents: product.costCents,
          priceCents: product.priceCents,
          unitMarginPercent: unitMarginPercent,
          soldQuantity: sold.quantity,
          totalRevenueCents: sold.revenue,
          estimatedMarginCents: estimatedMargin,
        ));
      }
      result.sort((a, b) {
        final byMargin = b.unitMarginPercent.compareTo(a.unitMarginPercent);
        if (byMargin != 0) return byMargin;
        final byRevenue = b.totalRevenueCents.compareTo(a.totalRevenueCents);
        if (byRevenue != 0) return byRevenue;
        return a.productId.compareTo(b.productId);
      });
      return result;
    }, fallbackMessage: 'No se pudieron calcular los márgenes por producto.');
  }

  /// Utilidad mensual cash-basis: ventas y compras del mes (no COGS).
  Future<
    List<
      ({String monthKey, int salesCents, int purchasesCents, int profitCents})
    >
  >
  monthlyProfit({int months = 6, DateTime? now}) {
    return _guarded(() async {
      if (months <= 0) {
        throw const ProfileException(
          'La cantidad de meses debe ser mayor que cero.',
        );
      }
      final profileId = _profileId;
      final today = (now ?? DateTime.now()).toLocal();
      final keys = <String>[];
      final salesByMonth = <String, int>{};
      final purchasesByMonth = <String, int>{};
      for (var offset = months - 1; offset >= 0; offset--) {
        final monthDate = DateTime(today.year, today.month - offset, 1);
        final key = _periodKeyFor(monthDate);
        keys.add(key);
        salesByMonth[key] = 0;
        purchasesByMonth[key] = 0;
      }
      final from = DateTime(today.year, today.month - (months - 1), 1);
      final to = DateTime(today.year, today.month + 1, 1);

      final salesRows =
          await (db.select(db.sales)..where(
                (s) =>
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull() &
                    s.date.isBiggerOrEqualValue(from) &
                    s.date.isSmallerThanValue(to),
              ))
              .get();
      for (final row in salesRows) {
        final key = _periodKeyFor(row.date);
        if (!salesByMonth.containsKey(key)) continue;
        salesByMonth[key] = salesByMonth[key]! + row.totalCents;
      }

      final purchaseRows =
          await (db.select(db.purchases)..where(
                (p) =>
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull() &
                    p.date.isBiggerOrEqualValue(from) &
                    p.date.isSmallerThanValue(to),
              ))
              .get();
      for (final row in purchaseRows) {
        final key = _periodKeyFor(row.date);
        if (!purchasesByMonth.containsKey(key)) continue;
        purchasesByMonth[key] = purchasesByMonth[key]! + row.totalCents;
      }

      return [
        for (final key in keys)
          (
            monthKey: key,
            salesCents: salesByMonth[key] ?? 0,
            purchasesCents: purchasesByMonth[key] ?? 0,
            profitCents:
                (salesByMonth[key] ?? 0) - (purchasesByMonth[key] ?? 0),
          ),
      ];
    }, fallbackMessage: 'No se pudo calcular la utilidad mensual.');
  }

  Future<
    List<
      ({int customerId, String customerName, int orderCount, int revenueCents})
    >
  >
  topCustomersByRevenue({DateTime? from, DateTime? to, int limit = 10}) {
    return _guarded(() async {
      if (limit <= 0) {
        throw const ProfileException(
          'El límite de clientes debe ser mayor que cero.',
        );
      }
      final profileId = _profileId;
      final fromLocal = from?.toLocal();
      final toLocal = to?.toLocal();
      final salesRows =
          await (db.select(db.sales)..where((s) {
                Expression<bool> expr =
                    s.profileId.equals(profileId) &
                    s.deletedAt.isNull() &
                    s.customerId.isNotNull();
                if (fromLocal != null) {
                  expr = expr & s.date.isBiggerOrEqualValue(fromLocal);
                }
                if (toLocal != null) {
                  expr = expr & s.date.isSmallerThanValue(toLocal);
                }
                return expr;
              }))
              .get();
      if (salesRows.isEmpty) return const [];
      final agg = <int, ({int orderCount, int revenue})>{};
      for (final sale in salesRows) {
        final customerId = sale.customerId;
        if (customerId == null) continue;
        final prev = agg[customerId] ?? (orderCount: 0, revenue: 0);
        agg[customerId] = (
          orderCount: prev.orderCount + 1,
          revenue: prev.revenue + sale.totalCents,
        );
      }
      if (agg.isEmpty) return const [];

      final customerRows =
          await (db.select(db.customers)..where(
                (c) =>
                    c.profileId.equals(profileId) &
                    c.id.isIn(agg.keys.toList()),
              ))
              .get();
      final names = <int, String>{};
      for (final customer in customerRows) {
        final decoded = await _decryptTextSafe(
          customer.encryptedName,
          field: 'customer.encryptedName',
          uuid: customer.uuid,
        );
        names[customer.id] = decoded.text;
      }
      final items = [
        for (final entry in agg.entries)
          (
            customerId: entry.key,
            customerName: names[entry.key] ?? 'Cliente no disponible',
            orderCount: entry.value.orderCount,
            revenueCents: entry.value.revenue,
          ),
      ];
      items.sort((a, b) {
        final byRevenue = b.revenueCents.compareTo(a.revenueCents);
        if (byRevenue != 0) return byRevenue;
        final byOrders = b.orderCount.compareTo(a.orderCount);
        if (byOrders != 0) return byOrders;
        return a.customerId.compareTo(b.customerId);
      });
      return items.take(limit).toList(growable: false);
    }, fallbackMessage: 'No se pudieron calcular los clientes top.');
  }

  Future<List<ProductView>> slowMovingProducts({
    int days = 30,
    int limit = 20,
  }) {
    return _guarded(
      () async {
        if (days <= 0) {
          throw const ProfileException(
            'La cantidad de días debe ser mayor que cero.',
          );
        }
        if (limit <= 0) {
          throw const ProfileException(
            'El límite de productos debe ser mayor que cero.',
          );
        }
        final profileId = _profileId;
        final cutoff = _now().subtract(Duration(days: days));
        final recentSales =
            await (db.select(db.sales)..where(
                  (s) =>
                      s.profileId.equals(profileId) &
                      s.deletedAt.isNull() &
                      s.date.isBiggerOrEqualValue(cutoff),
                ))
                .get();
        final soldRecently = <int>{};
        if (recentSales.isNotEmpty) {
          final saleIds = recentSales.map((s) => s.id).toList(growable: false);
          final lines = await (db.select(
            db.saleLines,
          )..where((l) => l.saleId.isIn(saleIds) & l.deletedAt.isNull())).get();
          for (final line in lines) {
            soldRecently.add(line.productId);
          }
        }

        final productRows =
            await (db.select(db.products)..where(
                  (p) =>
                      p.profileId.equals(profileId) &
                      p.deletedAt.isNull() &
                      p.isActive.equals(true),
                ))
                .get();
        final views = await _buildProductViews(profileId, productRows);
        final result = views
            .where((p) => p.currentStock > 0 && !soldRecently.contains(p.id))
            .toList(growable: true);
        result.sort((a, b) {
          final byStock = b.currentStock.compareTo(a.currentStock);
          if (byStock != 0) return byStock;
          final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          if (byName != 0) return byName;
          return a.id.compareTo(b.id);
        });
        return result.take(limit).toList(growable: false);
      },
      fallbackMessage: 'No se pudieron calcular los productos sin movimiento.',
    );
  }

  // ---------------------------------------------------------------------------
  // METAS DE AHORRO (fase 8b)
  // ---------------------------------------------------------------------------

  Future<void> _ensureSavingsBankValid(int? bankId, int profileId) async {
    if (bankId == null) return;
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
        'La cuenta seleccionada para la meta no existe.',
      );
    }
  }

  Future<List<SavingsGoalView>> _buildSavingsGoalViews(
    int profileId,
    List<SavingsGoal> rows,
  ) async {
    if (rows.isEmpty) return const [];

    final contributionRows =
        await (db.select(db.savingsContributions)..where(
              (c) => c.profileId.equals(profileId) & c.deletedAt.isNull(),
            ))
            .get();
    final totalsByGoal = <int, int>{};
    for (final contribution in contributionRows) {
      totalsByGoal[contribution.goalId] =
          (totalsByGoal[contribution.goalId] ?? 0) + contribution.amountCents;
    }

    final bankRows = await (db.select(
      db.banks,
    )..where((b) => b.profileId.equals(profileId))).get();
    final bankNames = <int, String>{};
    for (final bank in bankRows) {
      final decoded = await _decryptTextSafe(
        bank.encryptedName,
        field: 'bank.encryptedName',
        uuid: bank.uuid,
      );
      bankNames[bank.id] = decoded.text;
    }

    final views = <SavingsGoalView>[];
    for (final row in rows) {
      final name = await _decryptTextSafe(
        row.encryptedName,
        field: 'savings_goal.encryptedName',
        uuid: row.uuid,
      );
      final notes = await _decryptNullableSafe(
        row.encryptedNotes,
        field: 'savings_goal.encryptedNotes',
        uuid: row.uuid,
      );
      views.add(
        SavingsGoalView(
          id: row.id,
          uuid: row.uuid,
          name: name.text,
          notes: notes.text,
          targetCents: row.targetCents,
          currentCents: totalsByGoal[row.id] ?? 0,
          bankId: row.bankId,
          bankName: row.bankId == null ? null : bankNames[row.bankId],
          deadline: row.deadline,
          isActive: row.isActive,
          createdAt: row.createdAt,
          decryptionFailed: name.failed || notes.failed,
        ),
      );
    }
    views.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      final byCreated = b.createdAt.compareTo(a.createdAt);
      if (byCreated != 0) return byCreated;
      return b.id.compareTo(a.id);
    });
    return views;
  }

  /// Lista las metas de ahorro del perfil. Excluye soft-deleted; por defecto
  /// también las inactivas.
  Future<({List<SavingsGoalView> items, bool hasMore})> listSavingsGoals({
    bool includeInactive = false,
    int limit = 50,
    int offset = 0,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validatePageArgs(limit, offset);
      final query = db.select(db.savingsGoals)
        ..where((g) {
          Expression<bool> expr =
              g.profileId.equals(profileId) & g.deletedAt.isNull();
          if (!includeInactive) {
            expr = expr & g.isActive.equals(true);
          }
          return expr;
        })
        ..orderBy([
          (g) => OrderingTerm.desc(g.isActive),
          (g) => OrderingTerm.desc(g.createdAt),
          (g) => OrderingTerm.desc(g.id),
        ])
        ..limit(limit + 1, offset: offset);
      final rows = await query.get();
      final hasMore = rows.length > limit;
      final pageRows = hasMore
          ? rows.take(limit).toList(growable: false)
          : rows;
      final views = await _buildSavingsGoalViews(profileId, pageRows);
      return (items: views, hasMore: hasMore);
    }, fallbackMessage: 'No se pudieron cargar las metas de ahorro.');
  }

  Future<SavingsGoalView?> getSavingsGoal(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final row =
          await (db.select(db.savingsGoals)..where(
                (g) =>
                    g.id.equals(id) &
                    g.profileId.equals(profileId) &
                    g.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) return null;
      final views = await _buildSavingsGoalViews(profileId, [row]);
      return views.isEmpty ? null : views.single;
    }, fallbackMessage: 'No se pudo cargar la meta de ahorro.');
  }

  Future<int> createSavingsGoal({
    required String name,
    String? notes,
    required int targetCents,
    int? bankId,
    DateTime? deadline,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final trimmedName = name.trim();
      if (trimmedName.isEmpty) {
        throw const ProfileException(
          'Ingresa un nombre para la meta de ahorro.',
        );
      }
      if (targetCents <= 0) {
        throw const ProfileException(
          'El monto objetivo debe ser mayor que cero.',
        );
      }
      await _ensureSavingsBankValid(bankId, profileId);
      final encryptedName = await session.encryptString(trimmedName);
      final encryptedNotes = await _encryptNullable(notes);
      final now = _now();
      return db
          .into(db.savingsGoals)
          .insert(
            SavingsGoalsCompanion.insert(
              profileId: profileId,
              uuid: _generateUuid(),
              encryptedName: encryptedName,
              encryptedNotes: Value(encryptedNotes),
              targetCents: targetCents,
              bankId: Value(bankId),
              deadline: Value(deadline),
              isActive: const Value(true),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo crear la meta de ahorro.');
  }

  Future<void> updateSavingsGoal(
    int id, {
    String? name,
    String? notes,
    bool clearNotes = false,
    int? targetCents,
    int? bankId,
    bool clearBankId = false,
    DateTime? deadline,
    bool clearDeadline = false,
    bool? isActive,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.savingsGoals)..where(
                (g) =>
                    g.id.equals(id) &
                    g.profileId.equals(profileId) &
                    g.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException(
          'La meta de ahorro seleccionada no existe.',
        );
      }

      var nextEncryptedName = existing.encryptedName;
      if (name != null) {
        final trimmed = name.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException(
            'El nombre de la meta no puede estar vacío.',
          );
        }
        nextEncryptedName = await session.encryptString(trimmed);
      }
      if (targetCents != null && targetCents <= 0) {
        throw const ProfileException(
          'El monto objetivo debe ser mayor que cero.',
        );
      }
      final nextBankId = clearBankId ? null : (bankId ?? existing.bankId);
      await _ensureSavingsBankValid(nextBankId, profileId);

      final nextNotes = clearNotes
          ? null
          : (notes != null
                ? await _encryptNullable(notes)
                : existing.encryptedNotes);
      final nextDeadline = clearDeadline
          ? null
          : (deadline ?? existing.deadline);

      await (db.update(db.savingsGoals)..where(
            (g) =>
                g.id.equals(id) &
                g.profileId.equals(profileId) &
                g.deletedAt.isNull(),
          ))
          .write(
            SavingsGoalsCompanion(
              encryptedName: Value(nextEncryptedName),
              encryptedNotes: Value(nextNotes),
              targetCents: Value(targetCents ?? existing.targetCents),
              bankId: Value(nextBankId),
              deadline: Value(nextDeadline),
              isActive: Value(isActive ?? existing.isActive),
              updatedAt: Value(_now()),
            ),
          );
    }, fallbackMessage: 'No se pudo actualizar la meta de ahorro.');
  }

  Future<void> setSavingsGoalActive(int id, bool active) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.savingsGoals)..where(
                (g) =>
                    g.id.equals(id) &
                    g.profileId.equals(profileId) &
                    g.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException(
          'La meta de ahorro seleccionada no existe.',
        );
      }
      await (db.update(db.savingsGoals)..where(
            (g) =>
                g.id.equals(id) &
                g.profileId.equals(profileId) &
                g.deletedAt.isNull(),
          ))
          .write(
            SavingsGoalsCompanion(
              isActive: Value(active),
              updatedAt: Value(_now()),
            ),
          );
    }, fallbackMessage: 'No se pudo actualizar el estado de la meta.');
  }

  Future<void> deleteSavingsGoal(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.savingsGoals)..where(
                (g) =>
                    g.id.equals(id) &
                    g.profileId.equals(profileId) &
                    g.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException(
          'La meta de ahorro seleccionada no existe.',
        );
      }
      final now = _now();
      await (db.update(
        db.savingsGoals,
      )..where((g) => g.id.equals(id) & g.profileId.equals(profileId))).write(
        SavingsGoalsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    }, fallbackMessage: 'No se pudo eliminar la meta de ahorro.');
  }

  Future<List<SavingsContributionView>> listSavingsContributions(int goalId) {
    return _guarded(() async {
      final profileId = _profileId;
      final goal =
          await (db.select(db.savingsGoals)..where(
                (g) =>
                    g.id.equals(goalId) &
                    g.profileId.equals(profileId) &
                    g.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (goal == null) {
        throw const ProfileException(
          'La meta de ahorro seleccionada no existe.',
        );
      }
      final rows =
          await (db.select(db.savingsContributions)
                ..where(
                  (c) =>
                      c.profileId.equals(profileId) &
                      c.goalId.equals(goalId) &
                      c.deletedAt.isNull(),
                )
                ..orderBy([
                  (c) => OrderingTerm.desc(c.date),
                  (c) => OrderingTerm.desc(c.id),
                ]))
              .get();
      final views = <SavingsContributionView>[];
      for (final row in rows) {
        final note = await _decryptNullableSafe(
          row.encryptedNote,
          field: 'savings_contribution.encryptedNote',
          uuid: row.uuid,
        );
        views.add(
          SavingsContributionView(
            id: row.id,
            uuid: row.uuid,
            goalId: row.goalId,
            amountCents: row.amountCents,
            date: row.date,
            note: note.text,
            decryptionFailed: note.failed,
          ),
        );
      }
      return views;
    }, fallbackMessage: 'No se pudieron cargar los aportes de la meta.');
  }

  Future<int> addSavingsContribution({
    required int goalId,
    required int amountCents,
    DateTime? date,
    String? note,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final goal =
          await (db.select(db.savingsGoals)..where(
                (g) =>
                    g.id.equals(goalId) &
                    g.profileId.equals(profileId) &
                    g.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (goal == null) {
        throw const ProfileException(
          'La meta de ahorro seleccionada no existe.',
        );
      }
      if (amountCents == 0) {
        throw const ProfileException(
          'El monto del aporte o retiro no puede ser cero.',
        );
      }
      final encryptedNote = await _encryptNullable(note);
      final now = _now();
      return db
          .into(db.savingsContributions)
          .insert(
            SavingsContributionsCompanion.insert(
              profileId: profileId,
              uuid: _generateUuid(),
              goalId: goalId,
              amountCents: amountCents,
              date: date ?? now,
              encryptedNote: Value(encryptedNote),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo registrar el aporte a la meta.');
  }

  Future<void> deleteSavingsContribution(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.savingsContributions)..where(
                (c) =>
                    c.id.equals(id) &
                    c.profileId.equals(profileId) &
                    c.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El aporte seleccionado no existe.');
      }
      final now = _now();
      await (db.update(
        db.savingsContributions,
      )..where((c) => c.id.equals(id) & c.profileId.equals(profileId))).write(
        SavingsContributionsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    }, fallbackMessage: 'No se pudo eliminar el aporte de la meta.');
  }

  // ---------------------------------------------------------------------------
  // DEUDAS Y PRÉSTAMOS (fase 8c)
  // ---------------------------------------------------------------------------

  void _validateDebtDirection(String direction) {
    if (direction != 'owed_to_me' && direction != 'i_owe') {
      throw const ProfileException(
        'La dirección de la deuda debe ser "me deben" o "debo".',
      );
    }
  }

  Future<List<DebtView>> _buildDebtViews(int profileId, List<Debt> rows) async {
    if (rows.isEmpty) return const [];

    final paymentRows =
        await (db.select(db.debtPayments)..where(
              (p) => p.profileId.equals(profileId) & p.deletedAt.isNull(),
            ))
            .get();
    final totalsByDebt = <int, int>{};
    for (final payment in paymentRows) {
      totalsByDebt[payment.debtId] =
          (totalsByDebt[payment.debtId] ?? 0) + payment.amountCents;
    }

    final views = <DebtView>[];
    for (final row in rows) {
      final counterparty = await _decryptTextSafe(
        row.encryptedCounterparty,
        field: 'debt.encryptedCounterparty',
        uuid: row.uuid,
      );
      final notes = await _decryptNullableSafe(
        row.encryptedNotes,
        field: 'debt.encryptedNotes',
        uuid: row.uuid,
      );
      views.add(
        DebtView(
          id: row.id,
          uuid: row.uuid,
          counterparty: counterparty.text,
          notes: notes.text,
          direction: row.direction,
          principalCents: row.principalCents,
          totalPaidCents: totalsByDebt[row.id] ?? 0,
          date: row.date,
          dueDate: row.dueDate,
          isActive: row.isActive,
          createdAt: row.createdAt,
          decryptionFailed: counterparty.failed || notes.failed,
        ),
      );
    }
    views.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      final byCreated = b.createdAt.compareTo(a.createdAt);
      if (byCreated != 0) return byCreated;
      return b.id.compareTo(a.id);
    });
    return views;
  }

  /// Lista las deudas del perfil. Excluye soft-deleted; por defecto también
  /// las inactivas. Opcionalmente filtra por dirección.
  Future<({List<DebtView> items, bool hasMore})> listDebts({
    bool includeInactive = false,
    String? direction,
    int limit = 50,
    int offset = 0,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      if (direction != null) _validateDebtDirection(direction);
      _validatePageArgs(limit, offset);
      final query = db.select(db.debts)
        ..where((d) {
          Expression<bool> expr =
              d.profileId.equals(profileId) & d.deletedAt.isNull();
          if (!includeInactive) {
            expr = expr & d.isActive.equals(true);
          }
          if (direction != null) {
            expr = expr & d.direction.equals(direction);
          }
          return expr;
        })
        ..orderBy([
          (d) => OrderingTerm.desc(d.isActive),
          (d) => OrderingTerm.desc(d.createdAt),
          (d) => OrderingTerm.desc(d.id),
        ])
        ..limit(limit + 1, offset: offset);
      final rows = await query.get();
      final hasMore = rows.length > limit;
      final pageRows = hasMore
          ? rows.take(limit).toList(growable: false)
          : rows;
      final views = await _buildDebtViews(profileId, pageRows);
      return (items: views, hasMore: hasMore);
    }, fallbackMessage: 'No se pudieron cargar las deudas.');
  }

  Future<DebtView?> getDebt(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final row =
          await (db.select(db.debts)..where(
                (d) =>
                    d.id.equals(id) &
                    d.profileId.equals(profileId) &
                    d.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) return null;
      final views = await _buildDebtViews(profileId, [row]);
      return views.isEmpty ? null : views.single;
    }, fallbackMessage: 'No se pudo cargar la deuda.');
  }

  Future<int> createDebt({
    required String counterparty,
    String? notes,
    required String direction,
    required int principalCents,
    DateTime? date,
    DateTime? dueDate,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      _validateDebtDirection(direction);
      final trimmedCounterparty = counterparty.trim();
      if (trimmedCounterparty.isEmpty) {
        throw const ProfileException(
          'Ingresa un nombre para la deuda o préstamo.',
        );
      }
      if (principalCents <= 0) {
        throw const ProfileException(
          'El monto principal debe ser mayor que cero.',
        );
      }
      final encryptedCounterparty = await session.encryptString(
        trimmedCounterparty,
      );
      final encryptedNotes = await _encryptNullable(notes);
      final now = _now();
      return db
          .into(db.debts)
          .insert(
            DebtsCompanion.insert(
              profileId: profileId,
              uuid: _generateUuid(),
              encryptedCounterparty: encryptedCounterparty,
              encryptedNotes: Value(encryptedNotes),
              direction: direction,
              principalCents: principalCents,
              date: date ?? now,
              dueDate: Value(dueDate),
              isActive: const Value(true),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo crear la deuda.');
  }

  Future<void> updateDebt(
    int id, {
    String? counterparty,
    String? notes,
    bool clearNotes = false,
    String? direction,
    int? principalCents,
    DateTime? date,
    DateTime? dueDate,
    bool clearDueDate = false,
    bool? isActive,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.debts)..where(
                (d) =>
                    d.id.equals(id) &
                    d.profileId.equals(profileId) &
                    d.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La deuda seleccionada no existe.');
      }

      var nextEncryptedCounterparty = existing.encryptedCounterparty;
      if (counterparty != null) {
        final trimmed = counterparty.trim();
        if (trimmed.isEmpty) {
          throw const ProfileException(
            'El nombre de la deuda no puede estar vacío.',
          );
        }
        nextEncryptedCounterparty = await session.encryptString(trimmed);
      }
      if (direction != null) _validateDebtDirection(direction);
      if (principalCents != null && principalCents <= 0) {
        throw const ProfileException(
          'El monto principal debe ser mayor que cero.',
        );
      }
      final nextNotes = clearNotes
          ? null
          : (notes != null
                ? await _encryptNullable(notes)
                : existing.encryptedNotes);
      final nextDueDate = clearDueDate ? null : (dueDate ?? existing.dueDate);

      await (db.update(db.debts)..where(
            (d) =>
                d.id.equals(id) &
                d.profileId.equals(profileId) &
                d.deletedAt.isNull(),
          ))
          .write(
            DebtsCompanion(
              encryptedCounterparty: Value(nextEncryptedCounterparty),
              encryptedNotes: Value(nextNotes),
              direction: Value(direction ?? existing.direction),
              principalCents: Value(principalCents ?? existing.principalCents),
              date: Value(date ?? existing.date),
              dueDate: Value(nextDueDate),
              isActive: Value(isActive ?? existing.isActive),
              updatedAt: Value(_now()),
            ),
          );
    }, fallbackMessage: 'No se pudo actualizar la deuda.');
  }

  Future<void> setDebtActive(int id, bool active) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.debts)..where(
                (d) =>
                    d.id.equals(id) &
                    d.profileId.equals(profileId) &
                    d.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La deuda seleccionada no existe.');
      }
      await (db.update(db.debts)..where(
            (d) =>
                d.id.equals(id) &
                d.profileId.equals(profileId) &
                d.deletedAt.isNull(),
          ))
          .write(
            DebtsCompanion(isActive: Value(active), updatedAt: Value(_now())),
          );
    }, fallbackMessage: 'No se pudo actualizar el estado de la deuda.');
  }

  Future<void> deleteDebt(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.debts)..where(
                (d) =>
                    d.id.equals(id) &
                    d.profileId.equals(profileId) &
                    d.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('La deuda seleccionada no existe.');
      }
      final now = _now();
      await (db.update(db.debts)
            ..where((d) => d.id.equals(id) & d.profileId.equals(profileId)))
          .write(DebtsCompanion(deletedAt: Value(now), updatedAt: Value(now)));
    }, fallbackMessage: 'No se pudo eliminar la deuda.');
  }

  Future<List<DebtPaymentView>> listDebtPayments(int debtId) {
    return _guarded(() async {
      final profileId = _profileId;
      final debt =
          await (db.select(db.debts)..where(
                (d) =>
                    d.id.equals(debtId) &
                    d.profileId.equals(profileId) &
                    d.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (debt == null) {
        throw const ProfileException('La deuda seleccionada no existe.');
      }
      final rows =
          await (db.select(db.debtPayments)
                ..where(
                  (p) =>
                      p.profileId.equals(profileId) &
                      p.debtId.equals(debtId) &
                      p.deletedAt.isNull(),
                )
                ..orderBy([
                  (p) => OrderingTerm.desc(p.date),
                  (p) => OrderingTerm.desc(p.id),
                ]))
              .get();
      final views = <DebtPaymentView>[];
      for (final row in rows) {
        final note = await _decryptNullableSafe(
          row.encryptedNote,
          field: 'debt_payment.encryptedNote',
          uuid: row.uuid,
        );
        views.add(
          DebtPaymentView(
            id: row.id,
            uuid: row.uuid,
            debtId: row.debtId,
            amountCents: row.amountCents,
            date: row.date,
            note: note.text,
            transactionId: row.transactionId,
            decryptionFailed: note.failed,
          ),
        );
      }
      return views;
    }, fallbackMessage: 'No se pudieron cargar los pagos de la deuda.');
  }

  Future<int> addDebtPayment({
    required int debtId,
    required int amountCents,
    DateTime? date,
    String? note,
    int? transactionId,
  }) {
    return _guarded(() async {
      final profileId = _profileId;
      final debt =
          await (db.select(db.debts)..where(
                (d) =>
                    d.id.equals(debtId) &
                    d.profileId.equals(profileId) &
                    d.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (debt == null) {
        throw const ProfileException('La deuda seleccionada no existe.');
      }
      if (amountCents <= 0) {
        throw const ProfileException(
          'El monto del pago debe ser mayor que cero.',
        );
      }
      if (transactionId != null) {
        final tx =
            await (db.select(db.transactions)..where(
                  (t) =>
                      t.id.equals(transactionId) &
                      t.profileId.equals(profileId) &
                      t.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (tx == null) {
          throw const ProfileException('El movimiento vinculado no existe.');
        }
      }
      final encryptedNote = await _encryptNullable(note);
      final now = _now();
      return db
          .into(db.debtPayments)
          .insert(
            DebtPaymentsCompanion.insert(
              profileId: profileId,
              uuid: _generateUuid(),
              debtId: debtId,
              amountCents: amountCents,
              date: date ?? now,
              encryptedNote: Value(encryptedNote),
              transactionId: Value(transactionId),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }, fallbackMessage: 'No se pudo registrar el pago de la deuda.');
  }

  Future<void> deleteDebtPayment(int id) {
    return _guarded(() async {
      final profileId = _profileId;
      final existing =
          await (db.select(db.debtPayments)..where(
                (p) =>
                    p.id.equals(id) &
                    p.profileId.equals(profileId) &
                    p.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw const ProfileException('El pago seleccionado no existe.');
      }
      final now = _now();
      await (db.update(
        db.debtPayments,
      )..where((p) => p.id.equals(id) & p.profileId.equals(profileId))).write(
        DebtPaymentsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    }, fallbackMessage: 'No se pudo eliminar el pago de la deuda.');
  }

  // ---------------------------------------------------------------------------
  // SINCRONIZACIÓN (EXPORTAR / IMPORTAR .finanzas)
  // ---------------------------------------------------------------------------

  // TODO(fase-5-c2): purga periódica física de filas con deleted_at antiguo
  // (fuera del alcance de 5-C1). Mientras tanto las filas quedan como
  // tombstones para propagar la eliminación en la sincronización.

  Future<String> exportAll() {
    return _guarded(
      () => SyncService(db: db, session: session).exportAll(),
      fallbackMessage: 'No se pudieron exportar los datos.',
    );
  }

  Future<Uint8List> exportToEncryptedBytes() {
    return _guarded(
      () => SyncService(db: db, session: session).exportToEncryptedBytes(),
      fallbackMessage: 'No se pudo cifrar el archivo de exportación.',
    );
  }

  Future<ImportReport> importMerge(String json) {
    return _guarded(
      () => SyncService(db: db, session: session).importMerge(json),
      fallbackMessage: 'No se pudieron importar los datos.',
    );
  }

  Future<ImportReport> importFromEncryptedBytes(Uint8List bytes) {
    return _guarded(
      () =>
          SyncService(db: db, session: session).importFromEncryptedBytes(bytes),
      fallbackMessage: 'No se pudo descifrar el archivo .finanzas.',
    );
  }

  // ---------------------------------------------------------------------------
  // EXPORTAR / IMPORTAR EXCEL Y CSV
  // ---------------------------------------------------------------------------

  FinanceExportService _exportService() =>
      FinanceExportService(db: db, session: session);

  /// Genera un `.xlsx` con las hojas Movimientos, Por banco, Por categoría y
  /// Mensual para el rango `[from, to)`. Por defecto, últimos 12 meses.
  Future<Uint8List> exportToExcelBytes({DateTime? from, DateTime? to}) {
    return _guarded(
      () => _exportService().exportToExcelBytes(from: from, to: to),
      fallbackMessage: 'No se pudo generar el archivo de Excel.',
    );
  }

  /// Exporta los movimientos del rango `[from, to)` como CSV con BOM UTF-8.
  /// Por defecto, últimos 12 meses.
  Future<String> exportTransactionsToCsv({DateTime? from, DateTime? to}) {
    return _guarded(
      () => _exportService().exportTransactionsToCsv(from: from, to: to),
      fallbackMessage: 'No se pudo generar el archivo CSV.',
    );
  }

  /// Importa movimientos desde un CSV en la cuenta [bankId].
  ///
  /// Con [skipDuplicates] en `true` (por defecto, QA-2 B6), omite las filas
  /// cuya combinación `(fecha, tipo, monto, banco, descripción normalizada)` ya
  /// existe en la cuenta.
  Future<ImportReport> importTransactionsFromCsv(
    String csvString, {
    required int bankId,
    bool skipDuplicates = true,
  }) {
    return _guarded(
      () => _exportService().importTransactionsFromCsv(
        csvString,
        bankId: bankId,
        skipDuplicates: skipDuplicates,
      ),
      fallbackMessage: 'No se pudo importar el archivo CSV.',
    );
  }

  /// Tasas cacheadas normalizadas por 1 USD (QA-2 B12).
  Future<Map<String, double>> getCachedRates() {
    return _guarded(
      () => ExchangeRateService(db: db).loadCachedRates(),
      fallbackMessage: 'No se pudieron cargar las tasas de cambio.',
    );
  }

  /// Última fecha de actualización de tasas cacheadas (QA-2 B12).
  Future<DateTime?> getLastRateUpdate() {
    return _guarded(
      () => ExchangeRateService(db: db).lastFetchTime(),
      fallbackMessage: 'No se pudo leer la fecha de tasas de cambio.',
    );
  }

  /// Resumen de gastos hormiga del mes normalizado a la moneda preferida del
  /// perfil (QA-2 B9). Si falta la tasa de alguna moneda, marca
  /// `hasMissingRate = true` y devuelve `progress = null`.
  Future<
    ({
      String currency,
      int spentCents,
      int? budgetCents,
      double? progress,
      bool hasMissingRate,
      List<
        ({String currency, int spentCents, int? budgetCents, double? progress})
      >
      breakdown,
    })
  >
  antBudgetSummary(DateTime month, {Map<String, double>? ratesPerUsd}) {
    return _guarded(() async {
      final profileId = _profileId;
      final profile = await db.getProfileById(profileId);
      if (profile == null) {
        throw const ProfileException('El perfil seleccionado ya no existe.');
      }
      final preferred = profile.preferredCurrency.trim().toUpperCase();
      final budget = profile.monthlyAntBudgetCents;
      final breakdown = await db.antProgressByCurrency(profileId, month);
      final rates =
          ratesPerUsd ?? await ExchangeRateService(db: db).loadCachedRates();

      var spentTotalPreferred = 0;
      var hasMissingRate = false;
      for (final row in breakdown) {
        if (row.spentCents == 0) continue;
        final converted = convertCents(
          cents: row.spentCents,
          from: row.currency,
          to: preferred,
          ratesPerUsd: rates,
        );
        if (converted == null) {
          hasMissingRate = true;
        } else {
          spentTotalPreferred += converted;
        }
      }

      double? progress;
      if (!hasMissingRate && budget != null) {
        progress = budget <= 0
            ? (spentTotalPreferred == 0 ? 0.0 : 1.0)
            : spentTotalPreferred / budget;
      }

      return (
        currency: preferred,
        spentCents: spentTotalPreferred,
        budgetCents: budget,
        progress: progress,
        hasMissingRate: hasMissingRate,
        breakdown: breakdown,
      );
    }, fallbackMessage: 'No se pudo calcular el resumen de gastos hormiga.');
  }

  /// Cuenta las filas que se importarían del CSV sin modificar la BD
  /// (usado por la confirmación previa en la UI, QA-1 I4).
  Future<int> countCsvImportRows(String csvString) {
    return _guarded(
      () async => FinanceExportService.countCsvImportRows(csvString),
      fallbackMessage: 'El CSV no tiene el formato esperado',
    );
  }
}

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../../core/encryption/profile_session.dart';
import '../../core/sync/device_id.dart';
import '../profiles/profile_controller.dart';

/// Resultado de fusionar un archivo `.finanzas` o CSV con los datos actuales.
class ImportReport {
  final int inserted;
  final int updated;
  final int skipped;
  final int duplicateSkipped;
  final List<String> errors;

  const ImportReport({
    this.inserted = 0,
    this.updated = 0,
    this.skipped = 0,
    this.duplicateSkipped = 0,
    this.errors = const [],
  });

  @override
  String toString() =>
      'ImportReport(inserted: $inserted, updated: $updated, '
      'skipped: $skipped, errors: $errors)';
}

/// Exporta e importa los datos de un perfil con merge LWW por `updatedAt`.
///
/// El formato intercambiado (versión 1) no contiene IDs numéricos: todas las
/// referencias se resuelven por UUID. Los blobs cifrados se conservan tal cual
/// (base64) para no requerir la master key del dispositivo de origen.
class SyncService {
  final AppDatabase db;
  final ProfileSession session;

  SyncService({required this.db, required this.session});

  static const int formatVersion = 1;

  int _requireProfileId() {
    final id = session.profileId;
    if (session.isDisposed || id == null) {
      throw const ProfileException(
        'Debes desbloquear un perfil para realizar esta acción.',
      );
    }
    return id;
  }

  Future<Profile> _requireProfile(int profileId) async {
    final profile = await (db.select(
      db.profiles,
    )..where((p) => p.id.equals(profileId))).getSingleOrNull();
    if (profile == null) {
      throw const ProfileException('El perfil activo ya no existe.');
    }
    return profile;
  }

  // ---------------------------------------------------------------------------
  // EXPORTACIÓN
  // ---------------------------------------------------------------------------

  Future<String> exportAll() async {
    final profileId = _requireProfileId();
    final profile = await _requireProfile(profileId);

    final banks = await (db.select(
      db.banks,
    )..where((b) => b.profileId.equals(profileId))).get();
    final categories = await (db.select(
      db.categories,
    )..where((c) => c.profileId.equals(profileId))).get();
    final scheduledItems = await (db.select(
      db.scheduledItems,
    )..where((s) => s.profileId.equals(profileId))).get();
    final templates = await (db.select(
      db.templates,
    )..where((t) => t.profileId.equals(profileId))).get();
    final transactions = await (db.select(
      db.transactions,
    )..where((t) => t.profileId.equals(profileId))).get();
    final products = await (db.select(
      db.products,
    )..where((p) => p.profileId.equals(profileId))).get();
    final inventoryMovements = await (db.select(
      db.inventoryMovements,
    )..where((m) => m.profileId.equals(profileId))).get();
    final customers = await (db.select(
      db.customers,
    )..where((c) => c.profileId.equals(profileId))).get();
    final sales = await (db.select(
      db.sales,
    )..where((s) => s.profileId.equals(profileId))).get();
    final saleIds = sales.map((s) => s.id).toList(growable: false);
    final saleLines = saleIds.isEmpty
        ? const <SaleLine>[]
        : await (db.select(
            db.saleLines,
          )..where((l) => l.saleId.isIn(saleIds))).get();
    final suppliers = await (db.select(
      db.suppliers,
    )..where((s) => s.profileId.equals(profileId))).get();
    final purchases = await (db.select(
      db.purchases,
    )..where((p) => p.profileId.equals(profileId))).get();
    final purchaseIds = purchases.map((p) => p.id).toList(growable: false);
    final purchaseLines = purchaseIds.isEmpty
        ? const <PurchaseLine>[]
        : await (db.select(
            db.purchaseLines,
          )..where((l) => l.purchaseId.isIn(purchaseIds))).get();
    final shipments =
        await (db.select(db.shipments)..where(
              (s) => s.profileId.equals(profileId) & s.deletedAt.isNull(),
            ))
            .get();
    final shipmentIds = shipments.map((s) => s.id).toList(growable: false);
    final shipmentEvents = shipmentIds.isEmpty
        ? const <ShipmentEvent>[]
        : await (db.select(db.shipmentEvents)
                ..where((e) => e.shipmentId.isIn(shipmentIds))
                ..orderBy([
                  (e) => OrderingTerm.asc(e.createdAt),
                  (e) => OrderingTerm.asc(e.id),
                ]))
              .get();
    final savingsGoals = await (db.select(
      db.savingsGoals,
    )..where((g) => g.profileId.equals(profileId))).get();
    final savingsContributions = await (db.select(
      db.savingsContributions,
    )..where((c) => c.profileId.equals(profileId))).get();
    final debts = await (db.select(
      db.debts,
    )..where((d) => d.profileId.equals(profileId))).get();
    final debtPayments = await (db.select(
      db.debtPayments,
    )..where((p) => p.profileId.equals(profileId))).get();

    final bankUuidById = {for (final b in banks) b.id: b.uuid};
    final categoryUuidById = {for (final c in categories) c.id: c.uuid};
    final scheduledUuidById = {for (final s in scheduledItems) s.id: s.uuid};
    final productUuidById = {for (final p in products) p.id: p.uuid};
    final customerUuidById = {for (final c in customers) c.id: c.uuid};
    final saleUuidById = {for (final s in sales) s.id: s.uuid};
    final supplierUuidById = {for (final s in suppliers) s.id: s.uuid};
    final purchaseUuidById = {for (final p in purchases) p.id: p.uuid};
    final shipmentUuidById = {for (final s in shipments) s.id: s.uuid};
    final savingsGoalUuidById = {for (final g in savingsGoals) g.id: g.uuid};
    final debtUuidById = {for (final d in debts) d.id: d.uuid};
    final transactionUuidById = {for (final t in transactions) t.id: t.uuid};
    final deviceId = await getOrCreateDeviceId();

    final payload = <String, dynamic>{
      'version': formatVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'deviceId': deviceId,
      'profileUuid': profile.uuid,
      'banks': [
        for (final b in banks)
          {
            'uuid': b.uuid,
            'encryptedName': _encodeBlob(b.encryptedName),
            'currency': b.currency,
            'initialBalanceCents': b.initialBalanceCents,
            'isActive': b.isActive,
            'createdAt': _encodeDate(b.createdAt),
            'lastReconciliationDate': _encodeDate(b.lastReconciliationDate),
            'lastReconciliationBalanceCents': b.lastReconciliationBalanceCents,
            'updatedAt': _encodeDate(b.updatedAt),
            'deletedAt': _encodeDate(b.deletedAt),
          },
      ],
      'categories': [
        for (final c in categories)
          {
            'uuid': c.uuid,
            'parentUuid': c.parentId == null
                ? null
                : categoryUuidById[c.parentId],
            'encryptedName': _encodeBlob(c.encryptedName),
            'direction': c.direction,
            'monthlyBudgetCents': c.monthlyBudgetCents,
            'colorHex': c.colorHex,
            'iconName': c.iconName,
            'systemKey': c.systemKey,
            'updatedAt': _encodeDate(c.updatedAt),
            'deletedAt': _encodeDate(c.deletedAt),
          },
      ],
      'scheduledItems': [
        for (final s in scheduledItems)
          {
            'uuid': s.uuid,
            'kind': s.kind,
            'bankUuid': s.bankId == null ? null : bankUuidById[s.bankId],
            'categoryUuid': s.categoryId == null
                ? null
                : categoryUuidById[s.categoryId],
            'encryptedName': _encodeBlob(s.encryptedName),
            'amountCents': s.amountCents,
            'dayOfMonth': s.dayOfMonth,
            'intervalMonths': s.intervalMonths,
            'isActive': s.isActive,
            'totalInstallments': s.totalInstallments,
            'startDate': _encodeDate(s.startDate),
            'cardLast4': s.cardLast4,
            'createdAt': _encodeDate(s.createdAt),
            'updatedAt': _encodeDate(s.updatedAt),
            'deletedAt': _encodeDate(s.deletedAt),
          },
      ],
      'templates': [
        for (final t in templates)
          {
            'uuid': t.uuid,
            'bankUuid': t.bankId == null ? null : bankUuidById[t.bankId],
            'categoryUuid': t.categoryId == null
                ? null
                : categoryUuidById[t.categoryId],
            'direction': t.direction,
            'encryptedName': _encodeBlob(t.encryptedName),
            'amountCents': t.amountCents,
            'encryptedDescription': _encodeBlob(t.encryptedDescription),
            'encryptedNote': _encodeBlob(t.encryptedNote),
            'isAntExpense': t.isAntExpense,
            'usageCount': t.usageCount,
            'createdAt': _encodeDate(t.createdAt),
            'updatedAt': _encodeDate(t.updatedAt),
            'deletedAt': _encodeDate(t.deletedAt),
          },
      ],
      'transactions': [
        for (final t in transactions)
          {
            'uuid': t.uuid,
            'bankUuid': t.bankId == null ? null : bankUuidById[t.bankId],
            'categoryUuid': t.categoryId == null
                ? null
                : categoryUuidById[t.categoryId],
            'scheduledItemUuid': t.scheduledItemId == null
                ? null
                : scheduledUuidById[t.scheduledItemId],
            'direction': t.direction,
            'isAntExpense': t.isAntExpense,
            'amountCents': t.amountCents,
            'date': _encodeDate(t.date),
            'periodKey': t.periodKey,
            'installmentNumber': t.installmentNumber,
            'encryptedDescription': _encodeBlob(t.encryptedDescription),
            'encryptedNote': _encodeBlob(t.encryptedNote),
            'createdAt': _encodeDate(t.createdAt),
            'updatedAt': _encodeDate(t.updatedAt),
            'deletedAt': _encodeDate(t.deletedAt),
          },
      ],
      'products': [
        for (final p in products)
          {
            'uuid': p.uuid,
            'encryptedName': _encodeBlob(p.encryptedName),
            'encryptedDescription': _encodeBlob(p.encryptedDescription),
            'sku': p.sku,
            'barcode': p.barcode,
            'categoryUuid': p.categoryId == null
                ? null
                : categoryUuidById[p.categoryId],
            'costCents': p.costCents,
            'priceCents': p.priceCents,
            'minStock': p.minStock,
            'unit': p.unit,
            'isActive': p.isActive,
            'createdAt': _encodeDate(p.createdAt),
            'updatedAt': _encodeDate(p.updatedAt),
            'deletedAt': _encodeDate(p.deletedAt),
          },
      ],
      'inventoryMovements': [
        for (final m in inventoryMovements)
          {
            'uuid': m.uuid,
            'productUuid': productUuidById[m.productId],
            'type': m.type,
            'quantity': m.quantity,
            'unitCostCents': m.unitCostCents,
            'date': _encodeDate(m.date),
            'referenceType': m.referenceType,
            // referenceId no se exporta: es un ID numérico local sin
            // significado en otro dispositivo.
            'encryptedNote': _encodeBlob(m.encryptedNote),
            'createdAt': _encodeDate(m.createdAt),
            'updatedAt': _encodeDate(m.updatedAt),
            'deletedAt': _encodeDate(m.deletedAt),
          },
      ],
      'customers': [
        for (final c in customers)
          {
            'uuid': c.uuid,
            'encryptedName': _encodeBlob(c.encryptedName),
            'encryptedPhone': _encodeBlob(c.encryptedPhone),
            'encryptedEmail': _encodeBlob(c.encryptedEmail),
            'encryptedNotes': _encodeBlob(c.encryptedNotes),
            'isActive': c.isActive,
            'createdAt': _encodeDate(c.createdAt),
            'updatedAt': _encodeDate(c.updatedAt),
            'deletedAt': _encodeDate(c.deletedAt),
          },
      ],
      'sales': [
        for (final s in sales)
          {
            'uuid': s.uuid,
            'customerUuid': s.customerId == null
                ? null
                : customerUuidById[s.customerId],
            'bankUuid': bankUuidById[s.bankId],
            // transactionId es un ID numérico local y no se exporta.
            'date': _encodeDate(s.date),
            'subtotalCents': s.subtotalCents,
            'taxCents': s.taxCents,
            'totalCents': s.totalCents,
            'isPaid': s.isPaid,
            'paidDate': _encodeDate(s.paidDate),
            'encryptedNotes': _encodeBlob(s.encryptedNotes),
            'createdAt': _encodeDate(s.createdAt),
            'updatedAt': _encodeDate(s.updatedAt),
            'deletedAt': _encodeDate(s.deletedAt),
          },
      ],
      'saleLines': [
        for (final l in saleLines)
          {
            'uuid': l.uuid,
            'saleUuid': saleUuidById[l.saleId],
            'productUuid': productUuidById[l.productId],
            'quantity': l.quantity,
            'unitPriceCents': l.unitPriceCents,
            'lineTotalCents': l.lineTotalCents,
            'updatedAt': _encodeDate(l.updatedAt),
            'deletedAt': _encodeDate(l.deletedAt),
          },
      ],
      'suppliers': [
        for (final s in suppliers)
          {
            'uuid': s.uuid,
            'encryptedName': _encodeBlob(s.encryptedName),
            'encryptedPhone': _encodeBlob(s.encryptedPhone),
            'encryptedEmail': _encodeBlob(s.encryptedEmail),
            'encryptedNotes': _encodeBlob(s.encryptedNotes),
            'isActive': s.isActive,
            'createdAt': _encodeDate(s.createdAt),
            'updatedAt': _encodeDate(s.updatedAt),
            'deletedAt': _encodeDate(s.deletedAt),
          },
      ],
      'purchases': [
        for (final p in purchases)
          {
            'uuid': p.uuid,
            'supplierUuid': p.supplierId == null
                ? null
                : supplierUuidById[p.supplierId],
            'bankUuid': bankUuidById[p.bankId],
            // transactionId es un ID numérico local y no se exporta.
            'date': _encodeDate(p.date),
            'subtotalCents': p.subtotalCents,
            'taxCents': p.taxCents,
            'totalCents': p.totalCents,
            'isPaid': p.isPaid,
            'paidDate': _encodeDate(p.paidDate),
            'encryptedNotes': _encodeBlob(p.encryptedNotes),
            'createdAt': _encodeDate(p.createdAt),
            'updatedAt': _encodeDate(p.updatedAt),
            'deletedAt': _encodeDate(p.deletedAt),
          },
      ],
      'purchaseLines': [
        for (final l in purchaseLines)
          {
            'uuid': l.uuid,
            'purchaseUuid': purchaseUuidById[l.purchaseId],
            'productUuid': productUuidById[l.productId],
            'quantity': l.quantity,
            'unitCostCents': l.unitCostCents,
            'lineTotalCents': l.lineTotalCents,
            'updatedAt': _encodeDate(l.updatedAt),
            'deletedAt': _encodeDate(l.deletedAt),
          },
      ],
      'shipments': [
        for (final s in shipments)
          {
            'uuid': s.uuid,
            'saleUuid': s.saleId == null ? null : saleUuidById[s.saleId],
            'carrier': s.carrier,
            'trackingNumber': s.trackingNumber,
            'encryptedRecipientName': _encodeBlob(s.encryptedRecipientName),
            'encryptedAddress': _encodeBlob(s.encryptedAddress),
            'encryptedNotes': _encodeBlob(s.encryptedNotes),
            'status': s.status,
            'costCents': s.costCents,
            'isPaid': s.isPaid,
            'shippedDate': _encodeDate(s.shippedDate),
            'estimatedDeliveryDate': _encodeDate(s.estimatedDeliveryDate),
            'deliveredDate': _encodeDate(s.deliveredDate),
            'createdAt': _encodeDate(s.createdAt),
            'updatedAt': _encodeDate(s.updatedAt),
          },
      ],
      'shipmentEvents': [
        for (final e in shipmentEvents)
          {
            'uuid': e.uuid,
            'shipmentUuid': shipmentUuidById[e.shipmentId],
            'status': e.status,
            'encryptedNote': _encodeBlob(e.encryptedNote),
            'createdAt': _encodeDate(e.createdAt),
          },
      ],
      'savingsGoals': [
        for (final g in savingsGoals)
          {
            'uuid': g.uuid,
            'encryptedName': _encodeBlob(g.encryptedName),
            'encryptedNotes': _encodeBlob(g.encryptedNotes),
            'targetCents': g.targetCents,
            'bankUuid': g.bankId == null ? null : bankUuidById[g.bankId],
            'deadline': _encodeDate(g.deadline),
            'isActive': g.isActive,
            'createdAt': _encodeDate(g.createdAt),
            'updatedAt': _encodeDate(g.updatedAt),
            'deletedAt': _encodeDate(g.deletedAt),
          },
      ],
      'savingsContributions': [
        for (final c in savingsContributions)
          {
            'uuid': c.uuid,
            'goalUuid': savingsGoalUuidById[c.goalId],
            'amountCents': c.amountCents,
            'date': _encodeDate(c.date),
            'encryptedNote': _encodeBlob(c.encryptedNote),
            'createdAt': _encodeDate(c.createdAt),
            'updatedAt': _encodeDate(c.updatedAt),
            'deletedAt': _encodeDate(c.deletedAt),
          },
      ],
      'debts': [
        for (final d in debts)
          {
            'uuid': d.uuid,
            'encryptedCounterparty': _encodeBlob(d.encryptedCounterparty),
            'encryptedNotes': _encodeBlob(d.encryptedNotes),
            'direction': d.direction,
            'principalCents': d.principalCents,
            'date': _encodeDate(d.date),
            'dueDate': _encodeDate(d.dueDate),
            'isActive': d.isActive,
            'createdAt': _encodeDate(d.createdAt),
            'updatedAt': _encodeDate(d.updatedAt),
            'deletedAt': _encodeDate(d.deletedAt),
          },
      ],
      'debtPayments': [
        for (final p in debtPayments)
          {
            'uuid': p.uuid,
            'debtUuid': debtUuidById[p.debtId],
            'amountCents': p.amountCents,
            'date': _encodeDate(p.date),
            'encryptedNote': _encodeBlob(p.encryptedNote),
            'transactionUuid': p.transactionId == null
                ? null
                : transactionUuidById[p.transactionId],
            'createdAt': _encodeDate(p.createdAt),
            'updatedAt': _encodeDate(p.updatedAt),
            'deletedAt': _encodeDate(p.deletedAt),
          },
      ],
    };

    return jsonEncode(payload);
  }

  Future<Uint8List> exportToEncryptedBytes() async {
    final json = await exportAll();
    return session.encryptString(json);
  }

  Future<ImportReport> importFromEncryptedBytes(Uint8List bytes) async {
    final json = await session.decryptString(bytes);
    return importMerge(json);
  }

  // ---------------------------------------------------------------------------
  // IMPORTACIÓN / MERGE LWW
  // ---------------------------------------------------------------------------

  Future<ImportReport> importMerge(String jsonText) async {
    final profileId = _requireProfileId();
    final profile = await _requireProfile(profileId);

    final Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is! Map) {
        throw const FormatException();
      }
      payload = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw const ProfileException(
        'El archivo .finanzas no tiene un formato válido.',
      );
    }

    if (payload['version'] != formatVersion) {
      throw const ProfileException(
        'La versión del archivo .finanzas no es compatible.',
      );
    }

    final incomingProfileUuid = _str(payload['profileUuid']);
    if (incomingProfileUuid == null ||
        incomingProfileUuid.trim().isEmpty ||
        incomingProfileUuid != profile.uuid) {
      throw const ProfileException('Este archivo pertenece a otro perfil');
    }

    var inserted = 0;
    var updated = 0;
    var skipped = 0;
    final errors = <String>[];

    await db.transaction(() async {
      // --- BANCOS -------------------------------------------------------------
      final localBanks = await (db.select(
        db.banks,
      )..where((b) => b.profileId.equals(profileId))).get();
      final bankByUuid = {for (final b in localBanks) b.uuid: b};
      final bankIdByUuid = {for (final b in localBanks) b.uuid: b.id};

      for (final map in _asList(payload['banks'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió una cuenta sin UUID o fecha de cambio.');
            continue;
          }
          final encryptedName = _decodeBlob(map['encryptedName']);
          final local = bankByUuid[uuid];
          if (local == null) {
            final id = await db
                .into(db.banks)
                .insert(
                  BanksCompanion.insert(
                    profileId: profileId,
                    encryptedName: encryptedName ?? Uint8List(0),
                    currency: Value(_str(map['currency']) ?? 'USD'),
                    initialBalanceCents: Value(
                      _int(map['initialBalanceCents']) ?? 0,
                    ),
                    isActive: Value(_bool(map['isActive']) ?? true),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    lastReconciliationDate: Value(
                      _parseDate(map['lastReconciliationDate']),
                    ),
                    lastReconciliationBalanceCents: Value(
                      _int(map['lastReconciliationBalanceCents']),
                    ),
                    uuid: Value(uuid),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            bankIdByUuid[uuid] = id;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.banks,
            )..where((b) => b.id.equals(local.id))).write(
              BanksCompanion(
                encryptedName: Value(encryptedName ?? local.encryptedName),
                currency: Value(_str(map['currency']) ?? local.currency),
                initialBalanceCents: Value(
                  _int(map['initialBalanceCents']) ?? local.initialBalanceCents,
                ),
                isActive: Value(_bool(map['isActive']) ?? local.isActive),
                createdAt: Value(
                  _parseDate(map['createdAt']) ?? local.createdAt,
                ),
                lastReconciliationDate: Value(
                  _parseDate(map['lastReconciliationDate']),
                ),
                lastReconciliationBalanceCents: Value(
                  _int(map['lastReconciliationBalanceCents']),
                ),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una cuenta: $e');
        }
      }

      // --- CATEGORÍAS ---------------------------------------------------------
      final localCategories = await (db.select(
        db.categories,
      )..where((c) => c.profileId.equals(profileId))).get();
      final categoryByUuid = {for (final c in localCategories) c.uuid: c};
      final categoryIdByUuid = {for (final c in localCategories) c.uuid: c.id};
      final categoryParentFixups = <String, ({int id, String? parentUuid})>{};

      for (final map in _asList(payload['categories'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió una categoría sin UUID o fecha de cambio.');
            continue;
          }
          final encryptedName = _decodeBlob(map['encryptedName']);
          final parentUuid = _str(map['parentUuid']);
          final resolvedParentId = parentUuid == null
              ? null
              : categoryIdByUuid[parentUuid];
          final local = categoryByUuid[uuid];
          if (local == null) {
            final id = await db
                .into(db.categories)
                .insert(
                  CategoriesCompanion.insert(
                    profileId: profileId,
                    parentId: Value(resolvedParentId),
                    encryptedName: encryptedName ?? Uint8List(0),
                    direction: _str(map['direction']) == 'income'
                        ? 'income'
                        : 'expense',
                    monthlyBudgetCents: Value(_int(map['monthlyBudgetCents'])),
                    colorHex: Value(_str(map['colorHex'])),
                    iconName: Value(_str(map['iconName'])),
                    systemKey: Value(_str(map['systemKey'])),
                    uuid: Value(uuid),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            categoryIdByUuid[uuid] = id;
            categoryParentFixups[uuid] = (id: id, parentUuid: parentUuid);
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.categories,
            )..where((c) => c.id.equals(local.id))).write(
              CategoriesCompanion(
                parentId: Value(resolvedParentId),
                encryptedName: Value(encryptedName ?? local.encryptedName),
                direction: Value(
                  _str(map['direction']) == 'income' ||
                          _str(map['direction']) == 'expense'
                      ? _str(map['direction'])!
                      : local.direction,
                ),
                monthlyBudgetCents: Value(_int(map['monthlyBudgetCents'])),
                colorHex: Value(_str(map['colorHex'])),
                iconName: Value(_str(map['iconName'])),
                systemKey: Value(_str(map['systemKey']) ?? local.systemKey),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            categoryParentFixups[uuid] = (id: local.id, parentUuid: parentUuid);
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una categoría: $e');
        }
      }

      // Segunda pasada: enlazar padres que aparecieron después en el archivo.
      for (final fixup in categoryParentFixups.values) {
        final parentUuid = fixup.parentUuid;
        if (parentUuid == null) continue;
        final parentId = categoryIdByUuid[parentUuid];
        if (parentId == null) {
          errors.add(
            'No se encontró la categoría padre referenciada ($parentUuid).',
          );
          continue;
        }
        try {
          final row = await (db.select(
            db.categories,
          )..where((c) => c.id.equals(fixup.id))).getSingleOrNull();
          if (row != null && row.parentId != parentId) {
            await (db.update(db.categories)
                  ..where((c) => c.id.equals(fixup.id)))
                .write(CategoriesCompanion(parentId: Value(parentId)));
          }
        } catch (e) {
          errors.add('No se pudo enlazar una categoría con su padre: $e');
        }
      }

      // --- PROGRAMADOS --------------------------------------------------------
      final localScheduled = await (db.select(
        db.scheduledItems,
      )..where((s) => s.profileId.equals(profileId))).get();
      final scheduledByUuid = {for (final s in localScheduled) s.uuid: s};
      final scheduledIdByUuid = {for (final s in localScheduled) s.uuid: s.id};

      for (final map in _asList(payload['scheduledItems'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add(
              'Se omitió una programación sin UUID o fecha de cambio.',
            );
            continue;
          }
          final encryptedName = _decodeBlob(map['encryptedName']);
          final bankId = _resolveFk(
            bankIdByUuid,
            _str(map['bankUuid']),
            'la cuenta',
            errors,
          );
          final categoryId = _resolveFk(
            categoryIdByUuid,
            _str(map['categoryUuid']),
            'la categoría',
            errors,
          );
          final local = scheduledByUuid[uuid];
          if (local == null) {
            final id = await db
                .into(db.scheduledItems)
                .insert(
                  ScheduledItemsCompanion.insert(
                    profileId: profileId,
                    kind: _str(map['kind']) ?? 'expense',
                    bankId: Value(bankId),
                    categoryId: Value(categoryId),
                    encryptedName: encryptedName ?? Uint8List(0),
                    amountCents: _int(map['amountCents']) ?? 0,
                    dayOfMonth: Value(_int(map['dayOfMonth'])),
                    intervalMonths: Value(_int(map['intervalMonths']) ?? 1),
                    isActive: Value(_bool(map['isActive']) ?? true),
                    totalInstallments: Value(_int(map['totalInstallments'])),
                    startDate: Value(_parseDate(map['startDate'])),
                    cardLast4: Value(_str(map['cardLast4'])),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    uuid: Value(uuid),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            scheduledIdByUuid[uuid] = id;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.scheduledItems,
            )..where((s) => s.id.equals(local.id))).write(
              ScheduledItemsCompanion(
                kind: Value(_str(map['kind']) ?? local.kind),
                bankId: Value(bankId),
                categoryId: Value(categoryId),
                encryptedName: Value(encryptedName ?? local.encryptedName),
                amountCents: Value(
                  _int(map['amountCents']) ?? local.amountCents,
                ),
                dayOfMonth: Value(_int(map['dayOfMonth'])),
                intervalMonths: Value(
                  _int(map['intervalMonths']) ?? local.intervalMonths,
                ),
                isActive: Value(_bool(map['isActive']) ?? local.isActive),
                totalInstallments: Value(_int(map['totalInstallments'])),
                startDate: Value(_parseDate(map['startDate'])),
                cardLast4: Value(_str(map['cardLast4'])),
                createdAt: Value(
                  _parseDate(map['createdAt']) ?? local.createdAt,
                ),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una programación: $e');
        }
      }

      // --- PLANTILLAS ---------------------------------------------------------
      final localTemplates = await (db.select(
        db.templates,
      )..where((t) => t.profileId.equals(profileId))).get();
      final templateByUuid = {for (final t in localTemplates) t.uuid: t};

      for (final map in _asList(payload['templates'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió una plantilla sin UUID o fecha de cambio.');
            continue;
          }
          final encryptedName = _decodeBlob(map['encryptedName']);
          final encryptedDescription = _decodeBlob(map['encryptedDescription']);
          final encryptedNote = _decodeBlob(map['encryptedNote']);
          final bankId = _resolveFk(
            bankIdByUuid,
            _str(map['bankUuid']),
            'la cuenta',
            errors,
          );
          final categoryId = _resolveFk(
            categoryIdByUuid,
            _str(map['categoryUuid']),
            'la categoría',
            errors,
          );
          final local = templateByUuid[uuid];
          if (local == null) {
            await db
                .into(db.templates)
                .insert(
                  TemplatesCompanion.insert(
                    profileId: profileId,
                    bankId: Value(bankId),
                    categoryId: Value(categoryId),
                    direction: _str(map['direction']) == 'income'
                        ? 'income'
                        : 'expense',
                    encryptedName: encryptedName ?? Uint8List(0),
                    amountCents: Value(_int(map['amountCents'])),
                    encryptedDescription: Value(encryptedDescription),
                    encryptedNote: Value(encryptedNote),
                    isAntExpense: Value(_bool(map['isAntExpense']) ?? false),
                    usageCount: Value(_int(map['usageCount']) ?? 0),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    uuid: Value(uuid),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.templates,
            )..where((t) => t.id.equals(local.id))).write(
              TemplatesCompanion(
                bankId: Value(bankId),
                categoryId: Value(categoryId),
                direction: Value(
                  _str(map['direction']) == 'income' ||
                          _str(map['direction']) == 'expense'
                      ? _str(map['direction'])!
                      : local.direction,
                ),
                encryptedName: Value(encryptedName ?? local.encryptedName),
                amountCents: Value(_int(map['amountCents'])),
                encryptedDescription: Value(encryptedDescription),
                encryptedNote: Value(encryptedNote),
                isAntExpense: Value(
                  _bool(map['isAntExpense']) ?? local.isAntExpense,
                ),
                usageCount: Value(_int(map['usageCount']) ?? local.usageCount),
                createdAt: Value(
                  _parseDate(map['createdAt']) ?? local.createdAt,
                ),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una plantilla: $e');
        }
      }

      // --- MOVIMIENTOS --------------------------------------------------------
      final localTransactions = await (db.select(
        db.transactions,
      )..where((t) => t.profileId.equals(profileId))).get();
      final transactionByUuid = {for (final t in localTransactions) t.uuid: t};

      for (final map in _asList(payload['transactions'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió un movimiento sin UUID o fecha de cambio.');
            continue;
          }
          final encryptedDescription = _decodeBlob(map['encryptedDescription']);
          final encryptedNote = _decodeBlob(map['encryptedNote']);
          final bankId = _resolveFk(
            bankIdByUuid,
            _str(map['bankUuid']),
            'la cuenta',
            errors,
          );
          final categoryId = _resolveFk(
            categoryIdByUuid,
            _str(map['categoryUuid']),
            'la categoría',
            errors,
          );
          final scheduledItemId = _resolveFk(
            scheduledIdByUuid,
            _str(map['scheduledItemUuid']),
            'la programación',
            errors,
          );
          final local = transactionByUuid[uuid];
          if (local == null) {
            await db
                .into(db.transactions)
                .insert(
                  TransactionsCompanion.insert(
                    profileId: profileId,
                    bankId: Value(bankId),
                    categoryId: Value(categoryId),
                    scheduledItemId: Value(scheduledItemId),
                    direction: _str(map['direction']) == 'income'
                        ? 'income'
                        : 'expense',
                    isAntExpense: Value(_bool(map['isAntExpense']) ?? false),
                    amountCents: _int(map['amountCents']) ?? 0,
                    date: _parseDate(map['date']) ?? DateTime.now(),
                    periodKey: Value(_str(map['periodKey'])),
                    installmentNumber: Value(_int(map['installmentNumber'])),
                    encryptedDescription: Value(encryptedDescription),
                    encryptedNote: Value(encryptedNote),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    uuid: Value(uuid),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.transactions,
            )..where((t) => t.id.equals(local.id))).write(
              TransactionsCompanion(
                bankId: Value(bankId),
                categoryId: Value(categoryId),
                scheduledItemId: Value(scheduledItemId),
                direction: Value(
                  _str(map['direction']) == 'income' ||
                          _str(map['direction']) == 'expense'
                      ? _str(map['direction'])!
                      : local.direction,
                ),
                isAntExpense: Value(
                  _bool(map['isAntExpense']) ?? local.isAntExpense,
                ),
                amountCents: Value(
                  _int(map['amountCents']) ?? local.amountCents,
                ),
                date: Value(_parseDate(map['date']) ?? local.date),
                periodKey: Value(_str(map['periodKey'])),
                installmentNumber: Value(_int(map['installmentNumber'])),
                encryptedDescription: Value(encryptedDescription),
                encryptedNote: Value(encryptedNote),
                createdAt: Value(
                  _parseDate(map['createdAt']) ?? local.createdAt,
                ),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar un movimiento: $e');
        }
      }

      // --- PRODUCTOS (fase 7.1) ----------------------------------------------
      final localProducts = await (db.select(
        db.products,
      )..where((p) => p.profileId.equals(profileId))).get();
      final productByUuid = {for (final p in localProducts) p.uuid: p};
      final productIdByUuid = {for (final p in localProducts) p.uuid: p.id};

      // Compatibilidad: archivos previos a fase 7.1 no traen `products`.
      for (final map in _asList(payload['products'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió un producto sin UUID o fecha de cambio.');
            continue;
          }
          final encryptedName = _decodeBlob(map['encryptedName']);
          final encryptedDescription = _decodeBlob(map['encryptedDescription']);
          final categoryId = _resolveFk(
            categoryIdByUuid,
            _str(map['categoryUuid']),
            'la categoría',
            errors,
          );
          final local = productByUuid[uuid];
          if (local == null) {
            final id = await db
                .into(db.products)
                .insert(
                  ProductsCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    encryptedName: encryptedName ?? Uint8List(0),
                    encryptedDescription: Value(encryptedDescription),
                    sku: Value(_str(map['sku'])),
                    barcode: Value(_str(map['barcode'])),
                    categoryId: Value(categoryId),
                    costCents: Value(_int(map['costCents']) ?? 0),
                    priceCents: Value(_int(map['priceCents']) ?? 0),
                    minStock: Value(_int(map['minStock']) ?? 0),
                    unit: Value(_validUnit(_str(map['unit']))),
                    isActive: Value(_bool(map['isActive']) ?? true),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            productIdByUuid[uuid] = id;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.products,
            )..where((p) => p.id.equals(local.id))).write(
              ProductsCompanion(
                encryptedName: Value(encryptedName ?? local.encryptedName),
                encryptedDescription: Value(
                  encryptedDescription ?? local.encryptedDescription,
                ),
                sku: Value(_str(map['sku'])),
                barcode: Value(_str(map['barcode'])),
                categoryId: Value(categoryId),
                costCents: Value(_int(map['costCents']) ?? local.costCents),
                priceCents: Value(_int(map['priceCents']) ?? local.priceCents),
                minStock: Value(_int(map['minStock']) ?? local.minStock),
                unit: Value(
                  _str(map['unit']) == null
                      ? local.unit
                      : _validUnit(_str(map['unit'])),
                ),
                isActive: Value(_bool(map['isActive']) ?? local.isActive),
                createdAt: Value(
                  _parseDate(map['createdAt']) ?? local.createdAt,
                ),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar un producto: $e');
        }
      }

      // --- MOVIMIENTOS DE INVENTARIO (fase 7.1) ------------------------------
      final localMovements = await (db.select(
        db.inventoryMovements,
      )..where((m) => m.profileId.equals(profileId))).get();
      final movementByUuid = {for (final m in localMovements) m.uuid: m};

      for (final map in _asList(payload['inventoryMovements'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add(
              'Se omitió un movimiento de inventario sin UUID o fecha.',
            );
            continue;
          }
          final productUuid = _str(map['productUuid']);
          final productId = productUuid == null
              ? null
              : productIdByUuid[productUuid];
          if (productId == null) {
            errors.add(
              'No se encontró el producto referenciado '
              '(${productUuid ?? 'sin UUID'}) para un movimiento de inventario.',
            );
            continue;
          }
          final rawType = _str(map['type']);
          final type = rawType == 'in' || rawType == 'out' ? rawType! : 'out';
          final encryptedNote = _decodeBlob(map['encryptedNote']);
          final local = movementByUuid[uuid];
          if (local == null) {
            await db
                .into(db.inventoryMovements)
                .insert(
                  InventoryMovementsCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    productId: productId,
                    type: type,
                    quantity: _int(map['quantity']) ?? 0,
                    unitCostCents: Value(_int(map['unitCostCents'])),
                    date: _parseDate(map['date']) ?? DateTime.now(),
                    referenceType: Value(_str(map['referenceType'])),
                    encryptedNote: Value(encryptedNote),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.inventoryMovements,
            )..where((m) => m.id.equals(local.id))).write(
              InventoryMovementsCompanion(
                productId: Value(productId),
                type: Value(type),
                quantity: Value(_int(map['quantity']) ?? local.quantity),
                unitCostCents: Value(_int(map['unitCostCents'])),
                date: Value(_parseDate(map['date']) ?? local.date),
                referenceType: Value(_str(map['referenceType'])),
                encryptedNote: Value(encryptedNote),
                createdAt: Value(
                  _parseDate(map['createdAt']) ?? local.createdAt,
                ),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar un movimiento de inventario: $e');
        }
      }

      // --- CLIENTES (fase 7.2a) ----------------------------------------------
      final localCustomers = await (db.select(
        db.customers,
      )..where((c) => c.profileId.equals(profileId))).get();
      final customerByUuid = {for (final c in localCustomers) c.uuid: c};
      final customerIdByUuid = {for (final c in localCustomers) c.uuid: c.id};

      // Compatibilidad: archivos v6/v7 no traen `customers`.
      for (final map in _asList(payload['customers'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió un cliente sin UUID o fecha de cambio.');
            continue;
          }
          final encryptedName = _decodeBlob(map['encryptedName']);
          final encryptedPhone = _decodeBlob(map['encryptedPhone']);
          final encryptedEmail = _decodeBlob(map['encryptedEmail']);
          final encryptedNotes = _decodeBlob(map['encryptedNotes']);
          final local = customerByUuid[uuid];
          if (local == null) {
            final id = await db
                .into(db.customers)
                .insert(
                  CustomersCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    encryptedName: encryptedName ?? Uint8List(0),
                    encryptedPhone: Value(encryptedPhone),
                    encryptedEmail: Value(encryptedEmail),
                    encryptedNotes: Value(encryptedNotes),
                    isActive: Value(_bool(map['isActive']) ?? true),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            customerIdByUuid[uuid] = id;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.customers,
            )..where((c) => c.id.equals(local.id))).write(
              CustomersCompanion(
                encryptedName: Value(encryptedName ?? local.encryptedName),
                encryptedPhone: Value(encryptedPhone),
                encryptedEmail: Value(encryptedEmail),
                encryptedNotes: Value(encryptedNotes),
                isActive: Value(_bool(map['isActive']) ?? local.isActive),
                createdAt: Value(
                  _parseDate(map['createdAt']) ?? local.createdAt,
                ),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar un cliente: $e');
        }
      }

      // --- VENTAS Y LÍNEAS (fase 7.2a) ---------------------------------------
      // Las líneas no tienen UUID ni updatedAt: se agrupan por saleUuid y se
      // reemplaza el set completo de líneas cuando la venta se inserta o
      // QA-2 B2: merge LWW por UUID para sale_lines (compatibilidad v15: si la
      // línea no trae uuid en el archivo, se genera uno nuevo).
      const lineUuidGen = Uuid();
      final localSales = await (db.select(
        db.sales,
      )..where((s) => s.profileId.equals(profileId))).get();
      final saleByUuid = {for (final s in localSales) s.uuid: s};
      final saleIdByUuid = {for (final s in localSales) s.uuid: s.id};

      for (final map in _asList(payload['sales'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió una venta sin UUID o fecha de cambio.');
            continue;
          }
          final bankUuid = _str(map['bankUuid']);
          final bankId = bankUuid == null ? null : bankIdByUuid[bankUuid];
          if (bankId == null) {
            errors.add(
              'No se encontró la cuenta referenciada '
              '(${bankUuid ?? 'sin UUID'}) para una venta.',
            );
            continue;
          }
          final customerUuid = _str(map['customerUuid']);
          final customerId = _resolveFk(
            customerIdByUuid,
            customerUuid,
            'el cliente',
            errors,
          );
          final encryptedNotes = _decodeBlob(map['encryptedNotes']);
          final incomingDeleted = parseDateClamped(map['deletedAt']);
          final local = saleByUuid[uuid];
          if (local == null) {
            final saleId = await db
                .into(db.sales)
                .insert(
                  SalesCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    customerId: Value(customerId),
                    bankId: bankId,
                    transactionId: const Value(null),
                    date: _parseDate(map['date']) ?? DateTime.now(),
                    subtotalCents: _int(map['subtotalCents']) ?? 0,
                    taxCents: Value(_int(map['taxCents']) ?? 0),
                    totalCents: _int(map['totalCents']) ?? 0,
                    isPaid: Value(_bool(map['isPaid']) ?? true),
                    paidDate: Value(_parseDate(map['paidDate'])),
                    encryptedNotes: Value(encryptedNotes),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(incomingDeleted),
                  ),
                );
            saleIdByUuid[uuid] = saleId;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.sales,
            )..where((s) => s.id.equals(local.id))).write(
              SalesCompanion(
                customerId: Value(customerId),
                bankId: Value(bankId),
                date: Value(_parseDate(map['date']) ?? local.date),
                subtotalCents: Value(
                  _int(map['subtotalCents']) ?? local.subtotalCents,
                ),
                taxCents: Value(_int(map['taxCents']) ?? local.taxCents),
                totalCents: Value(_int(map['totalCents']) ?? local.totalCents),
                isPaid: Value(_bool(map['isPaid']) ?? local.isPaid),
                paidDate: Value(_parseDate(map['paidDate'])),
                encryptedNotes: Value(encryptedNotes),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(incomingDeleted),
              ),
            );
            if (incomingDeleted != null) {
              await (db.update(db.saleLines)..where(
                    (l) => l.saleId.equals(local.id) & l.deletedAt.isNull(),
                  ))
                  .write(
                    SaleLinesCompanion(
                      deletedAt: Value(incomingDeleted),
                      updatedAt: Value(incomingUpdated),
                    ),
                  );
            }
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una venta: $e');
        }
      }

      final localSaleIds = saleIdByUuid.values.toList(growable: false);
      final localSaleLines = localSaleIds.isEmpty
          ? const <SaleLine>[]
          : await (db.select(
              db.saleLines,
            )..where((l) => l.saleId.isIn(localSaleIds))).get();
      final saleLineByUuid = {for (final l in localSaleLines) l.uuid: l};

      for (final raw in _asList(payload['saleLines'])) {
        try {
          final saleUuid = _str(raw['saleUuid']);
          final saleId = saleUuid == null ? null : saleIdByUuid[saleUuid];
          if (saleId == null) {
            errors.add('Se omitió una línea de venta sin venta asociada.');
            continue;
          }
          final productUuid = _str(raw['productUuid']);
          final productId = productUuid == null
              ? null
              : productIdByUuid[productUuid];
          if (productId == null) {
            errors.add(
              'No se encontró el producto referenciado '
              '(${productUuid ?? 'sin UUID'}) para una línea de venta.',
            );
            continue;
          }
          final rawUuid = _str(raw['uuid']);
          final uuid = (rawUuid == null || rawUuid.isEmpty)
              ? lineUuidGen.v4()
              : rawUuid;
          final incomingUpdated =
              parseDateClamped(raw['updatedAt']) ?? DateTime.now();
          final incomingDeleted = parseDateClamped(raw['deletedAt']);
          final quantity = _int(raw['quantity']) ?? 0;
          final unitPrice = _int(raw['unitPriceCents']) ?? 0;
          final lineTotal = _int(raw['lineTotalCents']) ?? quantity * unitPrice;

          final local = saleLineByUuid[uuid];
          if (local == null) {
            await db
                .into(db.saleLines)
                .insert(
                  SaleLinesCompanion.insert(
                    saleId: saleId,
                    productId: productId,
                    quantity: quantity,
                    unitPriceCents: unitPrice,
                    lineTotalCents: lineTotal,
                    uuid: uuid,
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(incomingDeleted),
                  ),
                );
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.saleLines,
            )..where((l) => l.id.equals(local.id))).write(
              SaleLinesCompanion(
                saleId: Value(saleId),
                productId: Value(productId),
                quantity: Value(quantity),
                unitPriceCents: Value(unitPrice),
                lineTotalCents: Value(lineTotal),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(incomingDeleted),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una línea de venta: $e');
        }
      }

      // --- PROVEEDORES (fase 7.2b) -------------------------------------------
      final localSuppliers = await (db.select(
        db.suppliers,
      )..where((s) => s.profileId.equals(profileId))).get();
      final supplierByUuid = {for (final s in localSuppliers) s.uuid: s};
      final supplierIdByUuid = {for (final s in localSuppliers) s.uuid: s.id};

      // Compatibilidad: archivos previos a 7.2b no traen `suppliers`.
      for (final map in _asList(payload['suppliers'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió un proveedor sin UUID o fecha de cambio.');
            continue;
          }
          final encryptedName = _decodeBlob(map['encryptedName']);
          final encryptedPhone = _decodeBlob(map['encryptedPhone']);
          final encryptedEmail = _decodeBlob(map['encryptedEmail']);
          final encryptedNotes = _decodeBlob(map['encryptedNotes']);
          final local = supplierByUuid[uuid];
          if (local == null) {
            final id = await db
                .into(db.suppliers)
                .insert(
                  SuppliersCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    encryptedName: encryptedName ?? Uint8List(0),
                    encryptedPhone: Value(encryptedPhone),
                    encryptedEmail: Value(encryptedEmail),
                    encryptedNotes: Value(encryptedNotes),
                    isActive: Value(_bool(map['isActive']) ?? true),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            supplierIdByUuid[uuid] = id;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.suppliers,
            )..where((s) => s.id.equals(local.id))).write(
              SuppliersCompanion(
                encryptedName: Value(encryptedName ?? local.encryptedName),
                encryptedPhone: Value(encryptedPhone),
                encryptedEmail: Value(encryptedEmail),
                encryptedNotes: Value(encryptedNotes),
                isActive: Value(_bool(map['isActive']) ?? local.isActive),
                createdAt: Value(
                  _parseDate(map['createdAt']) ?? local.createdAt,
                ),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar un proveedor: $e');
        }
      }

      // --- COMPRAS Y LÍNEAS (fase 7.2b) --------------------------------------
      // Igual que ventas: las líneas se agrupan por purchaseUuid y se
      // QA-2 B2: merge LWW por UUID para purchase_lines (compatibilidad v15).
      final localPurchases = await (db.select(
        db.purchases,
      )..where((p) => p.profileId.equals(profileId))).get();
      final purchaseByUuid = {for (final p in localPurchases) p.uuid: p};
      final purchaseIdByUuid = {for (final p in localPurchases) p.uuid: p.id};

      for (final map in _asList(payload['purchases'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió una compra sin UUID o fecha de cambio.');
            continue;
          }
          final bankUuid = _str(map['bankUuid']);
          final bankId = bankUuid == null ? null : bankIdByUuid[bankUuid];
          if (bankId == null) {
            errors.add(
              'No se encontró la cuenta referenciada '
              '(${bankUuid ?? 'sin UUID'}) para una compra.',
            );
            continue;
          }
          final supplierUuid = _str(map['supplierUuid']);
          final supplierId = _resolveFk(
            supplierIdByUuid,
            supplierUuid,
            'el proveedor',
            errors,
          );
          final encryptedNotes = _decodeBlob(map['encryptedNotes']);
          final incomingDeleted = parseDateClamped(map['deletedAt']);
          final local = purchaseByUuid[uuid];
          if (local == null) {
            final purchaseId = await db
                .into(db.purchases)
                .insert(
                  PurchasesCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    supplierId: Value(supplierId),
                    bankId: bankId,
                    transactionId: const Value(null),
                    date: _parseDate(map['date']) ?? DateTime.now(),
                    subtotalCents: _int(map['subtotalCents']) ?? 0,
                    taxCents: Value(_int(map['taxCents']) ?? 0),
                    totalCents: _int(map['totalCents']) ?? 0,
                    isPaid: Value(_bool(map['isPaid']) ?? true),
                    paidDate: Value(_parseDate(map['paidDate'])),
                    encryptedNotes: Value(encryptedNotes),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(incomingDeleted),
                  ),
                );
            purchaseIdByUuid[uuid] = purchaseId;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.purchases,
            )..where((p) => p.id.equals(local.id))).write(
              PurchasesCompanion(
                supplierId: Value(supplierId),
                bankId: Value(bankId),
                date: Value(_parseDate(map['date']) ?? local.date),
                subtotalCents: Value(
                  _int(map['subtotalCents']) ?? local.subtotalCents,
                ),
                taxCents: Value(_int(map['taxCents']) ?? local.taxCents),
                totalCents: Value(_int(map['totalCents']) ?? local.totalCents),
                isPaid: Value(_bool(map['isPaid']) ?? local.isPaid),
                paidDate: Value(_parseDate(map['paidDate'])),
                encryptedNotes: Value(encryptedNotes),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(incomingDeleted),
              ),
            );
            if (incomingDeleted != null) {
              await (db.update(db.purchaseLines)..where(
                    (l) => l.purchaseId.equals(local.id) & l.deletedAt.isNull(),
                  ))
                  .write(
                    PurchaseLinesCompanion(
                      deletedAt: Value(incomingDeleted),
                      updatedAt: Value(incomingUpdated),
                    ),
                  );
            }
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una compra: $e');
        }
      }

      final localPurchaseIds = purchaseIdByUuid.values.toList(growable: false);
      final localPurchaseLines = localPurchaseIds.isEmpty
          ? const <PurchaseLine>[]
          : await (db.select(
              db.purchaseLines,
            )..where((l) => l.purchaseId.isIn(localPurchaseIds))).get();
      final purchaseLineByUuid = {
        for (final l in localPurchaseLines) l.uuid: l,
      };

      for (final raw in _asList(payload['purchaseLines'])) {
        try {
          final purchaseUuid = _str(raw['purchaseUuid']);
          final purchaseId = purchaseUuid == null
              ? null
              : purchaseIdByUuid[purchaseUuid];
          if (purchaseId == null) {
            errors.add('Se omitió una línea de compra sin compra asociada.');
            continue;
          }
          final productUuid = _str(raw['productUuid']);
          final productId = productUuid == null
              ? null
              : productIdByUuid[productUuid];
          if (productId == null) {
            errors.add(
              'No se encontró el producto referenciado '
              '(${productUuid ?? 'sin UUID'}) para una línea de compra.',
            );
            continue;
          }
          final rawUuid = _str(raw['uuid']);
          final uuid = (rawUuid == null || rawUuid.isEmpty)
              ? lineUuidGen.v4()
              : rawUuid;
          final incomingUpdated =
              parseDateClamped(raw['updatedAt']) ?? DateTime.now();
          final incomingDeleted = parseDateClamped(raw['deletedAt']);
          final quantity = _int(raw['quantity']) ?? 0;
          final unitCost = _int(raw['unitCostCents']) ?? 0;
          final lineTotal = _int(raw['lineTotalCents']) ?? quantity * unitCost;

          final local = purchaseLineByUuid[uuid];
          if (local == null) {
            await db
                .into(db.purchaseLines)
                .insert(
                  PurchaseLinesCompanion.insert(
                    purchaseId: purchaseId,
                    productId: productId,
                    quantity: quantity,
                    unitCostCents: unitCost,
                    lineTotalCents: lineTotal,
                    uuid: uuid,
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(incomingDeleted),
                  ),
                );
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.purchaseLines,
            )..where((l) => l.id.equals(local.id))).write(
              PurchaseLinesCompanion(
                purchaseId: Value(purchaseId),
                productId: Value(productId),
                quantity: Value(quantity),
                unitCostCents: Value(unitCost),
                lineTotalCents: Value(lineTotal),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(incomingDeleted),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una línea de compra: $e');
        }
      }

      // --- ENVÍOS (fase 7.3) -------------------------------------------------
      final saleRowsForShipments = await (db.select(
        db.sales,
      )..where((s) => s.profileId.equals(profileId))).get();
      final saleIdByUuidForShipments = {
        for (final s in saleRowsForShipments) s.uuid: s.id,
      };
      final localShipments = await (db.select(
        db.shipments,
      )..where((s) => s.profileId.equals(profileId))).get();
      final shipmentByUuid = {for (final s in localShipments) s.uuid: s};
      final shipmentIdByUuid = {for (final s in localShipments) s.uuid: s.id};

      // Compatibilidad: archivos previos a 7.3 no traen `shipments`.
      for (final map in _asList(payload['shipments'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió un envío sin UUID o fecha de cambio.');
            continue;
          }
          final carrier = _str(map['carrier']);
          if (carrier == null || carrier.trim().isEmpty) {
            errors.add('Se omitió un envío sin transportista.');
            continue;
          }
          final saleUuid = _str(map['saleUuid']);
          final saleId = _resolveFk(
            saleIdByUuidForShipments,
            saleUuid,
            'la venta',
            errors,
          );
          final encryptedRecipient = _decodeBlob(map['encryptedRecipientName']);
          final encryptedAddress = _decodeBlob(map['encryptedAddress']);
          final encryptedNotes = _decodeBlob(map['encryptedNotes']);
          final status = _validShipmentStatus(_str(map['status']));
          final local = shipmentByUuid[uuid];
          if (local == null) {
            final id = await db
                .into(db.shipments)
                .insert(
                  ShipmentsCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    saleId: Value(saleId),
                    carrier: carrier.trim(),
                    trackingNumber: Value(_str(map['trackingNumber'])),
                    encryptedRecipientName: encryptedRecipient ?? Uint8List(0),
                    encryptedAddress: encryptedAddress ?? Uint8List(0),
                    encryptedNotes: Value(encryptedNotes),
                    status: status,
                    costCents: Value(_int(map['costCents']) ?? 0),
                    isPaid: Value(_bool(map['isPaid']) ?? false),
                    shippedDate: Value(_parseDate(map['shippedDate'])),
                    estimatedDeliveryDate: Value(
                      _parseDate(map['estimatedDeliveryDate']),
                    ),
                    deliveredDate: Value(_parseDate(map['deliveredDate'])),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            shipmentIdByUuid[uuid] = id;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.shipments,
            )..where((s) => s.id.equals(local.id))).write(
              ShipmentsCompanion(
                saleId: Value(saleId),
                carrier: Value(carrier.trim()),
                trackingNumber: Value(_str(map['trackingNumber'])),
                encryptedRecipientName: Value(
                  encryptedRecipient ?? local.encryptedRecipientName,
                ),
                encryptedAddress: Value(
                  encryptedAddress ?? local.encryptedAddress,
                ),
                encryptedNotes: Value(encryptedNotes),
                status: Value(status),
                costCents: Value(_int(map['costCents']) ?? local.costCents),
                isPaid: Value(_bool(map['isPaid']) ?? local.isPaid),
                shippedDate: Value(_parseDate(map['shippedDate'])),
                estimatedDeliveryDate: Value(
                  _parseDate(map['estimatedDeliveryDate']),
                ),
                deliveredDate: Value(_parseDate(map['deliveredDate'])),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar un envío: $e');
        }
      }

      // --- EVENTOS DE ENVÍO (append-only) ------------------------------------
      final allShipmentIds = shipmentIdByUuid.values.toList(growable: false);
      final existingEventUuids = <String>{};
      if (allShipmentIds.isNotEmpty) {
        final eventRows = await (db.select(
          db.shipmentEvents,
        )..where((e) => e.shipmentId.isIn(allShipmentIds))).get();
        for (final row in eventRows) {
          existingEventUuids.add(row.uuid);
        }
      }
      for (final map in _asList(payload['shipmentEvents'])) {
        try {
          final uuid = _str(map['uuid']);
          if (uuid == null || uuid.isEmpty) {
            errors.add('Se omitió un evento de envío sin UUID.');
            continue;
          }
          if (existingEventUuids.contains(uuid)) {
            skipped++;
            continue;
          }
          final shipmentUuid = _str(map['shipmentUuid']);
          final shipmentId = shipmentUuid == null
              ? null
              : shipmentIdByUuid[shipmentUuid];
          if (shipmentId == null) {
            errors.add(
              'No se encontró el envío referenciado '
              '(${shipmentUuid ?? 'sin UUID'}) para un evento.',
            );
            continue;
          }
          await db
              .into(db.shipmentEvents)
              .insert(
                ShipmentEventsCompanion.insert(
                  shipmentId: shipmentId,
                  uuid: uuid,
                  status: _validShipmentStatus(_str(map['status'])),
                  encryptedNote: Value(_decodeBlob(map['encryptedNote'])),
                  createdAt: Value(
                    _parseDate(map['createdAt']) ?? DateTime.now(),
                  ),
                ),
              );
          existingEventUuids.add(uuid);
          inserted++;
        } catch (e) {
          errors.add('No se pudo procesar un evento de envío: $e');
        }
      }

      // --- METAS DE AHORRO (fase 8b) -----------------------------------------
      final localSavingsGoals = await (db.select(
        db.savingsGoals,
      )..where((g) => g.profileId.equals(profileId))).get();
      final savingsGoalByUuid = {for (final g in localSavingsGoals) g.uuid: g};
      final savingsGoalIdByUuid = {
        for (final g in localSavingsGoals) g.uuid: g.id,
      };

      // Compatibilidad: archivos previos a 8b no traen `savingsGoals`.
      for (final map in _asList(payload['savingsGoals'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió una meta de ahorro sin UUID o fecha.');
            continue;
          }
          final encryptedName = _decodeBlob(map['encryptedName']);
          final encryptedNotes = _decodeBlob(map['encryptedNotes']);
          final bankUuid = _str(map['bankUuid']);
          final bankId = _resolveFk(
            bankIdByUuid,
            bankUuid,
            'la cuenta',
            errors,
          );
          final local = savingsGoalByUuid[uuid];
          if (local == null) {
            final id = await db
                .into(db.savingsGoals)
                .insert(
                  SavingsGoalsCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    encryptedName: encryptedName ?? Uint8List(0),
                    encryptedNotes: Value(encryptedNotes),
                    targetCents: _int(map['targetCents']) ?? 0,
                    bankId: Value(bankId),
                    deadline: Value(_parseDate(map['deadline'])),
                    isActive: Value(_bool(map['isActive']) ?? true),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            savingsGoalIdByUuid[uuid] = id;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.savingsGoals,
            )..where((g) => g.id.equals(local.id))).write(
              SavingsGoalsCompanion(
                encryptedName: Value(encryptedName ?? local.encryptedName),
                encryptedNotes: Value(encryptedNotes),
                targetCents: Value(
                  _int(map['targetCents']) ?? local.targetCents,
                ),
                bankId: Value(bankId),
                deadline: Value(_parseDate(map['deadline'])),
                isActive: Value(_bool(map['isActive']) ?? local.isActive),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una meta de ahorro: $e');
        }
      }

      // --- APORTES/RETIROS DE METAS (fase 8b) --------------------------------
      final localContributions = await (db.select(
        db.savingsContributions,
      )..where((c) => c.profileId.equals(profileId))).get();
      final contributionByUuid = {
        for (final c in localContributions) c.uuid: c,
      };

      for (final map in _asList(payload['savingsContributions'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió un aporte sin UUID o fecha de cambio.');
            continue;
          }
          final goalUuid = _str(map['goalUuid']);
          final goalId = _resolveFk(
            savingsGoalIdByUuid,
            goalUuid,
            'la meta de ahorro',
            errors,
          );
          if (goalId == null) continue;
          final encryptedNote = _decodeBlob(map['encryptedNote']);
          final local = contributionByUuid[uuid];
          if (local == null) {
            await db
                .into(db.savingsContributions)
                .insert(
                  SavingsContributionsCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    goalId: goalId,
                    amountCents: _int(map['amountCents']) ?? 0,
                    date: _parseDate(map['date']) ?? DateTime.now(),
                    encryptedNote: Value(encryptedNote),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.savingsContributions,
            )..where((c) => c.id.equals(local.id))).write(
              SavingsContributionsCompanion(
                goalId: Value(goalId),
                amountCents: Value(
                  _int(map['amountCents']) ?? local.amountCents,
                ),
                date: Value(_parseDate(map['date']) ?? local.date),
                encryptedNote: Value(encryptedNote),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar un aporte de ahorro: $e');
        }
      }

      // --- DEUDAS Y PRÉSTAMOS (fase 8c) --------------------------------------
      final localDebts = await (db.select(
        db.debts,
      )..where((d) => d.profileId.equals(profileId))).get();
      final debtByUuid = {for (final d in localDebts) d.uuid: d};
      final debtIdByUuid = {for (final d in localDebts) d.uuid: d.id};

      // Compatibilidad: archivos previos a 8c no traen `debts`.
      for (final map in _asList(payload['debts'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió una deuda sin UUID o fecha de cambio.');
            continue;
          }
          final encryptedCounterparty = _decodeBlob(
            map['encryptedCounterparty'],
          );
          final encryptedNotes = _decodeBlob(map['encryptedNotes']);
          final rawDirection = _str(map['direction']);
          final direction =
              rawDirection == 'owed_to_me' || rawDirection == 'i_owe'
              ? rawDirection
              : null;
          final local = debtByUuid[uuid];
          if (local == null) {
            final id = await db
                .into(db.debts)
                .insert(
                  DebtsCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    encryptedCounterparty:
                        encryptedCounterparty ?? Uint8List(0),
                    encryptedNotes: Value(encryptedNotes),
                    direction: direction ?? 'i_owe',
                    principalCents: _int(map['principalCents']) ?? 0,
                    date: _parseDate(map['date']) ?? DateTime.now(),
                    dueDate: Value(_parseDate(map['dueDate'])),
                    isActive: Value(_bool(map['isActive']) ?? true),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            debtIdByUuid[uuid] = id;
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.debts,
            )..where((d) => d.id.equals(local.id))).write(
              DebtsCompanion(
                encryptedCounterparty: Value(
                  encryptedCounterparty ?? local.encryptedCounterparty,
                ),
                encryptedNotes: Value(encryptedNotes),
                direction: Value(direction ?? local.direction),
                principalCents: Value(
                  _int(map['principalCents']) ?? local.principalCents,
                ),
                date: Value(_parseDate(map['date']) ?? local.date),
                dueDate: Value(_parseDate(map['dueDate'])),
                isActive: Value(_bool(map['isActive']) ?? local.isActive),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar una deuda: $e');
        }
      }

      // --- PAGOS DE DEUDAS (fase 8c) -----------------------------------------
      final localDebtPayments = await (db.select(
        db.debtPayments,
      )..where((p) => p.profileId.equals(profileId))).get();
      final debtPaymentByUuid = {for (final p in localDebtPayments) p.uuid: p};
      final localTransactionsForLinks = await (db.select(
        db.transactions,
      )..where((t) => t.profileId.equals(profileId))).get();
      final transactionIdByUuid = {
        for (final t in localTransactionsForLinks) t.uuid: t.id,
      };

      for (final map in _asList(payload['debtPayments'])) {
        try {
          final uuid = _str(map['uuid']);
          final incomingUpdated = parseDateClamped(map['updatedAt']);
          if (uuid == null || uuid.isEmpty || incomingUpdated == null) {
            errors.add('Se omitió un pago de deuda sin UUID o fecha.');
            continue;
          }
          final debtId = _resolveFk(
            debtIdByUuid,
            _str(map['debtUuid']),
            'la deuda',
            errors,
          );
          if (debtId == null) continue;
          final transactionId = _resolveFk(
            transactionIdByUuid,
            _str(map['transactionUuid']),
            'el movimiento',
            errors,
          );
          final encryptedNote = _decodeBlob(map['encryptedNote']);
          final local = debtPaymentByUuid[uuid];
          if (local == null) {
            await db
                .into(db.debtPayments)
                .insert(
                  DebtPaymentsCompanion.insert(
                    profileId: profileId,
                    uuid: uuid,
                    debtId: debtId,
                    amountCents: _int(map['amountCents']) ?? 0,
                    date: _parseDate(map['date']) ?? DateTime.now(),
                    encryptedNote: Value(encryptedNote),
                    transactionId: Value(transactionId),
                    createdAt: Value(
                      _parseDate(map['createdAt']) ?? DateTime.now(),
                    ),
                    updatedAt: Value(incomingUpdated),
                    deletedAt: Value(parseDateClamped(map['deletedAt'])),
                  ),
                );
            inserted++;
          } else if (incomingUpdated.isAfter(local.updatedAt)) {
            await (db.update(
              db.debtPayments,
            )..where((p) => p.id.equals(local.id))).write(
              DebtPaymentsCompanion(
                debtId: Value(debtId),
                amountCents: Value(
                  _int(map['amountCents']) ?? local.amountCents,
                ),
                date: Value(_parseDate(map['date']) ?? local.date),
                encryptedNote: Value(encryptedNote),
                transactionId: Value(transactionId),
                updatedAt: Value(incomingUpdated),
                deletedAt: Value(parseDateClamped(map['deletedAt'])),
              ),
            );
            updated++;
          } else {
            skipped++;
          }
        } catch (e) {
          errors.add('No se pudo procesar un pago de deuda: $e');
        }
      }
    });

    return ImportReport(
      inserted: inserted,
      updated: updated,
      skipped: skipped,
      errors: List.unmodifiable(errors),
    );
  }

  // ---------------------------------------------------------------------------
  // UTILIDADES DE SERIALIZACIÓN
  // ---------------------------------------------------------------------------

  static String? _encodeDate(DateTime? value) =>
      value?.toUtc().toIso8601String();

  static String? _encodeBlob(Uint8List? blob) =>
      blob == null ? null : base64Encode(blob);

  static Uint8List? _decodeBlob(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    return base64Decode(raw);
  }

  /// Margen máximo permitido hacia el futuro en fechas importadas (anti *date poisoning*).
  static const Duration maxFutureSkew = Duration(minutes: 5);

  /// Parsea una fecha ISO-8601 y la recorta a `now + maxFutureSkew`.
  /// - `null` o cadena vacía → `null`
  /// - cadena no parseable → `now`
  /// - fecha > `now + 5min` → `now + 5min`
  static DateTime? parseDateClamped(Object? raw, {DateTime? now}) {
    if (raw is! String || raw.trim().isEmpty) return null;
    final reference = now ?? DateTime.now();
    final maxAllowed = reference.add(maxFutureSkew);
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return reference;
    return parsed.isAfter(maxAllowed) ? maxAllowed : parsed;
  }

  static DateTime? _parseDate(Object? raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  static String? _str(Object? raw) => raw is String ? raw : null;

  static int? _int(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return null;
  }

  static bool? _bool(Object? raw) => raw is bool ? raw : null;

  static String _validUnit(String? raw) =>
      raw == 'kg' || raw == 'l' || raw == 'box' ? raw! : 'unit';

  static String _validShipmentStatus(String? raw) {
    switch (raw) {
      case 'pending':
      case 'picked_up':
      case 'in_transit':
      case 'delivered':
      case 'failed':
      case 'returned':
        return raw!;
      default:
        return 'pending';
    }
  }

  static List<Map<String, dynamic>> _asList(Object? raw) {
    if (raw is! List) return const [];
    final result = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is Map) {
        result.add(Map<String, dynamic>.from(item));
      }
    }
    return result;
  }

  static int? _resolveFk(
    Map<String, int> idByUuid,
    String? uuid,
    String label,
    List<String> errors,
  ) {
    if (uuid == null || uuid.isEmpty) return null;
    final id = idByUuid[uuid];
    if (id == null) {
      errors.add('No se encontró $label referenciada ($uuid).');
    }
    return id;
  }
}

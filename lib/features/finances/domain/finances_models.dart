import 'package:flutter/foundation.dart';

@immutable
class BankAccount {
  final int id;
  final int profileId;
  final String name;
  final String currency;
  final int initialBalanceCents;
  final int currentBalanceCents;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? lastReconciliationDate;
  final int? lastReconciliationBalanceCents;
  final bool decryptionFailed;

  const BankAccount({
    required this.id,
    required this.profileId,
    required this.name,
    required this.currency,
    required this.initialBalanceCents,
    required this.currentBalanceCents,
    required this.isActive,
    required this.createdAt,
    this.lastReconciliationDate,
    this.lastReconciliationBalanceCents,
    this.decryptionFailed = false,
  });

  String get displayLabel => '$name ($currency)';
}

@immutable
class FinanceCategory {
  final int id;
  final int profileId;
  final int? parentId;
  final String name;
  final String direction; // 'income' | 'expense'
  final int? monthlyBudgetCents;
  final String? colorHex;
  final String? iconName;
  final bool decryptionFailed;

  const FinanceCategory({
    required this.id,
    required this.profileId,
    this.parentId,
    required this.name,
    required this.direction,
    this.monthlyBudgetCents,
    this.colorHex,
    this.iconName,
    this.decryptionFailed = false,
  });

  bool get isIncome => direction == 'income';
  bool get isExpense => direction == 'expense';
}

@immutable
class TransactionTemplate {
  final int id;
  final int profileId;
  final int? bankId;
  final int? categoryId;
  final String direction;
  final String name;
  final int? amountCents;
  final String? description;
  final String? note;
  final bool isAntExpense;
  final int usageCount;
  final DateTime createdAt;
  final bool decryptionFailed;

  const TransactionTemplate({
    required this.id,
    required this.profileId,
    this.bankId,
    this.categoryId,
    required this.direction,
    required this.name,
    this.amountCents,
    this.description,
    this.note,
    required this.isAntExpense,
    required this.usageCount,
    required this.createdAt,
    this.decryptionFailed = false,
  });
}

@immutable
class FinanceTransaction {
  final int id;
  final int profileId;
  final int? bankId;
  final int? categoryId;
  final int? scheduledItemId;
  final String direction;
  final bool isAntExpense;
  final int amountCents;
  final DateTime date;
  final String? periodKey;
  final int? installmentNumber;
  final String? description;
  final String? note;
  final DateTime createdAt;
  final bool decryptionFailed;

  const FinanceTransaction({
    required this.id,
    required this.profileId,
    this.bankId,
    this.categoryId,
    this.scheduledItemId,
    required this.direction,
    required this.isAntExpense,
    required this.amountCents,
    required this.date,
    this.periodKey,
    this.installmentNumber,
    this.description,
    this.note,
    required this.createdAt,
    this.decryptionFailed = false,
  });

  bool get isIncome => direction == 'income';
  bool get isExpense => direction == 'expense';
}

@immutable
class TransactionFilters {
  final String? searchQuery;
  final String? direction; // 'income' | 'expense'
  final int? bankId;
  final int? categoryId;
  final bool includeSubcategories;
  final DateTime? fromDate;
  final DateTime? toDate;
  final bool? isAntExpense;

  const TransactionFilters({
    this.searchQuery,
    this.direction,
    this.bankId,
    this.categoryId,
    this.includeSubcategories = true,
    this.fromDate,
    this.toDate,
    this.isAntExpense,
  });

  bool get hasActiveFilters =>
      (searchQuery?.trim().isNotEmpty ?? false) ||
      direction != null ||
      bankId != null ||
      categoryId != null ||
      fromDate != null ||
      toDate != null ||
      isAntExpense != null;

  bool get hasFilterChips =>
      direction != null ||
      bankId != null ||
      categoryId != null ||
      fromDate != null ||
      toDate != null ||
      isAntExpense != null;

  TransactionFilters copyWith({
    String? searchQuery,
    bool clearSearchQuery = false,
    String? direction,
    bool clearDirection = false,
    int? bankId,
    bool clearBankId = false,
    int? categoryId,
    bool clearCategoryId = false,
    bool? includeSubcategories,
    DateTime? fromDate,
    bool clearFromDate = false,
    DateTime? toDate,
    bool clearToDate = false,
    bool? isAntExpense,
    bool clearIsAntExpense = false,
  }) {
    return TransactionFilters(
      searchQuery: clearSearchQuery ? null : (searchQuery ?? this.searchQuery),
      direction: clearDirection ? null : (direction ?? this.direction),
      bankId: clearBankId ? null : (bankId ?? this.bankId),
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      includeSubcategories: includeSubcategories ?? this.includeSubcategories,
      fromDate: clearFromDate ? null : (fromDate ?? this.fromDate),
      toDate: clearToDate ? null : (toDate ?? this.toDate),
      isAntExpense: clearIsAntExpense
          ? null
          : (isAntExpense ?? this.isAntExpense),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransactionFilters &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          direction == other.direction &&
          bankId == other.bankId &&
          categoryId == other.categoryId &&
          includeSubcategories == other.includeSubcategories &&
          fromDate == other.fromDate &&
          toDate == other.toDate &&
          isAntExpense == other.isAntExpense;

  @override
  int get hashCode => Object.hash(
    searchQuery,
    direction,
    bankId,
    categoryId,
    includeSubcategories,
    fromDate,
    toDate,
    isAntExpense,
  );
}

@immutable
class CategoryBudgetProgress {
  final FinanceCategory category;
  final String currency;
  final int spentCents;
  final int budgetCents;

  const CategoryBudgetProgress({
    required this.category,
    required this.currency,
    required this.spentCents,
    required this.budgetCents,
  });

  double get rawProgress {
    if (budgetCents <= 0) return spentCents == 0 ? 0.0 : 1.0;
    return spentCents / budgetCents;
  }

  double get clampedProgress => rawProgress.clamp(0.0, 1.0).toDouble();
  bool get isOverBudget => spentCents > budgetCents;
}

@immutable
class PendingScheduledItem {
  final int id;
  final int profileId;
  final String kind;
  final int? bankId;
  final int? categoryId;
  final String name;
  final int amountCents;
  final int? dayOfMonth;
  final int intervalMonths;
  final String currency;
  final bool decryptionFailed;

  const PendingScheduledItem({
    required this.id,
    required this.profileId,
    required this.kind,
    this.bankId,
    this.categoryId,
    required this.name,
    required this.amountCents,
    this.dayOfMonth,
    required this.intervalMonths,
    required this.currency,
    this.decryptionFailed = false,
  });
}

/// Vista descifrada de una programación (ingreso, gasto fijo o cuota).
@immutable
class ScheduledItemView {
  final int id;
  final int? profileId;
  final String kind; // income | fixed_expense | installment
  final String name;
  final int amountCents;
  final int? dayOfMonth;
  final int? bankId;
  final int? categoryId;
  final bool isActive;
  final int? totalInstallments;
  final DateTime? startDate;
  final String? cardLast4;
  final int intervalMonths;
  final String? currency;
  final DateTime? createdAt;
  final bool decryptionFailed;

  const ScheduledItemView({
    required this.id,
    this.profileId,
    required this.kind,
    required this.name,
    required this.amountCents,
    this.dayOfMonth,
    this.bankId,
    this.categoryId,
    required this.isActive,
    this.totalInstallments,
    this.startDate,
    this.cardLast4,
    this.intervalMonths = 1,
    this.currency,
    this.createdAt,
    this.decryptionFailed = false,
  });

  bool get isIncome => kind == 'income';
  bool get isFixedExpense => kind == 'fixed_expense';
  bool get isInstallment => kind == 'installment';
}

/// Programado pendiente de registrar en un período (ingreso o gasto fijo).
@immutable
class PendingItemView {
  final int id;
  final int? profileId;
  final String kind; // income | fixed_expense
  final String name;
  final int amountCents;
  final int? dayOfMonth;
  final int? bankId;
  final int? categoryId;
  final String currency;
  final int intervalMonths;
  final bool decryptionFailed;

  const PendingItemView({
    required this.id,
    this.profileId,
    required this.kind,
    required this.name,
    required this.amountCents,
    this.dayOfMonth,
    this.bankId,
    this.categoryId,
    this.currency = 'USD',
    this.intervalMonths = 1,
    this.decryptionFailed = false,
  });

  bool get isIncome => kind == 'income';
  bool get isFixedExpense => kind == 'fixed_expense';
}

/// Progreso de pago de una compra en cuotas activa.
@immutable
class InstallmentProgressView {
  final int id;
  final int? profileId;
  final String kind; // installment
  final String name;
  final int amountCents;
  final int paidCount;
  final int totalCount;
  final int? nextInstallmentNumber;
  final int remainingCents;
  final int? bankId;
  final int? categoryId;
  final String currency;
  final DateTime? startDate;
  final String? cardLast4;
  final int intervalMonths;
  final bool decryptionFailed;

  const InstallmentProgressView({
    required this.id,
    this.profileId,
    this.kind = 'installment',
    required this.name,
    required this.amountCents,
    required this.paidCount,
    required this.totalCount,
    required this.nextInstallmentNumber,
    required this.remainingCents,
    this.bankId,
    this.categoryId,
    this.currency = 'USD',
    this.startDate,
    this.cardLast4,
    this.intervalMonths = 1,
    this.decryptionFailed = false,
  });

  int get pendingCount => (totalCount - paidCount).clamp(0, totalCount);
  int get installmentAmountCents => amountCents;
  bool get isComplete => nextInstallmentNumber == null || pendingCount <= 0;
}

@immutable
class CurrencyBalanceSummary {
  final String currency;
  final int expectedIncomeCents;
  final int expectedFixedExpenseCents;
  final int actualExpenseCents;
  final int remainingCents;
  final int accountsBalanceCents;

  const CurrencyBalanceSummary({
    required this.currency,
    required this.expectedIncomeCents,
    required this.expectedFixedExpenseCents,
    required this.actualExpenseCents,
    required this.remainingCents,
    required this.accountsBalanceCents,
  });
}

/// Alerta inteligente calculada a partir de los gastos del mes.
@immutable
class SmartAlert {
  /// Clave única por perfil/mes/tipo/categoría para registrar si ya se mostró.
  final String alertKey;

  /// spend_increase | budget_exceeded | ant_budget_exceeded
  final String type;
  final String message;
  final int? categoryId;
  final String? currency;

  const SmartAlert({
    required this.alertKey,
    required this.type,
    required this.message,
    this.categoryId,
    this.currency,
  });
}

@immutable
class HomeDashboardSummary {
  final DateTime month;
  final String periodKey;
  final List<CurrencyBalanceSummary> currencySummaries;
  final List<PendingScheduledItem> pendingFixedExpenses;
  final List<CategoryBudgetProgress> budgetProgress;
  final List<FinanceTransaction> recentTransactions;

  const HomeDashboardSummary({
    required this.month,
    required this.periodKey,
    required this.currencySummaries,
    required this.pendingFixedExpenses,
    required this.budgetProgress,
    required this.recentTransactions,
  });
}

/// Vista descifrada de un producto del catálogo (almacén).
@immutable
class ProductView {
  final int id;
  final String uuid;
  final String name;
  final String? description;
  final String? sku;
  final String? barcode;
  final int? categoryId;
  final String? categoryName;
  final int costCents;
  final int priceCents;
  final int minStock;
  final String unit;
  final bool isActive;
  final int currentStock;
  final bool decryptionFailed;

  const ProductView({
    required this.id,
    required this.uuid,
    required this.name,
    this.description,
    this.sku,
    this.barcode,
    this.categoryId,
    this.categoryName,
    required this.costCents,
    required this.priceCents,
    required this.minStock,
    required this.unit,
    required this.isActive,
    required this.currentStock,
    this.decryptionFailed = false,
  });

  bool get isLowStock => minStock > 0 && currentStock <= minStock;

  String get unitLabel {
    switch (unit) {
      case 'kg':
        return 'kg';
      case 'l':
        return 'L';
      case 'box':
        return 'caja';
      default:
        return 'u';
    }
  }
}

/// Vista descifrada de un movimiento de inventario.
@immutable
class MovementView {
  final int id;
  final String uuid;
  final int productId;
  final String productName;
  final String type; // 'in' | 'out' | 'adjust'
  final int quantity;
  final int? unitCostCents;
  final DateTime date;
  final String? referenceType;
  final int? referenceId;
  final String? note;
  final bool decryptionFailed;

  const MovementView({
    required this.id,
    required this.uuid,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantity,
    this.unitCostCents,
    required this.date,
    this.referenceType,
    this.referenceId,
    this.note,
    this.decryptionFailed = false,
  });

  bool get isIn => type == 'in';
  bool get isOut => type == 'out';
  int get signedQuantity => isIn ? quantity : -quantity;
}

/// Vista descifrada de un cliente (fase 7.2a).
@immutable
class CustomerView {
  final int id;
  final String uuid;
  final String name;
  final String? phone;
  final String? email;
  final String? notes;
  final bool isActive;
  final bool decryptionFailed;

  const CustomerView({
    required this.id,
    required this.uuid,
    required this.name,
    this.phone,
    this.email,
    this.notes,
    required this.isActive,
    this.decryptionFailed = false,
  });
}

/// Línea de venta con nombre de producto resuelto.
@immutable
class SaleLineView {
  final int productId;
  final String productName;
  final int quantity;
  final int unitPriceCents;
  final int lineTotalCents;
  final bool decryptionFailed;

  const SaleLineView({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPriceCents,
    required this.lineTotalCents,
    this.decryptionFailed = false,
  });
}

/// Vista descifrada de una venta con sus líneas.
@immutable
class SaleView {
  final int id;
  final String uuid;
  final DateTime date;
  final int? customerId;
  final String? customerName;
  final int bankId;
  final String bankName;
  final String bankCurrency;
  final int? transactionId;
  final int subtotalCents;
  final int taxCents;
  final int totalCents;
  final bool isPaid;
  final DateTime? paidDate;
  final String? notes;
  final List<SaleLineView> lines;
  final DateTime createdAt;
  final bool decryptionFailed;

  const SaleView({
    required this.id,
    required this.uuid,
    required this.date,
    this.customerId,
    this.customerName,
    required this.bankId,
    required this.bankName,
    this.bankCurrency = 'USD',
    this.transactionId,
    required this.subtotalCents,
    required this.taxCents,
    required this.totalCents,
    required this.isPaid,
    this.paidDate,
    this.notes,
    required this.lines,
    required this.createdAt,
    this.decryptionFailed = false,
  });

  /// Total de unidades compradas/vendidas (suma de cantidades de las líneas).
  int get itemCount => lines.fold<int>(0, (sum, line) => sum + line.quantity);

  String get itemsLabel => '$itemCount ${itemCount == 1 ? 'item' : 'items'}';
}

/// Vista descifrada de un proveedor (fase 7.2b).
@immutable
class SupplierView {
  final int id;
  final String uuid;
  final String name;
  final String? phone;
  final String? email;
  final String? notes;
  final bool isActive;
  final bool decryptionFailed;

  const SupplierView({
    required this.id,
    required this.uuid,
    required this.name,
    this.phone,
    this.email,
    this.notes,
    required this.isActive,
    this.decryptionFailed = false,
  });
}

/// Línea de compra con nombre de producto resuelto.
@immutable
class PurchaseLineView {
  final int productId;
  final String productName;
  final int quantity;
  final int unitCostCents;
  final int lineTotalCents;
  final bool decryptionFailed;

  const PurchaseLineView({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitCostCents,
    required this.lineTotalCents,
    this.decryptionFailed = false,
  });
}

/// Vista descifrada de una compra con sus líneas.
@immutable
class PurchaseView {
  final int id;
  final String uuid;
  final DateTime date;
  final int? supplierId;
  final String? supplierName;
  final int bankId;
  final String bankName;
  final String bankCurrency;
  final int? transactionId;
  final int subtotalCents;
  final int taxCents;
  final int totalCents;
  final bool isPaid;
  final DateTime? paidDate;
  final String? notes;
  final List<PurchaseLineView> lines;
  final DateTime createdAt;
  final bool decryptionFailed;

  const PurchaseView({
    required this.id,
    required this.uuid,
    required this.date,
    this.supplierId,
    this.supplierName,
    required this.bankId,
    required this.bankName,
    this.bankCurrency = 'USD',
    this.transactionId,
    required this.subtotalCents,
    required this.taxCents,
    required this.totalCents,
    required this.isPaid,
    this.paidDate,
    this.notes,
    required this.lines,
    required this.createdAt,
    this.decryptionFailed = false,
  });

  /// Total de unidades compradas (suma de cantidades de las líneas).
  int get itemCount => lines.fold<int>(0, (sum, line) => sum + line.quantity);

  String get itemsLabel => '$itemCount ${itemCount == 1 ? 'item' : 'items'}';
}

/// Evento del historial de un envío (append-only).
@immutable
class ShipmentEventView {
  final String status;
  final String? note;
  final DateTime createdAt;
  final bool decryptionFailed;

  const ShipmentEventView({
    required this.status,
    this.note,
    required this.createdAt,
    this.decryptionFailed = false,
  });
}

/// Vista descifrada de un envío con su historial de eventos.
@immutable
class ShipmentView {
  final int id;
  final String uuid;
  final int? saleId;
  final String? saleShortLabel;
  final String carrier;
  final String? trackingNumber;
  final String recipientName;
  final String address;
  final String? notes;
  final String status;
  final int costCents;
  final bool isPaid;
  final DateTime? shippedDate;
  final DateTime? estimatedDeliveryDate;
  final DateTime? deliveredDate;
  final DateTime createdAt;
  final List<ShipmentEventView> events;
  final bool decryptionFailed;

  const ShipmentView({
    required this.id,
    required this.uuid,
    this.saleId,
    this.saleShortLabel,
    required this.carrier,
    this.trackingNumber,
    required this.recipientName,
    required this.address,
    this.notes,
    required this.status,
    required this.costCents,
    required this.isPaid,
    this.shippedDate,
    this.estimatedDeliveryDate,
    this.deliveredDate,
    required this.createdAt,
    required this.events,
    this.decryptionFailed = false,
  });

  bool get isOpen =>
      status == 'pending' || status == 'picked_up' || status == 'in_transit';
}

/// Vista descifrada de una meta de ahorro con su avance calculado.
@immutable
class SavingsGoalView {
  final int id;
  final String uuid;
  final String name; // descifrado
  final String? notes;
  final int targetCents;
  final int currentCents; // SUM(contributions no deleted)
  final int? bankId;
  final String? bankName;
  final DateTime? deadline;
  final bool isActive;
  final DateTime createdAt;
  final bool decryptionFailed;

  const SavingsGoalView({
    required this.id,
    required this.uuid,
    required this.name,
    this.notes,
    required this.targetCents,
    required this.currentCents,
    this.bankId,
    this.bankName,
    this.deadline,
    required this.isActive,
    required this.createdAt,
    this.decryptionFailed = false,
  });

  // Derivados
  int get remainingCents => targetCents - currentCents;
  double get progress =>
      targetCents == 0 ? 0 : (currentCents / targetCents).clamp(0.0, 1.0);
  bool get isCompleted => currentCents >= targetCents && targetCents > 0;
  bool get isOverdue =>
      deadline != null && !isCompleted && DateTime.now().isAfter(deadline!);
  int? get daysRemaining => deadline?.difference(DateTime.now()).inDays;
}

/// Vista descifrada de un aporte/retiro de una meta de ahorro.
@immutable
class SavingsContributionView {
  final int id;
  final String uuid;
  final int goalId;
  final int amountCents; // + aporte / - retiro
  final DateTime date;
  final String? note; // descifrado
  final bool decryptionFailed;

  const SavingsContributionView({
    required this.id,
    required this.uuid,
    required this.goalId,
    required this.amountCents,
    required this.date,
    this.note,
    this.decryptionFailed = false,
  });
}

/// Vista descifrada de una deuda o préstamo con su total pagado calculado.
@immutable
class DebtView {
  final int id;
  final String uuid;
  final String counterparty; // descifrado
  final String? notes;
  final String direction; // owed_to_me | i_owe
  final int principalCents;
  final int totalPaidCents; // SUM(payments no deleted)
  final DateTime date;
  final DateTime? dueDate;
  final bool isActive;
  final DateTime createdAt;
  final bool decryptionFailed;

  const DebtView({
    required this.id,
    required this.uuid,
    required this.counterparty,
    this.notes,
    required this.direction,
    required this.principalCents,
    required this.totalPaidCents,
    required this.date,
    this.dueDate,
    required this.isActive,
    required this.createdAt,
    this.decryptionFailed = false,
  });

  // Derivados
  int get remainingCents => principalCents - totalPaidCents;
  double get progress => principalCents == 0
      ? 0
      : (totalPaidCents / principalCents).clamp(0.0, 1.0);
  bool get isFullyPaid => remainingCents <= 0;
  bool get isOverdue =>
      dueDate != null && !isFullyPaid && DateTime.now().isAfter(dueDate!);
  int? get daysRemaining => dueDate?.difference(DateTime.now()).inDays;
}

/// Vista descifrada de un pago asociado a una deuda.
@immutable
class DebtPaymentView {
  final int id;
  final String uuid;
  final int debtId;
  final int amountCents; // siempre positivo
  final DateTime date;
  final String? note; // descifrado
  final int? transactionId; // link a Transactions
  final bool decryptionFailed;

  const DebtPaymentView({
    required this.id,
    required this.uuid,
    required this.debtId,
    required this.amountCents,
    required this.date,
    this.note,
    this.transactionId,
    this.decryptionFailed = false,
  });
}

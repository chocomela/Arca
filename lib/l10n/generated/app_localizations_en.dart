// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Finances';

  @override
  String get commonSave => 'Save';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonClose => 'Close';

  @override
  String get commonSearch => 'Search';

  @override
  String get commonClearSearch => 'Clear search';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonLoading => 'Loading...';

  @override
  String get commonSaving => 'Saving...';

  @override
  String get commonYes => 'Yes';

  @override
  String get commonNo => 'No';

  @override
  String get commonOk => 'OK';

  @override
  String get commonBack => 'Back';

  @override
  String get commonNext => 'Next';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonOptional => 'Optional';

  @override
  String get commonActions => 'Actions';

  @override
  String get commonStatus => 'Status';

  @override
  String get commonDate => 'Date';

  @override
  String get commonAmount => 'Amount';

  @override
  String get commonNotes => 'Notes';

  @override
  String get commonDescription => 'Description';

  @override
  String get commonName => 'Name';

  @override
  String get commonTotal => 'Total';

  @override
  String get commonError => 'Error';

  @override
  String get commonNoResults => 'No results';

  @override
  String get commonSelectDate => 'Select date';

  @override
  String get commonChange => 'Change';

  @override
  String get commonRemove => 'Remove';

  @override
  String get charts_title => 'Charts';

  @override
  String get charts_shareTooltip => 'Share Excel summary';

  @override
  String get charts_refreshTooltip => 'Refresh';

  @override
  String get charts_shareSubject => 'Financial summary';

  @override
  String charts_shareText(String fileName) {
    return 'Finance summary in Excel ($fileName)';
  }

  @override
  String get charts_shareError => 'Could not share the Excel summary.';

  @override
  String get charts_sectionThisMonth => 'This month';

  @override
  String get charts_sectionLastSixMonths => 'Last 6 months';

  @override
  String get charts_expensesByCategory => 'Expenses by category';

  @override
  String get charts_fixedVariableAnt => 'Fixed, variable and ant';

  @override
  String get charts_antExpensesByCategory => 'Ant expenses by category';

  @override
  String get charts_incomeVsExpenses => 'Income vs. expenses';

  @override
  String get charts_monthlyBalance => 'Monthly balance';

  @override
  String charts_projectionSummary(String spent, String projected) {
    return 'Spent so far: $spent. End-of-month projection: $projected';
  }

  @override
  String get charts_noMovementsLastSixMonths =>
      'No activity in the last 6 months';

  @override
  String get charts_noExpensesThisMonth => 'No expenses this month';

  @override
  String get charts_noAntExpensesThisMonth => 'No ant expenses this month';

  @override
  String get charts_surplus => 'Surplus';

  @override
  String get charts_deficit => 'Deficit';

  @override
  String get charts_income => 'Income';

  @override
  String get charts_expenses => 'Expenses';

  @override
  String get charts_fixed => 'Fixed';

  @override
  String get charts_variable => 'Variable';

  @override
  String get charts_ant => 'Ant';

  @override
  String charts_netTooltip(String month, String amount) {
    return '$month\nNet: $amount';
  }

  @override
  String charts_incomeTooltip(String month, String amount) {
    return '$month\nIncome: $amount';
  }

  @override
  String charts_expenseTooltip(String month, String amount) {
    return '$month\nExpenses: $amount';
  }

  @override
  String charts_barTooltip(String label, String amount, int percent) {
    return '$label: $amount ($percent% of total)';
  }

  @override
  String get charts_noPreviousMonthData => 'No data for last month';

  @override
  String charts_comparisonIncrease(int percent) {
    return '▲ +$percent% vs last month';
  }

  @override
  String charts_comparisonDecrease(int percent) {
    return '▼ $percent% vs last month';
  }

  @override
  String get charts_comparisonEqual => '= same as last month';

  @override
  String get charts_others => 'Others';

  @override
  String get lan_sendTitle => 'Send over LAN';

  @override
  String get lan_receiveTitle => 'Receive over LAN';

  @override
  String get lan_sendIntro =>
      'Open \"Receive over LAN\" on the other device and scan its QR code, or enter its details manually.';

  @override
  String get lan_scanQr => 'Scan QR';

  @override
  String get lan_connectionDetails => 'Connection details';

  @override
  String get lan_ipAddress => 'IP address';

  @override
  String get lan_port => 'Port';

  @override
  String get lan_code => 'Code';

  @override
  String get lan_sending => 'Sending...';

  @override
  String get lan_sendButton => 'Send';

  @override
  String get lan_sendComplete => 'Send complete';

  @override
  String lan_importSummary(int inserted, int updated, int skipped) {
    return '$inserted new, $updated updated, $skipped skipped.';
  }

  @override
  String get lan_qrRead => 'QR code read. Review the details and tap Send.';

  @override
  String get lan_invalidQr => 'Invalid QR';

  @override
  String get lan_cameraUnavailable =>
      'Could not use the camera. You can enter the details manually.';

  @override
  String get lan_pointCamera => 'Point the camera at the receiver\'s QR code';

  @override
  String get lan_receiveComplete => 'Receive complete';

  @override
  String get lan_warnings => 'Warnings';

  @override
  String get lan_done => 'Done';

  @override
  String get lan_startingServer => 'Starting receiver...';

  @override
  String get lan_scanThisCode => 'Scan this code from the other device';

  @override
  String lan_ipPort(String host, int port) {
    return 'IP: $host · Port: $port';
  }

  @override
  String lan_codeValue(String token) {
    return 'Code: $token';
  }

  @override
  String get lan_orEnterManually =>
      'You can also enter these details manually on the other device.';

  @override
  String get lan_receivingData => 'Receiving data and merging it...';

  @override
  String get lan_waitingConnection => 'Waiting for connection...';

  @override
  String get reports_title => 'Business reports';

  @override
  String reports_from(String date) {
    return 'From: $date';
  }

  @override
  String reports_to(String date) {
    return 'To: $date';
  }

  @override
  String get reports_monthlyProfit => 'Monthly profit';

  @override
  String get reports_monthlyProfitSubtitle =>
      'Based on monthly purchases and sales';

  @override
  String get reports_topProductsByRevenue => 'Top products by revenue';

  @override
  String reports_units(int quantity) {
    String _temp0 = intl.Intl.pluralLogic(
      quantity,
      locale: localeName,
      other: '$quantity units',
      one: '1 unit',
    );
    return '$_temp0';
  }

  @override
  String get reports_topProductsByQuantity => 'Top products by quantity';

  @override
  String get reports_marginByProduct => 'Margin by product';

  @override
  String get reports_topCustomers => 'Top customers';

  @override
  String get reports_slowMovers => 'Slow-moving products';

  @override
  String get reports_slowMoversSubtitle => 'No sales in 30 days';

  @override
  String get reports_noData => 'No data';

  @override
  String get reports_sales => 'Sales';

  @override
  String get reports_purchases => 'Purchases';

  @override
  String get reports_profit => 'Profit';

  @override
  String reports_monthSummary(String sales, String purchases, String profit) {
    return 'Sales: $sales · Purchases: $purchases · Profit: $profit';
  }

  @override
  String reports_priceCost(String price, String cost) {
    return 'Price: $price · Cost: $cost';
  }

  @override
  String reports_soldEstimatedMargin(int quantity, String margin) {
    return 'sold $quantity · estimated margin $margin';
  }

  @override
  String reports_customerStats(int count, String revenue) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count orders',
      one: '1 order',
      zero: '0 orders',
    );
    return '$_temp0 · $revenue';
  }

  @override
  String reports_stockNoSales(int stock, String unit) {
    return 'Stock: $stock $unit · no sales in 30 days';
  }

  @override
  String profile_unlockTitle(String name) {
    return 'Unlock \"$name\"';
  }

  @override
  String profile_lockoutMessage(int seconds) {
    return 'Profile temporarily locked. Wait $seconds s or use your recovery code.';
  }

  @override
  String get profile_recoveryCodeLabel => 'Recovery code';

  @override
  String get profile_pinLabel4Or6 => 'PIN (4 or 6 digits)';

  @override
  String get profile_useBiometric => 'Use biometrics';

  @override
  String get profile_backToPin => 'Back to PIN';

  @override
  String get profile_useRecoveryCode => 'Use recovery code';

  @override
  String get profile_unlockButton => 'Unlock';

  @override
  String get profile_unlockFailed =>
      'Could not unlock the profile. Please try again.';

  @override
  String get profile_unlockBiometricFailed =>
      'Could not unlock with biometrics.';

  @override
  String get profile_pickerTitle => 'Select a profile';

  @override
  String profile_lockedWait(String countdown) {
    return 'Locked · wait $countdown';
  }

  @override
  String profile_lastUsed(String date) {
    return 'Last used: $date';
  }

  @override
  String get profile_noRecentUse => 'Not used recently';

  @override
  String profile_maxProfilesReached(int count) {
    return 'Limit of $count profiles reached.';
  }

  @override
  String get profile_newProfile => 'New profile';

  @override
  String get profile_createFailed =>
      'Could not create the profile. Please try again.';

  @override
  String get profile_recoveryCodeCopied => 'Recovery code copied to clipboard.';

  @override
  String get profile_setupSubtitle =>
      'Set a name and a PIN to protect your financial data.';

  @override
  String get profile_profileType => 'Profile type';

  @override
  String get profile_typePersonal => 'Personal';

  @override
  String get profile_typeBusiness => 'Business';

  @override
  String get profile_businessName => 'Business name';

  @override
  String get profile_businessFeatures =>
      'You\'ll be able to manage products, stock, sales and purchases';

  @override
  String get profile_profileNameLabel => 'Profile name';

  @override
  String get profile_profileNameHint => 'e.g. Personal';

  @override
  String get profile_nameRequired => 'Enter a name for the profile.';

  @override
  String get profile_nameTooLong => 'Maximum 40 characters.';

  @override
  String get profile_pinLengthLabel => 'PIN length';

  @override
  String profile_pinDigits(int count) {
    return '$count digits';
  }

  @override
  String profile_pinFieldLabel(int count) {
    return 'PIN ($count digits)';
  }

  @override
  String profile_pinLengthError(int count) {
    return 'The PIN must be $count digits long.';
  }

  @override
  String get profile_confirmPin => 'Confirm PIN';

  @override
  String get profile_pinMismatch => 'PINs do not match.';

  @override
  String get profile_creatingProfile => 'Creating profile...';

  @override
  String get profile_createProfileButton => 'Create profile';

  @override
  String get profile_saveRecoveryCodeTitle => 'Save your recovery code';

  @override
  String get profile_recoveryCodeWarning =>
      'This code is shown only once when the profile is created. If you forget your PIN, it will be the only way to recover your data.';

  @override
  String get profile_copyButton => 'Copy';

  @override
  String get profile_recoveryCodeConfirmed =>
      'I copied it and saved it in a safe place';

  @override
  String get profile_welcomeTitle => 'Welcome to Arca';

  @override
  String get profile_firstProfileSubtitle =>
      'Create your first profile to protect your finances on this device.';

  @override
  String get txTitle => 'Transactions';

  @override
  String get txLoadMore => 'Load more';

  @override
  String get txSearchHint => 'Search by description or note...';

  @override
  String get txMultipleSelection => 'Multiple selection';

  @override
  String get txNewTransaction => 'New transaction';

  @override
  String get txCancelSelection => 'Cancel selection';

  @override
  String get txSelectAll => 'Select all';

  @override
  String get txDeleteSelected => 'Delete selected';

  @override
  String txSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get txSelectMultiple => 'Select multiple';

  @override
  String get txDelete => 'Delete';

  @override
  String get txUndo => 'Undo';

  @override
  String get txAccount => 'Account';

  @override
  String get txAccountBankLabel => 'Account / Bank *';

  @override
  String get txDeletedAccount => 'Deleted account';

  @override
  String get txIncome => 'Income';

  @override
  String get txExpense => 'Expense';

  @override
  String get txIncomePlural => 'Income';

  @override
  String get txExpensesPlural => 'Expenses';

  @override
  String get txAntBadge => 'Ant';

  @override
  String get txAntPlural => 'Ant expenses';

  @override
  String get txAntExpense => 'Ant expense';

  @override
  String get txAntExpenseSubtitle => 'Small daily expenses that add up';

  @override
  String get txType => 'Type';

  @override
  String get txCategory => 'Category';

  @override
  String get txClassification => 'Classification';

  @override
  String get txNoCategory => 'No category';

  @override
  String get txFilterByType => 'Filter by type';

  @override
  String get txFilterByAccount => 'Filter by account';

  @override
  String get txFilterByCategory => 'Filter by category';

  @override
  String get txFilterByDate => 'Filter by date';

  @override
  String get txFilterAll => 'All';

  @override
  String get txFilterExpensesOnly => 'Expenses only';

  @override
  String get txFilterIncomeOnly => 'Income only';

  @override
  String get txFilterAntExpensesOnly => 'Ant expenses only';

  @override
  String get txFilterAllAccounts => 'All accounts';

  @override
  String get txFilterAllCategories => 'All categories';

  @override
  String get txAnyDate => 'Any date';

  @override
  String get txThisMonth => 'This month';

  @override
  String get txLast7Days => 'Last 7 days';

  @override
  String get txCustomRange => 'Choose custom range...';

  @override
  String get txClearFilters => 'Clear';

  @override
  String get txEmptyFiltered => 'No transactions match the filters';

  @override
  String get txEmptyFilteredHint => 'Try changing the search or filters.';

  @override
  String get txEmpty => 'No transactions yet';

  @override
  String get txEmptyHint =>
      'Use the + button to record your first transaction.';

  @override
  String get txNewIncome => 'New income';

  @override
  String get txNewExpense => 'New expense';

  @override
  String get txQuickIncome => 'Quick income';

  @override
  String get txQuickExpense => 'Quick expense';

  @override
  String get txIncomeSaved => 'Income recorded.';

  @override
  String get txExpenseSaved => 'Expense recorded.';

  @override
  String get txDuplicate => 'Duplicate';

  @override
  String get txDuplicated => 'Transaction duplicated.';

  @override
  String txDeletedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions deleted.',
      one: 'Transaction deleted.',
    );
    return '$_temp0';
  }

  @override
  String get txErrorNoAccount =>
      'You must select or create an account before saving.';

  @override
  String get txErrorInvalidAmount => 'Enter a valid amount greater than zero.';

  @override
  String get txErrorEnterAmount => 'Enter an amount.';

  @override
  String get txErrorInvalidExpression => 'Invalid math expression.';

  @override
  String get txErrorNegativeAmount => 'The amount cannot be negative.';

  @override
  String get txErrorAmountPositive => 'The amount must be greater than zero.';

  @override
  String get txSaveFailed => 'Could not save the transaction. Try again.';

  @override
  String get txSelectAccount => 'Select an account.';

  @override
  String get txNoActiveAccounts =>
      'No active accounts. Create an account in Settings to record transactions.';

  @override
  String get txCategoryOptional => 'Category (optional)';

  @override
  String get txDescriptionHint => 'E.g. Lunch, coffee, electricity bill...';

  @override
  String get txNote => 'Note';

  @override
  String get txNoteOptional => 'Note (optional)';

  @override
  String get txSaveAsTemplate => 'Save as template';

  @override
  String get txSaveAsTemplateSubtitle => 'Reuse this transaction with one tap';

  @override
  String get txTemplateNameOptional => 'Template name (optional)';

  @override
  String get txTemplateNameHint =>
      'If left empty, the description will be used';

  @override
  String get txSaveTransaction => 'Save transaction';

  @override
  String get txQuickTemplates => 'Quick templates';

  @override
  String get txAmountHint => '0.00 or 12*3';

  @override
  String get txCompleteOperation => 'Complete the operation (e.g. 12*3)';

  @override
  String get txCalculateResult => 'Calculate result';

  @override
  String get txDismissAlert => 'Dismiss alert';

  @override
  String get products_activate => 'Activate';

  @override
  String get products_activated => 'Product activated.';

  @override
  String get products_active => 'Active';

  @override
  String get products_activeSubtitle => 'Inactive products are not offered';

  @override
  String get products_adjustAction => 'Adjust';

  @override
  String get products_adjustIn => 'Adjust (+)';

  @override
  String get products_adjustOut => 'Adjust (-)';

  @override
  String get products_allProducts => 'All products';

  @override
  String get products_barcode => 'Barcode';

  @override
  String get products_category => 'Category';

  @override
  String get products_clearFilters => 'Clear filters';

  @override
  String products_codeValue(Object value) {
    return 'Code: $value';
  }

  @override
  String get products_cost => 'Cost';

  @override
  String products_costValue(Object amount) {
    return 'Cost $amount';
  }

  @override
  String products_currentStockValue(Object stock, Object unit) {
    return 'Current stock: $stock $unit';
  }

  @override
  String get products_deactivate => 'Deactivate';

  @override
  String get products_deactivated => 'Product deactivated.';

  @override
  String get products_delete => 'Delete';

  @override
  String products_deleteConfirm(Object name) {
    return 'Delete \"$name\"? Inventory movements will be kept.';
  }

  @override
  String get products_deleteTitle => 'Delete product';

  @override
  String get products_deleted => 'Product deleted.';

  @override
  String get products_detailTitle => 'Product';

  @override
  String get products_details => 'Product details';

  @override
  String get products_editTitle => 'Edit product';

  @override
  String get products_emptySubtitle =>
      'Tap \"New product\" to add the first one.';

  @override
  String get products_emptyTitle => 'No products yet';

  @override
  String get products_errCostPriceNonNegative =>
      'Cost and price must be greater than or equal to 0.';

  @override
  String get products_errInvalidExpression => 'Invalid expression.';

  @override
  String get products_errMinStockNegative =>
      'Minimum stock cannot be negative.';

  @override
  String get products_errNameRequired => 'Enter a product name.';

  @override
  String get products_errNonNegative => 'Cannot be negative.';

  @override
  String get products_errReviewCostPrice => 'Check the cost and sale price.';

  @override
  String get products_errSaveFailed => 'Could not save the product.';

  @override
  String get products_filterByProduct => 'Filter by product';

  @override
  String get products_from => 'From';

  @override
  String products_fromDate(Object date) {
    return 'From: $date';
  }

  @override
  String get products_inactive => 'Inactive';

  @override
  String get products_lowStockBadge => 'Low stock';

  @override
  String get products_lowStockOnly => 'Low stock only';

  @override
  String get products_minStock => 'Minimum stock';

  @override
  String products_minStockValue(Object stock, Object unit) {
    return 'Minimum stock: $stock $unit';
  }

  @override
  String get products_movementIn => 'In';

  @override
  String products_movementInQty(Object quantity) {
    return 'In · +$quantity';
  }

  @override
  String get products_movementOut => 'Out';

  @override
  String products_movementOutQty(Object quantity) {
    return 'Out · -$quantity';
  }

  @override
  String get products_movementsLoadError => 'Could not load movements.';

  @override
  String get products_new => 'New product';

  @override
  String get products_noMovements => 'No inventory movements';

  @override
  String get products_noMovementsFiltered => 'Try other filters.';

  @override
  String get products_noMovementsHint =>
      'Record an in or out movement from a product.';

  @override
  String get products_noMovementsRecorded => 'No movements recorded';

  @override
  String get products_noResultsSubtitle =>
      'Try another term or clear the filters.';

  @override
  String get products_notFound => 'Product not found.';

  @override
  String get products_recentMovements => 'Recent movements';

  @override
  String get products_salePrice => 'Sale price';

  @override
  String get products_salePriceLabel => 'Sale price';

  @override
  String get products_searchHint => 'Name, SKU, or barcode';

  @override
  String get products_searchLabel => 'Search product';

  @override
  String products_skuValue(Object sku) {
    return 'SKU: $sku';
  }

  @override
  String products_stockLabel(Object stock, Object unit) {
    return 'Stock: $stock $unit';
  }

  @override
  String products_stockSummary(Object stock, Object unit) {
    return 'Stock $stock $unit';
  }

  @override
  String get products_tabMovements => 'Movements';

  @override
  String get products_tabProducts => 'Products';

  @override
  String get products_title => 'Warehouse';

  @override
  String get products_to => 'To';

  @override
  String products_toDate(Object date) {
    return 'To: $date';
  }

  @override
  String get products_uncategorized => 'Uncategorized';

  @override
  String get products_unit => 'Unit';

  @override
  String get products_unitBox => 'Box';

  @override
  String get products_unitKg => 'Kilogram (kg)';

  @override
  String get products_unitL => 'Liter (l)';

  @override
  String get products_unitUnit => 'Unit';

  @override
  String get products_viewAll => 'View all';

  @override
  String get purchases_addProduct => 'Add product';

  @override
  String get purchases_bank => 'Bank';

  @override
  String get purchases_clearDates => 'Clear dates';

  @override
  String get purchases_created => 'Purchase created';

  @override
  String purchases_dateWithValue(Object date) {
    return 'Date: $date';
  }

  @override
  String get purchases_deleteAction => 'Delete';

  @override
  String get purchases_deleteFailed => 'Could not delete the purchase.';

  @override
  String get purchases_deleteMessage =>
      'Delete this purchase? Product stock will decrease and the related expense will be removed.';

  @override
  String get purchases_deleteTitle => 'Delete purchase';

  @override
  String get purchases_deleted => 'Purchase deleted.';

  @override
  String get purchases_detailTitle => 'Purchase details';

  @override
  String get purchases_emptyFilteredSubtitle =>
      'Try another status or date range.';

  @override
  String get purchases_emptyFilteredTitle => 'No purchases for this filter';

  @override
  String get purchases_emptySubtitle =>
      'Tap \"New purchase\" to record the first one.';

  @override
  String get purchases_emptyTitle => 'No purchases yet';

  @override
  String get purchases_errorAddProduct =>
      'Add at least one product to the purchase.';

  @override
  String get purchases_errorInvalidTax => 'The tax is invalid.';

  @override
  String get purchases_errorLocked =>
      'You must unlock a profile to view the purchase.';

  @override
  String get purchases_errorNegativeCost => 'Cost cannot be negative.';

  @override
  String get purchases_errorQuantity =>
      'The quantity of each line must be greater than zero.';

  @override
  String get purchases_errorSelectBank => 'Select a bank.';

  @override
  String get purchases_errorSelectProduct =>
      'Select a product on each purchase line.';

  @override
  String get purchases_errorUnitCost => 'Enter a valid unit cost.';

  @override
  String get purchases_filterAll => 'All';

  @override
  String get purchases_filterPaid => 'Paid';

  @override
  String get purchases_filterUnpaid => 'Pending payment';

  @override
  String get purchases_from => 'From';

  @override
  String purchases_fromWithDate(Object date) {
    return 'From: $date';
  }

  @override
  String get purchases_loadFailed => 'Could not load the purchase.';

  @override
  String get purchases_markPaid => 'Mark as paid';

  @override
  String get purchases_markUnpaid => 'Mark as pending';

  @override
  String get purchases_markedPaid => 'Purchase marked as paid.';

  @override
  String get purchases_markedUnpaid => 'Purchase marked as pending payment.';

  @override
  String get purchases_new => 'New purchase';

  @override
  String get purchases_noSupplier => 'No supplier';

  @override
  String get purchases_notFound => 'The selected purchase does not exist.';

  @override
  String get purchases_paidDate => 'Payment date';

  @override
  String get purchases_product => 'Product';

  @override
  String purchases_productNumbered(Object number) {
    return 'Product $number';
  }

  @override
  String get purchases_products => 'Products';

  @override
  String get purchases_quantity => 'Quantity';

  @override
  String get purchases_removeLine => 'Remove line';

  @override
  String get purchases_saveFailed => 'Could not save the purchase.';

  @override
  String get purchases_selectBank => 'Select a bank';

  @override
  String get purchases_statusPaid => 'Paid';

  @override
  String get purchases_statusPending => 'Pending';

  @override
  String purchases_stockPreview(
    Object current,
    Object unit,
    Object qty,
    Object after,
  ) {
    return 'Current stock: $current $unit · after: $current+$qty = $after $unit';
  }

  @override
  String get purchases_subtotal => 'Subtotal';

  @override
  String get purchases_supplier => 'Supplier';

  @override
  String get purchases_tax => 'Tax';

  @override
  String get purchases_title => 'Purchases';

  @override
  String get purchases_to => 'To';

  @override
  String purchases_toWithDate(Object date) {
    return 'To: $date';
  }

  @override
  String get purchases_undo => 'Undo';

  @override
  String get purchases_unitCost => 'Unit cost';

  @override
  String get purchases_viewDetail => 'View details';

  @override
  String get suppliers_activate => 'Activate';

  @override
  String get suppliers_activated => 'Supplier activated.';

  @override
  String get suppliers_active => 'Active';

  @override
  String get suppliers_deactivate => 'Deactivate';

  @override
  String get suppliers_deactivated => 'Supplier deactivated.';

  @override
  String get suppliers_deleteAction => 'Delete';

  @override
  String suppliers_deleteMessage(Object name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get suppliers_deleteTitle => 'Delete supplier';

  @override
  String get suppliers_deleted => 'Supplier deleted.';

  @override
  String get suppliers_editTitle => 'Edit supplier';

  @override
  String get suppliers_email => 'Email';

  @override
  String get suppliers_emptySearchSubtitle => 'Try another search term.';

  @override
  String get suppliers_emptySubtitle =>
      'Tap \"New supplier\" to add the first one.';

  @override
  String get suppliers_emptyTitle => 'No suppliers yet';

  @override
  String get suppliers_errorEmail => 'Enter a valid email.';

  @override
  String get suppliers_errorName => 'Enter a supplier name.';

  @override
  String get suppliers_inactive => 'Inactive';

  @override
  String get suppliers_new => 'New supplier';

  @override
  String get suppliers_phone => 'Phone';

  @override
  String get suppliers_saveFailed => 'Could not save the supplier.';

  @override
  String get suppliers_searchHint => 'Name, phone, or email';

  @override
  String get suppliers_searchLabel => 'Search supplier';

  @override
  String get suppliers_title => 'Suppliers';

  @override
  String get sales_addProduct => 'Add product';

  @override
  String get sales_bank => 'Bank';

  @override
  String get sales_clearDates => 'Clear dates';

  @override
  String get sales_created => 'Sale created';

  @override
  String get sales_customer => 'Customer';

  @override
  String sales_dateLabel(Object date) {
    return 'Date: $date';
  }

  @override
  String get sales_deleteConfirm =>
      'Delete this sale? Product stock will be restored and the related income will be removed.';

  @override
  String get sales_deleteSale => 'Delete sale';

  @override
  String get sales_deleted => 'Sale deleted.';

  @override
  String get sales_emptyFilterSubtitle => 'Try another status or date range.';

  @override
  String get sales_emptyFilterTitle => 'No sales for this filter';

  @override
  String get sales_emptySubtitle => 'Tap \"New sale\" to record the first one.';

  @override
  String get sales_emptyTitle => 'No sales yet';

  @override
  String get sales_errorAddProduct => 'Add at least one product to the sale.';

  @override
  String get sales_errorNegativePrice => 'Price cannot be negative.';

  @override
  String get sales_errorQuantity =>
      'The quantity of each line must be greater than zero.';

  @override
  String get sales_errorSave => 'Could not save the sale.';

  @override
  String get sales_errorSelectBank => 'Select a bank.';

  @override
  String get sales_errorSelectLineProduct =>
      'Select a product on each sale line.';

  @override
  String get sales_errorTax => 'The tax is invalid.';

  @override
  String get sales_errorUnitPrice => 'Enter a valid unit price.';

  @override
  String get sales_filterAll => 'All';

  @override
  String get sales_filterPaid => 'Paid';

  @override
  String get sales_filterUnpaid => 'Pending collection';

  @override
  String get sales_from => 'From';

  @override
  String sales_fromDate(Object date) {
    return 'From: $date';
  }

  @override
  String sales_insufficientStock(Object available, Object requested) {
    return 'Insufficient stock: $available available, requesting $requested';
  }

  @override
  String get sales_markPaid => 'Mark as paid';

  @override
  String get sales_markUnpaid => 'Mark as pending';

  @override
  String get sales_markedPaid => 'Sale marked as paid.';

  @override
  String get sales_markedUnpaid => 'Sale marked as pending collection.';

  @override
  String get sales_newSale => 'New sale';

  @override
  String get sales_noCustomer => 'No customer';

  @override
  String get sales_paymentDate => 'Payment date';

  @override
  String get sales_product => 'Product';

  @override
  String sales_productNumber(Object number) {
    return 'Product $number';
  }

  @override
  String get sales_products => 'Products';

  @override
  String get sales_quantity => 'Quantity';

  @override
  String get sales_removeLine => 'Remove line';

  @override
  String get sales_selectBank => 'Select a bank';

  @override
  String get sales_statusPaid => 'Paid';

  @override
  String get sales_statusPending => 'Pending';

  @override
  String sales_stockAvailable(Object stock, Object unit) {
    return 'Available stock: $stock $unit';
  }

  @override
  String get sales_subtotal => 'Subtotal';

  @override
  String get sales_tax => 'Tax';

  @override
  String get sales_title => 'Sales';

  @override
  String get sales_to => 'To';

  @override
  String sales_toDate(Object date) {
    return 'To: $date';
  }

  @override
  String get sales_undo => 'Undo';

  @override
  String get sales_unitPrice => 'Unit price';

  @override
  String get sales_viewDetail => 'View details';

  @override
  String get customers_newCustomer => 'New customer';

  @override
  String get savings_activate => 'Activate';

  @override
  String get savings_clearDeadline => 'Remove deadline';

  @override
  String savings_daysRemaining(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
      zero: 'Due today',
    );
    return '$_temp0';
  }

  @override
  String get savings_deactivate => 'Deactivate';

  @override
  String get savings_deadlineLabel => 'Deadline';

  @override
  String savings_deadlineWithDate(Object date) {
    return 'Deadline: $date';
  }

  @override
  String savings_deadlineWithDateStatus(Object date, Object status) {
    return 'Deadline: $date · $status';
  }

  @override
  String get savings_deleteAction => 'Delete';

  @override
  String savings_deleteGoalConfirm(Object name) {
    return 'Delete \"$name\"? Its contributions will no longer be shown.';
  }

  @override
  String get savings_deleteGoalTitle => 'Delete savings goal';

  @override
  String get savings_editGoalTitle => 'Edit savings goal';

  @override
  String get savings_emptySubtitle =>
      'Tap \"New goal\" to start saving for your goals.';

  @override
  String get savings_emptyTitle => 'No savings goals yet';

  @override
  String get savings_goalActivated => 'Goal activated.';

  @override
  String get savings_goalActiveStatus => 'Active goal';

  @override
  String get savings_goalCompleted => 'Goal completed';

  @override
  String savings_goalCounts(int active, int completed) {
    String _temp0 = intl.Intl.pluralLogic(
      active,
      locale: localeName,
      other: '$active active goals',
      one: '1 active goal',
    );
    String _temp1 = intl.Intl.pluralLogic(
      completed,
      locale: localeName,
      other: '$completed completed',
      one: '1 completed',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get savings_goalDeactivated => 'Goal deactivated.';

  @override
  String get savings_goalDeleted => 'Savings goal deleted.';

  @override
  String get savings_goalInactiveStatus => 'Inactive goal';

  @override
  String get savings_goalNameLabel => 'Goal name';

  @override
  String get savings_goalNameRequired => 'Enter a name for the goal.';

  @override
  String get savings_goalsTitle => 'Savings goals';

  @override
  String get savings_inactiveGoalsHint =>
      'Inactive goals are not shown in the summary';

  @override
  String get savings_invalidTargetAmount => 'Enter a valid target amount.';

  @override
  String get savings_linkedAccountLabel => 'Linked account';

  @override
  String get savings_newGoal => 'New goal';

  @override
  String get savings_newGoalTitle => 'New savings goal';

  @override
  String get savings_noDeadline => 'No deadline';

  @override
  String get savings_noLinkedAccount => 'No linked account';

  @override
  String get savings_pickDate => 'Choose date';

  @override
  String savings_progressOfTarget(Object saved, Object target) {
    return '$saved of $target';
  }

  @override
  String savings_remainingAmount(Object amount) {
    return 'Remaining $amount';
  }

  @override
  String get savings_saveError => 'Could not save the savings goal.';

  @override
  String get savings_statusCompleted => 'Completed';

  @override
  String get savings_statusInactive => 'Inactive';

  @override
  String get savings_statusOverdue => 'Overdue';

  @override
  String get savings_targetAmountLabel => 'Target amount';

  @override
  String get savings_totalSavings => 'Total savings';

  @override
  String get scheduled_activate => 'Activate';

  @override
  String get scheduled_activated => 'Schedule activated.';

  @override
  String get scheduled_active => 'Active';

  @override
  String get scheduled_activeHelper =>
      'Inactive schedules do not appear as pending items';

  @override
  String get scheduled_activeInstallments => 'Active installments';

  @override
  String get scheduled_amountPerInstallment => 'Amount per installment';

  @override
  String get scheduled_bankLabel => 'Bank';

  @override
  String scheduled_bankLabelInactive(Object bank) {
    return '$bank (inactive)';
  }

  @override
  String get scheduled_cardLast4Hint => 'Optional, e.g. 1234';

  @override
  String get scheduled_cardLast4Label => 'Last 4 card digits';

  @override
  String get scheduled_categoryLabel => 'Category';

  @override
  String get scheduled_completed => 'Completed';

  @override
  String get scheduled_created => 'Schedule created.';

  @override
  String scheduled_day(Object day) {
    return 'Day $day';
  }

  @override
  String scheduled_dayAmount(Object day, Object amount) {
    return 'Day $day · $amount';
  }

  @override
  String get scheduled_dayHelper => 'Day of the month the movement is expected';

  @override
  String get scheduled_dayLabel => 'Day';

  @override
  String get scheduled_dayRangeError => 'Enter a day between 1 and 31.';

  @override
  String get scheduled_deactivate => 'Deactivate';

  @override
  String get scheduled_deactivated => 'Schedule deactivated.';

  @override
  String get scheduled_deleteMessage =>
      'It will be removed from pending items. Already recorded movements will be kept.';

  @override
  String scheduled_deleteTitle(Object name) {
    return 'Delete \"$name\"';
  }

  @override
  String get scheduled_deleted => 'Schedule deleted.';

  @override
  String scheduled_descriptionHint(Object name) {
    return 'Default: $name';
  }

  @override
  String get scheduled_descriptionOptional => 'Description (optional)';

  @override
  String get scheduled_editTitle => 'Edit schedule';

  @override
  String get scheduled_emptyFixedExpenses => 'No fixed expenses scheduled';

  @override
  String get scheduled_emptyHint => 'Tap \"New\" to add one.';

  @override
  String get scheduled_emptyIncome => 'No income scheduled';

  @override
  String get scheduled_emptyInstallments => 'No installment purchases';

  @override
  String get scheduled_inactive => 'Inactive';

  @override
  String scheduled_incomeRegistered(Object name) {
    return 'Income recorded: $name.';
  }

  @override
  String scheduled_installmentDetail(Object paid, Object total, Object amount) {
    return '$paid/$total installments · $amount each';
  }

  @override
  String scheduled_installmentOf(Object current, Object total) {
    return 'Installment $current of $total';
  }

  @override
  String scheduled_installmentPaid(Object number, Object name) {
    return 'Installment $number paid: $name.';
  }

  @override
  String scheduled_installmentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count installments',
      one: '1 installment',
    );
    return '$_temp0';
  }

  @override
  String get scheduled_invalidAmount =>
      'Enter a valid amount greater than zero.';

  @override
  String get scheduled_invalidDay => 'The day must be between 1 and 31.';

  @override
  String get scheduled_invalidInstallments =>
      'Enter a total of installments greater than zero.';

  @override
  String scheduled_monthSkipped(Object name) {
    return 'Month skipped: $name.';
  }

  @override
  String get scheduled_nameHint => 'e.g. Salary, Internet, Fridge...';

  @override
  String get scheduled_nameRequired => 'Enter a name.';

  @override
  String get scheduled_new => 'New';

  @override
  String get scheduled_newFixedExpenseTitle => 'New fixed expense';

  @override
  String get scheduled_newIncomeTitle => 'New scheduled income';

  @override
  String get scheduled_newInstallmentTitle => 'New installment purchase';

  @override
  String get scheduled_noAccount => 'No account';

  @override
  String get scheduled_noActiveInstallments => 'No active installments';

  @override
  String get scheduled_noCategory => 'Uncategorized';

  @override
  String get scheduled_noPending => 'No pending items this month';

  @override
  String get scheduled_overdue => 'overdue';

  @override
  String scheduled_payInstallment(Object number) {
    return 'Pay installment $number';
  }

  @override
  String scheduled_paymentRegistered(Object name) {
    return 'Payment recorded: $name.';
  }

  @override
  String scheduled_pendingExpenseDetail(Object day, Object amount) {
    return 'Day $day · Fixed expense · $amount';
  }

  @override
  String scheduled_pendingIncomeDetail(Object day, Object amount) {
    return 'Day $day · Income · $amount';
  }

  @override
  String get scheduled_pendingThisMonth => 'Pending this month';

  @override
  String scheduled_perUnitAmount(Object amount) {
    return '$amount each';
  }

  @override
  String scheduled_remainingAmount(Object amount) {
    return '$amount remaining';
  }

  @override
  String get scheduled_saveError => 'Could not save the schedule. Try again.';

  @override
  String scheduled_skipExpenseConfirm(Object name) {
    return 'Didn\'t pay \"$name\" this month? The period will be marked as skipped without affecting your balance.';
  }

  @override
  String get scheduled_skipExpenseHint => 'not paid this month';

  @override
  String scheduled_skipIncomeConfirm(Object name) {
    return 'Didn\'t receive \"$name\" this month? The period will be marked as skipped without affecting your balance.';
  }

  @override
  String get scheduled_skipIncomeHint => 'not received this month';

  @override
  String get scheduled_skipThisMonth => 'Skip this month';

  @override
  String get scheduled_startDate => 'Start date';

  @override
  String get scheduled_tabFixedExpenses => 'Fixed';

  @override
  String get scheduled_tabIncome => 'Income';

  @override
  String get scheduled_tabInstallments => 'Installments';

  @override
  String get scheduled_title => 'Schedules';

  @override
  String get scheduled_totalInstallmentsHint => 'e.g. 12';

  @override
  String get scheduled_totalInstallmentsLabel => 'Total installments';

  @override
  String get scheduled_undo => 'Undo';

  @override
  String get scheduled_updated => 'Schedule updated.';

  @override
  String get shipments_address => 'Address';

  @override
  String get shipments_associatedSale => 'Linked sale';

  @override
  String get shipments_carrier => 'Carrier';

  @override
  String get shipments_carrierHint => 'e.g. MRW, Zoom, DHL';

  @override
  String get shipments_cost => 'Shipping cost';

  @override
  String get shipments_costInfo =>
      'Shipping cost is informative. If you want to record it as an expense, add it manually in Movements.';

  @override
  String get shipments_created => 'Shipment created';

  @override
  String get shipments_deleteAction => 'Delete';

  @override
  String shipments_deleteConfirm(Object carrier, Object recipient) {
    return 'Delete $carrier\'s shipment for \"$recipient\"?';
  }

  @override
  String get shipments_deleteTitle => 'Delete shipment';

  @override
  String get shipments_deleted => 'Shipment deleted.';

  @override
  String get shipments_emptyFilteredHint => 'Try another filter or search.';

  @override
  String get shipments_emptyHint =>
      'Tap \"New shipment\" to record the first one.';

  @override
  String get shipments_emptyTitle => 'No shipments yet';

  @override
  String get shipments_errorAddress => 'Enter the delivery address.';

  @override
  String get shipments_errorCarrier => 'Enter the carrier.';

  @override
  String get shipments_errorInvalidCost => 'Enter a valid shipping cost.';

  @override
  String get shipments_errorNegativeCost => 'Shipping cost cannot be negative.';

  @override
  String get shipments_errorRecipient => 'Enter the recipient\'s name.';

  @override
  String get shipments_errorSave => 'Could not save the shipment.';

  @override
  String shipments_estimatedDate(Object date) {
    return 'Estimated: $date';
  }

  @override
  String get shipments_estimatedDateOptional =>
      'Estimated delivery date (optional)';

  @override
  String shipments_estimatedOn(Object date) {
    return 'Est: $date';
  }

  @override
  String get shipments_filterAll => 'All';

  @override
  String get shipments_filterDelivered => 'Delivered';

  @override
  String get shipments_filterFailed => 'Failed';

  @override
  String get shipments_filterInTransit => 'In transit';

  @override
  String get shipments_filterPending => 'Pending';

  @override
  String get shipments_isPaid => 'Paid?';

  @override
  String get shipments_linkedToSale => 'Linked to sale';

  @override
  String get shipments_monthApr => 'Apr';

  @override
  String get shipments_monthAug => 'Aug';

  @override
  String get shipments_monthDec => 'Dec';

  @override
  String get shipments_monthFeb => 'Feb';

  @override
  String get shipments_monthJan => 'Jan';

  @override
  String get shipments_monthJul => 'Jul';

  @override
  String get shipments_monthJun => 'Jun';

  @override
  String get shipments_monthMar => 'Mar';

  @override
  String get shipments_monthMay => 'May';

  @override
  String get shipments_monthNov => 'Nov';

  @override
  String get shipments_monthOct => 'Oct';

  @override
  String get shipments_monthSep => 'Sep';

  @override
  String get shipments_new => 'New shipment';

  @override
  String get shipments_noAssociatedSale => 'No linked sale';

  @override
  String get shipments_noCustomer => 'No customer';

  @override
  String get shipments_other => 'Other.';

  @override
  String get shipments_paid => 'Paid';

  @override
  String get shipments_recipientName => 'Recipient name';

  @override
  String get shipments_removeDate => 'Remove date';

  @override
  String shipments_saleOption(Object day, Object month) {
    return 'Sale $day $month';
  }

  @override
  String get shipments_searchHint => 'Tracking, carrier, or recipient';

  @override
  String get shipments_searchLabel => 'Search shipment';

  @override
  String shipments_shippedOn(Object date) {
    return 'Shipped: $date';
  }

  @override
  String get shipments_statusDelivered => 'Delivered';

  @override
  String get shipments_statusFailed => 'Failed';

  @override
  String get shipments_statusInTransit => 'In transit';

  @override
  String get shipments_statusPending => 'Pending';

  @override
  String get shipments_statusPickedUp => 'Picked up';

  @override
  String get shipments_statusReturned => 'Returned';

  @override
  String get shipments_title => 'Shipments';

  @override
  String get shipments_trackingHint => 'e.g. ABC123';

  @override
  String get shipments_trackingNumber => 'Tracking number';

  @override
  String get shipments_undo => 'Undo';

  @override
  String get shipments_unpaid => 'Pending';

  @override
  String get navHome => 'Home';

  @override
  String get navSettings => 'Settings';

  @override
  String get commonProfileLockedShare =>
      'You must unlock a profile to share the summary.';

  @override
  String get commonNote => 'Note';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonRegistering => 'Recording...';

  @override
  String get commonProduct => 'Product';

  @override
  String get commonNoteOptional => 'Note (optional)';

  @override
  String get commonTryAgain => 'Try again.';

  @override
  String get customers_title => 'Customers';

  @override
  String get customers_deleteTitle => 'Delete customer';

  @override
  String customers_deleteMessage(Object name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get customers_deleteAction => 'Delete';

  @override
  String get customers_deleted => 'Customer deleted.';

  @override
  String get customers_activate => 'Activate';

  @override
  String get customers_deactivate => 'Deactivate';

  @override
  String get customers_activated => 'Customer activated.';

  @override
  String get customers_deactivated => 'Customer deactivated.';

  @override
  String get customers_searchLabel => 'Search customer';

  @override
  String get customers_searchHint => 'Name, phone, or email';

  @override
  String get customers_emptyTitle => 'No customers yet';

  @override
  String get customers_emptySubtitle =>
      'Tap \"New customer\" to add the first one.';

  @override
  String get customers_emptySearchSubtitle => 'Try another search term.';

  @override
  String get customers_inactive => 'Inactive';

  @override
  String get customers_saveError => 'Could not save the customer.';

  @override
  String get customers_editTitle => 'Edit customer';

  @override
  String get customers_nameRequired => 'Enter a customer name.';

  @override
  String get customers_phone => 'Phone';

  @override
  String get customers_email => 'Email';

  @override
  String get customers_emailInvalid => 'Enter a valid email.';

  @override
  String get customers_active => 'Active';

  @override
  String get debtDetail_paymentRegistered => 'Payment recorded.';

  @override
  String get debtDetail_deletePaymentTitle => 'Delete payment';

  @override
  String get debtDetail_deletePaymentConfirm =>
      'Delete this payment from the debt?';

  @override
  String get debtDetail_paymentDeleted => 'Payment deleted.';

  @override
  String get debtDetail_notFound => 'Debt not found.';

  @override
  String get debtDetail_editTooltip => 'Edit debt';

  @override
  String get debtDetail_registerPayment => 'Record payment';

  @override
  String get debtDetail_paymentsTitle => 'Recorded payments';

  @override
  String get debtDetail_paymentsLoadError => 'Could not load payments.';

  @override
  String get debtDetail_noPaymentsTitle => 'No payments recorded';

  @override
  String get debtDetail_noPaymentsSubtitle =>
      'Record your first payment to reduce the debt.';

  @override
  String get debtDetail_progressTitle => 'Debt progress';

  @override
  String get debtDetail_noBalance => 'No outstanding balance';

  @override
  String get debtDetail_dueDateLabel => 'Due date';

  @override
  String debtDetail_dueDateStatus(Object date, Object status) {
    return '$date · $status';
  }

  @override
  String get debtDetail_paymentFallback => 'Payment';

  @override
  String debtDetail_paymentLinked(Object date) {
    return '$date · Linked movement';
  }

  @override
  String get debtDetail_deletePaymentTooltip => 'Delete payment';

  @override
  String get debtForm_invalidAmount => 'Enter a valid principal amount.';

  @override
  String get debtForm_saveError => 'Could not save the debt.';

  @override
  String get debtForm_newTitle => 'New debt';

  @override
  String get debtForm_editTitle => 'Edit debt';

  @override
  String get debtForm_counterparty => 'Counterparty';

  @override
  String get debtForm_counterpartyHint => 'e.g. John Doe or bank';

  @override
  String get debtForm_counterpartyRequired => 'Enter a name for the debt.';

  @override
  String get debtForm_principalLabel => 'Principal amount';

  @override
  String get debtForm_dueDateLabel => 'Due date';

  @override
  String get debtForm_noDueDate => 'No due date';

  @override
  String get debtForm_pickDate => 'Choose date';

  @override
  String get debtForm_removeDueDate => 'Remove due date';

  @override
  String get debtForm_notesOptional => 'Notes (optional)';

  @override
  String get debtForm_active => 'Active debt';

  @override
  String get debtForm_activeHelper =>
      'Inactive debts are not shown in the summary';

  @override
  String get debtPayment_invalidAmount => 'Enter a valid amount.';

  @override
  String get debtPayment_saveError => 'Could not record the payment.';

  @override
  String get debtPayment_newTitle => 'New payment';

  @override
  String get debtPayment_amountLabel => 'Payment amount';

  @override
  String get debtPayment_linkLabel => 'Link to a transaction (optional)';

  @override
  String get debtPayment_noLink => 'No linked transaction';

  @override
  String get debtPayment_saveButton => 'Save payment';

  @override
  String get debts_title => 'Debts and loans';

  @override
  String get debts_new => 'New debt';

  @override
  String get debts_deleteTitle => 'Delete debt';

  @override
  String debts_deleteConfirm(Object name) {
    return 'Delete the debt with \"$name\"? Its payments will no longer be shown.';
  }

  @override
  String get debts_deleteAction => 'Delete';

  @override
  String get debts_deleted => 'Debt deleted.';

  @override
  String get debts_settled => 'Debt settled';

  @override
  String get debts_activeStatus => 'Active debt';

  @override
  String get debts_inactiveStatus => 'Inactive debt';

  @override
  String get debts_deactivate => 'Deactivate';

  @override
  String get debts_activate => 'Activate';

  @override
  String get debts_deactivated => 'Debt deactivated.';

  @override
  String get debts_activated => 'Debt activated.';

  @override
  String get debts_filterAll => 'All';

  @override
  String get debts_owedToMe => 'Owed to me';

  @override
  String get debts_iOwe => 'I owe';

  @override
  String get debts_emptyTitle => 'You have no debts yet';

  @override
  String get debts_emptySubtitle =>
      'Record what you are owed or what you owe to keep track.';

  @override
  String get debts_emptyFiltered => 'No debts in this category';

  @override
  String get debts_summaryTitle => 'Debt summary';

  @override
  String debts_summaryCounts(int active, int overdue) {
    String _temp0 = intl.Intl.pluralLogic(
      active,
      locale: localeName,
      other: '$active active debts',
      one: '1 active debt',
    );
    String _temp1 = intl.Intl.pluralLogic(
      overdue,
      locale: localeName,
      other: '$overdue overdue',
      one: '1 overdue',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get debts_inactiveChip => 'Inactive';

  @override
  String get debts_paidChip => 'Paid';

  @override
  String get debts_overdueChip => 'Overdue';

  @override
  String debts_paidOfTotal(Object paid, Object total) {
    return 'Paid $paid / $total';
  }

  @override
  String debts_remaining(Object amount) {
    return 'Remaining $amount';
  }

  @override
  String debts_dueDate(Object date) {
    return 'Due date: $date';
  }

  @override
  String debts_dueDateWithStatus(Object date, Object status) {
    return 'Due date: $date · $status';
  }

  @override
  String debts_daysRemaining(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
      zero: 'Due today',
    );
    return '$_temp0';
  }

  @override
  String get home_business => 'Business';

  @override
  String home_monthSales(Object count, Object amount) {
    return 'Sales: $count · $amount';
  }

  @override
  String home_monthPurchases(Object count, Object amount) {
    return 'Purchases: $count · $amount';
  }

  @override
  String home_pendingShipments(Object count) {
    return 'Pending shipments: $count';
  }

  @override
  String home_productsActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active products',
      one: '1 active product',
    );
    return '$_temp0';
  }

  @override
  String home_lowStock(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count low on stock',
      one: '1 low on stock',
    );
    return '$_temp0';
  }

  @override
  String get home_savingsEmptyHint => 'Create goals to reach your objectives';

  @override
  String home_andMore(Object count) {
    return 'and $count more';
  }

  @override
  String get home_debtsHint => 'Record what you are owed or what you owe';

  @override
  String home_activeDebts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active debts',
      one: '1 active debt',
    );
    return '$_temp0';
  }

  @override
  String home_overdueDebts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count overdue',
      one: '1 overdue',
    );
    return '$_temp0';
  }

  @override
  String get home_remainingMoney => 'Money left';

  @override
  String home_equivalent(Object amount) {
    return 'Equivalent: $amount';
  }

  @override
  String get home_expectedIncome => 'Expected income';

  @override
  String get home_pendingFixed => 'Pending fixed';

  @override
  String get home_spent => 'Spent';

  @override
  String get home_inAccounts => 'In accounts';

  @override
  String get home_categoryBudgets => 'Budgets by category';

  @override
  String home_budgetItem(Object spent, Object budget, Object percent) {
    return '$spent / $budget ($percent%)';
  }

  @override
  String get home_latestTransactions => 'Latest movements';

  @override
  String get home_viewAll => 'View all';

  @override
  String get home_noTransactionsTitle => 'No transactions recorded yet';

  @override
  String get home_noTransactionsSubtitle =>
      'Tap \"New expense\" to add the first one.';

  @override
  String get home_lockProfile => 'Lock profile';

  @override
  String get saleDetail_locked => 'You must unlock a profile to view the sale.';

  @override
  String get saleDetail_notFound => 'The selected sale does not exist.';

  @override
  String get saleDetail_loadError => 'Could not load the sale.';

  @override
  String get saleDetail_deleteError => 'Could not delete the sale.';

  @override
  String get saleDetail_title => 'Sale details';

  @override
  String get saleDetail_bank => 'Bank';

  @override
  String get saleDetail_createShipment => 'Create shipment for this sale';

  @override
  String get saleDetail_noShipments => 'No shipments for this sale';

  @override
  String get savingsDetail_withdrawalRegistered => 'Withdrawal recorded.';

  @override
  String get savingsDetail_contributionRegistered => 'Contribution recorded.';

  @override
  String get savingsDetail_deleteMovementTitle => 'Delete movement';

  @override
  String get savingsDetail_deleteWithdrawalConfirm =>
      'Delete this withdrawal from the goal?';

  @override
  String get savingsDetail_deleteContributionConfirm =>
      'Delete this contribution from the goal?';

  @override
  String get savingsDetail_movementDeleted => 'Movement deleted.';

  @override
  String get savingsDetail_notFound => 'Savings goal not found.';

  @override
  String get savingsDetail_editTooltip => 'Edit goal';

  @override
  String get savingsDetail_deleteAction => 'Delete goal';

  @override
  String get savingsDetail_contribute => 'Contribute';

  @override
  String get savingsDetail_withdraw => 'Withdraw';

  @override
  String get savingsDetail_contributionsTitle =>
      'Contributions and withdrawals';

  @override
  String get savingsDetail_loadError => 'Could not load movements.';

  @override
  String get savingsDetail_tryAgain => 'Try again.';

  @override
  String get savingsDetail_emptyTitle => 'No contributions recorded';

  @override
  String get savingsDetail_emptySubtitle =>
      'Record your first contribution to move toward the goal.';

  @override
  String get savingsDetail_progressTitle => 'Goal progress';

  @override
  String get savingsDetail_goalReached => 'Goal reached';

  @override
  String savingsDetail_deadlineValue(Object date, Object status) {
    return '$date · $status';
  }

  @override
  String savingsDetail_progressSummary(Object percent, Object status) {
    return '$percent% · $status';
  }

  @override
  String get savingsDetail_account => 'Account';

  @override
  String get savingsDetail_title => 'Savings goal';

  @override
  String get savingsSheet_invalidAmount => 'Enter a valid amount.';

  @override
  String get savingsSheet_saveError => 'Could not record the movement.';

  @override
  String get savingsSheet_newWithdrawal => 'New withdrawal';

  @override
  String get savingsSheet_newContribution => 'New contribution';

  @override
  String get savingsSheet_withdrawal => 'Withdrawal';

  @override
  String get savingsSheet_contribution => 'Contribution';

  @override
  String get savingsSheet_amountWithdraw => 'Amount to withdraw';

  @override
  String get savingsSheet_amountContribution => 'Contribution amount';

  @override
  String get savingsSheet_registerWithdrawal => 'Record withdrawal';

  @override
  String get savingsSheet_registerContribution => 'Record contribution';

  @override
  String get settings_desbloqueoBiometricoActivado =>
      'Biometric unlock enabled.';

  @override
  String get settings_desbloqueoBiometricoDesactivado =>
      'Biometric unlock disabled.';

  @override
  String get settings_cancelar => 'Cancel';

  @override
  String get settings_eliminar => 'Delete';

  @override
  String get settings_debesDesbloquearUnPerfilParaExportarTusDatos =>
      'You must unlock a profile to export your data.';

  @override
  String get settings_copiaDeSeguridadArca => 'Arca backup';

  @override
  String get settings_archivoFinanzasListoParaCompartir =>
      '.finanzas file ready to share.';

  @override
  String get settings_noSePudoExportarElArchivoFinanzas =>
      'Could not export the .finanzas file.';

  @override
  String get settings_noSePudoLeerElArchivoSeleccionado =>
      'Could not read the selected file.';

  @override
  String get settings_importarFinanzas => 'Import .finanzas';

  @override
  String get settings_estoFusionaraLosDatosDelArchivoConLosActuales =>
      'This will merge the file data with your current data. ';

  @override
  String get settings_lasEntradasMasRecientesDelArchivoSobreescribiran =>
      'More recent entries in the file will overwrite yours ';

  @override
  String get settings_porUuidContinuar => 'by UUID. Continue?';

  @override
  String get settings_importar => 'Import';

  @override
  String get settings_debesDesbloquearUnPerfilParaImportarDatos =>
      'You must unlock a profile to import data.';

  @override
  String get settings_importacionCompletada => 'Import completed';

  @override
  String get settings_noSePudoImportarElArchivoFinanzas =>
      'Could not import the .finanzas file.';

  @override
  String get settings_finanzasEnExcel => 'Finances in Excel';

  @override
  String get settings_archivoExcelListoParaCompartir =>
      'Excel file ready to share.';

  @override
  String get settings_noSePudoCompartirElArchivoExcel =>
      'Could not share the Excel file.';

  @override
  String get settings_movimientosEnCsv => 'Movements in CSV';

  @override
  String get settings_archivoCsvListoParaCompartir =>
      'CSV file ready to share.';

  @override
  String get settings_noSePudoCompartirElArchivoCsv =>
      'Could not share the CSV file.';

  @override
  String get settings_creaAlMenosUnaCuentaActivaAntesDeImportarUnCsv =>
      'Create at least one active account before importing a CSV.';

  @override
  String get settings_importacionCsvCompletada => 'CSV import completed';

  @override
  String get settings_noSePudoImportarElArchivoCsv =>
      'Could not import the CSV file.';

  @override
  String get settings_cuentaCreada => 'Account created.';

  @override
  String get settings_cuentaActualizada => 'Account updated.';

  @override
  String get settings_reconciliarCuenta => 'Reconcile account';

  @override
  String get settings_saldoReal => 'Actual balance';

  @override
  String get settings_ej15000 => 'e.g. 150.00';

  @override
  String get settings_cuentaReconciliada => 'Account reconciled.';

  @override
  String get settings_ingresaCuantosEurEquivalenA1Usd =>
      'Enter how many EUR equal 1 USD.';

  @override
  String get settings_unidadesPor1Usd => 'Units per 1 USD';

  @override
  String get settings_ej092 => 'e.g. 0.92';

  @override
  String get settings_ej3650 => 'e.g. 36.50';

  @override
  String get settings_guardar => 'Save';

  @override
  String get settings_tasasActualizadas => 'Rates updated.';

  @override
  String get settings_noSePudieronActualizarLasTasas =>
      'Could not update rates.';

  @override
  String get settings_losMovimientosHistoricosSeConservaranSinCuentaAs =>
      'Historical movements will be kept without an associated account.';

  @override
  String get settings_cuentaEliminada => 'Account deleted.';

  @override
  String get settings_categoriaCreada => 'Category created.';

  @override
  String get settings_categoriaActualizada => 'Category updated.';

  @override
  String get settings_lasSubcategoriasPasaranASerPrincipalesYLosMovimi =>
      'Subcategories will become main categories and movements will be left uncategorized.';

  @override
  String get settings_categoriaEliminada => 'Category deleted.';

  @override
  String get settings_plantillaCreada => 'Template created.';

  @override
  String get settings_plantillaActualizada => 'Template updated.';

  @override
  String get settings_estaAccionNoEliminaLosMovimientosYaRegistrados =>
      'This action does not delete already recorded movements.';

  @override
  String get settings_plantillaEliminada => 'Template deleted.';

  @override
  String get settings_ingresaUnPresupuestoValidoMayorQueCero =>
      'Enter a valid budget greater than zero.';

  @override
  String get settings_alertasInteligentesActivadas => 'Smart alerts enabled.';

  @override
  String get settings_alertasInteligentesDesactivadas =>
      'Smart alerts disabled.';

  @override
  String get settings_noSeConcedioElPermisoDeNotificacionesActivaloEnL =>
      'Notification permission was not granted. Enable it in the system settings.';

  @override
  String get settings_notificacionesDeVencimientoActivadas =>
      'Due date notifications enabled.';

  @override
  String get settings_notificacionesDeVencimientoDesactivadas =>
      'Due date notifications disabled.';

  @override
  String get settings_noSePudoActualizarLaPreferenciaDeNotificaciones =>
      'Could not update the notification preference.';

  @override
  String get settings_datosDelNegocio => 'Business details';

  @override
  String get settings_nombreComercial => 'Business name';

  @override
  String get settings_datosDelNegocioActualizados =>
      'Business details updated.';

  @override
  String get settings_codigoDeRecuperacion => 'Recovery code';

  @override
  String get settings_codigoCopiadoAlPortapapeles =>
      'Code copied to clipboard.';

  @override
  String get settings_cerrar => 'Close';

  @override
  String get settings_ajustes => 'Settings';

  @override
  String get settings_perfilActivo => 'Active profile';

  @override
  String get settings_sesionDesbloqueada => 'Session unlocked';

  @override
  String get settings_verRecuperacion => 'View recovery';

  @override
  String get settings_bloquearPerfil => 'Lock profile';

  @override
  String get settings_negocio => 'Business';

  @override
  String get settings_tipoEmpresa => 'Type: Business';

  @override
  String get settings_sinNombreComercialNiRifNit =>
      'No business name or tax ID';

  @override
  String get settings_gestionaLosClientesDeTuNegocio =>
      'Manage your business customers';

  @override
  String get settings_registraVentasYConsultaTuHistorial =>
      'Record sales and check your history';

  @override
  String get settings_gestionaLosProveedoresDeTuNegocio =>
      'Manage your business suppliers';

  @override
  String get settings_registraComprasYConsultaTuHistorial =>
      'Record purchases and check your history';

  @override
  String get settings_envios => 'Shipments';

  @override
  String get settings_gestionaEnviosYSuEstadoDeEntrega =>
      'Manage shipments and their delivery status';

  @override
  String get settings_reportesDeNegocio => 'Business reports';

  @override
  String get settings_utilidadProductosTopMargenesYClientes =>
      'Profit, top products, margins, and customers';

  @override
  String get settings_cuentasYBancos => 'Accounts and banks';

  @override
  String get settings_agregar => 'Add';

  @override
  String get settings_sinCuentasRegistradas => 'No accounts registered';

  @override
  String get settings_editarCuenta => 'Edit account';

  @override
  String get settings_eliminarCuenta => 'Delete account';

  @override
  String get settings_categorias => 'Categories';

  @override
  String get settings_gastos => 'Expenses';

  @override
  String get settings_ingresos => 'Income';

  @override
  String get settings_sinCategoriasEnEstaSeccion =>
      'No categories in this section';

  @override
  String get settings_plantillas => 'Templates';

  @override
  String get settings_sinPlantillasGuardadas => 'No templates saved';

  @override
  String get settings_creaPlantillasAquiOAlRegistrarUnMovimiento =>
      'Create templates here or when recording a movement.';

  @override
  String get settings_montoLibre => 'Free amount';

  @override
  String get settings_editarPlantilla => 'Edit template';

  @override
  String get settings_eliminarPlantilla => 'Delete template';

  @override
  String get settings_presupuestosMensuales => 'Monthly budgets';

  @override
  String get settings_sinCategoriasDeGasto => 'No expense categories';

  @override
  String get settings_alertasYNotificaciones => 'Alerts and notifications';

  @override
  String get settings_alertasInteligentes => 'Smart alerts';

  @override
  String get settings_avisosDeAumentoDeGastoYPresupuestosExcedidos =>
      'Warnings for spending increases and exceeded budgets';

  @override
  String get settings_notificacionesDeVencimiento => 'Due date notifications';

  @override
  String get settings_recordatoriosElDiaProgramadoALas900 =>
      'Reminders on the scheduled day at 9:00';

  @override
  String get settings_desbloqueoBiometrico => 'Biometric unlock';

  @override
  String get settings_noDisponibleEnEsteDispositivo =>
      'Not available on this device';

  @override
  String get settings_usaTuHuellaOFaceIdParaDesbloquear =>
      'Use your fingerprint or Face ID to unlock';

  @override
  String get settings_desbloqueaTuPerfilConHuellaOFaceId =>
      'Unlock your profile with fingerprint or Face ID';

  @override
  String get settings_monedaYTasas => 'Currency and rates';

  @override
  String get settings_monedaPreferida => 'Preferred currency';

  @override
  String get settings_bolivarVes => 'Bolívar (VES)';

  @override
  String get settings_euroEur => 'Euro (EUR)';

  @override
  String get settings_tasasDelBcv1UsdTasa => 'BCV rates (1 USD = rate)';

  @override
  String get settings_actualizarBcv => 'Update BCV';

  @override
  String get settings_datosYSincronizacion => 'Data and synchronization';

  @override
  String get settings_exportarFinanzas => 'Export .finanzas';

  @override
  String get settings_copiaCifradaDeTodasTusCuentasCategoriasYMovimien =>
      'Encrypted backup of all your accounts, categories, and movements';

  @override
  String get settings_fusionaLosDatosDelArchivoConLosActualesPorUuid =>
      'Merges the file data with current data by UUID';

  @override
  String get settings_enviarPorLan => 'Send over LAN';

  @override
  String get settings_transfiereTusDatosAOtroDispositivoEnLaMismaWifi =>
      'Transfer your data to another device on the same WiFi';

  @override
  String get settings_recibirPorLan => 'Receive over LAN';

  @override
  String get settings_muestraUnCodigoQrParaRecibirDatosDeOtroDispositi =>
      'Show a QR code to receive data from another device';

  @override
  String get settings_exportarExcelXlsx => 'Export Excel (.xlsx)';

  @override
  String get settings_movimientosResumenPorBancoPorCategoriaYMensual =>
      'Movements, summary by bank, by category, and monthly';

  @override
  String get settings_exportarCsv => 'Export CSV';

  @override
  String get settings_listaDeMovimientosCompatibleConHojasDeCalculo =>
      'Movement list compatible with spreadsheets';

  @override
  String get settings_importarCsv => 'Import CSV';

  @override
  String get settings_creaMovimientosDesdeUnCsvEnLaCuentaQueElijas =>
      'Create movements from a CSV in the account you choose';

  @override
  String get settings_ahorro => 'Savings';

  @override
  String get settings_metasDeAhorro => 'Savings goals';

  @override
  String get settings_ahorraParaTusObjetivosYSigueTuAvance =>
      'Save for your goals and track your progress';

  @override
  String get settings_deudas => 'Debts';

  @override
  String get settings_deudasYPrestamos => 'Debts and loans';

  @override
  String get settings_controlaLoQueTeDebenYLoQueDebes =>
      'Track what you are owed and what you owe';

  @override
  String get settings_seleccionaLaCuentaDondeSeCrearanLosMovimientosDe =>
      'Select the account where the CSV movements will be created. ';

  @override
  String get settings_laMonedaDelArchivoSeIgnoraYSeUsaLaDeLaCuenta =>
      'The file currency is ignored and the account currency is used.';

  @override
  String get settings_cuentaDestino => 'Destination account';

  @override
  String get settings_manual => 'Manual';

  @override
  String get settings_sinTasaConfigurada => 'No rate configured';

  @override
  String get settings_agregarSubcategoria => 'Add subcategory';

  @override
  String get settings_editarCategoria => 'Edit category';

  @override
  String get settings_eliminarCategoria => 'Delete category';

  @override
  String get settings_guardarPresupuesto => 'Save budget';

  @override
  String get settings_quitarPresupuesto => 'Remove budget';

  @override
  String get settings_nuevaCuenta => 'New account';

  @override
  String get settings_nombre => 'Name';

  @override
  String get settings_ejEfectivoBanescoMercantil =>
      'e.g. Cash, Banesco, Mercantil';

  @override
  String get settings_ingresaUnNombre => 'Enter a name.';

  @override
  String get settings_moneda => 'Currency';

  @override
  String get settings_vesBs => 'VES (Bs.)';

  @override
  String get settings_eur => 'EUR (€)';

  @override
  String get settings_saldoInicial => 'Initial balance';

  @override
  String get settings_cuentaActiva => 'Active account';

  @override
  String get settings_nuevaSubcategoria => 'New subcategory';

  @override
  String get settings_nuevaCategoria => 'New category';

  @override
  String get settings_ejRestaurantes => 'e.g. Restaurants';

  @override
  String get settings_categoriaPadreOpcional => 'Parent category (optional)';

  @override
  String get settings_ningunaCategoriaPrincipal => 'None (main category)';

  @override
  String get settings_presupuestoMensualOpcional => 'Monthly budget (optional)';

  @override
  String get settings_ej20000 => 'e.g. 200.00';

  @override
  String get settings_ingresaUnMontoValidoMayorACero =>
      'Enter a valid amount greater than zero.';

  @override
  String get settings_icono => 'Icon';

  @override
  String get settings_nuevaPlantilla => 'New template';

  @override
  String get settings_nombreDeLaPlantilla => 'Template name';

  @override
  String get settings_ejCafePasaje => 'e.g. Coffee, Bus fare';

  @override
  String get settings_montoSugeridoOpcional => 'Suggested amount (optional)';

  @override
  String get settings_ej350 => 'e.g. 3.50';

  @override
  String get settings_cuentaOpcional => 'Account (optional)';

  @override
  String get settings_sinCuentaFija => 'No fixed account';

  @override
  String get settings_categoriaOpcional => 'Category (optional)';

  @override
  String get settings_sinCategoria => 'Uncategorized';

  @override
  String get settings_descripcionPrellenadaOpcional =>
      'Prefilled description (optional)';

  @override
  String get settings_notaOpcional => 'Note (optional)';

  @override
  String get settings_gastoHormiga => 'Ant expense';

  @override
  String get settings_importMergeConfirm =>
      'This will merge the file data with your current data. More recent entries in the file will overwrite yours by UUID. Continue?';

  @override
  String settings_importSummary(
    Object inserted,
    Object updated,
    Object skipped,
  ) {
    return '$inserted new, $updated updated, $skipped skipped.';
  }

  @override
  String settings_importWarnings(Object summary, Object errors) {
    return '$summary\n\nWarnings:\n$errors';
  }

  @override
  String settings_exportedAt(Object path) {
    return 'Copy exported to: $path';
  }

  @override
  String settings_backupShareText(Object fileName) {
    return 'Encrypted Arca backup ($fileName)';
  }

  @override
  String settings_excelShareText(Object fileName) {
    return 'Arca Excel export ($fileName)';
  }

  @override
  String settings_csvShareText(Object fileName) {
    return 'Arca CSV export ($fileName)';
  }

  @override
  String settings_reconcileMessage(Object name, Object amount) {
    return '$name: calculated balance $amount';
  }

  @override
  String settings_manualRateTitle(Object currency) {
    return 'Manual $currency rate';
  }

  @override
  String settings_manualRatePrompt(Object currency) {
    return 'Enter how many $currency equal 1 USD.';
  }

  @override
  String settings_manualRateSaved(Object currency) {
    return 'Manual $currency rate saved.';
  }

  @override
  String settings_preferredCurrencyChanged(Object currency) {
    return 'Preferred currency: $currency.';
  }

  @override
  String settings_deleteBankTitle(Object name) {
    return 'Delete account \"$name\"';
  }

  @override
  String settings_deleteCategoryTitle(Object name) {
    return 'Delete \"$name\"';
  }

  @override
  String settings_deleteTemplateTitle(Object name) {
    return 'Delete template \"$name\"';
  }

  @override
  String settings_budgetRemoved(Object name) {
    return 'Budget removed from $name.';
  }

  @override
  String settings_budgetUpdated(Object name) {
    return 'Budget updated for $name.';
  }

  @override
  String settings_taxIdValue(Object value) {
    return 'RIF/NIT: $value';
  }

  @override
  String settings_bankBalance(Object amount) {
    return 'Balance: $amount';
  }

  @override
  String settings_conciliada(Object date) {
    return 'Reconciled: $date';
  }

  @override
  String settings_templateUsage(Object amount, Object count) {
    return '$amount · Uses: $count';
  }

  @override
  String settings_currencySubtitle(Object name, Object code) {
    return '$name ($code)';
  }

  @override
  String settings_currencyOption(Object code, Object symbol) {
    return '$code ($symbol)';
  }

  @override
  String settings_rateUpdatedAt(Object date) {
    return 'Updated: $date';
  }

  @override
  String settings_rateLine(Object rate, Object currency) {
    return '1 USD = $rate $currency';
  }

  @override
  String settings_rateLineWithSource(
    Object rate,
    Object currency,
    Object source,
  ) {
    return '1 USD = $rate $currency · $source';
  }

  @override
  String settings_editManualRateTitle(Object currency) {
    return 'Edit manual $currency rate';
  }

  @override
  String settings_categoryBudgetValue(Object amount) {
    return 'Budget: $amount';
  }

  @override
  String settings_budgetDialogTitle(Object name) {
    return 'Budget: $name';
  }

  @override
  String get settings_csvBankPickerMessage =>
      'Select the account where the CSV movements will be created. The file currency is ignored and the account currency is used.';

  @override
  String get settings_reconciliar => 'Reconcile';

  @override
  String get settings_aceptar => 'OK';

  @override
  String get settings_avisos => 'Warnings:';

  @override
  String get settings_inactiva => 'Inactive';

  @override
  String get settings_seguridad => 'Security';

  @override
  String get settings_programados => 'Scheduled';

  @override
  String get settings_copiar => 'Copy';

  @override
  String get settings_definir => 'Set';

  @override
  String get settings_color => 'Color';

  @override
  String get settings_usdOption => 'USD (\$)';

  @override
  String get settings_vesOption => 'VES (Bs.)';

  @override
  String get settings_eurOption => 'EUR (€)';

  @override
  String get settings_copOption => 'COP (COL\$)';

  @override
  String get shipmentDetail_pickUp => 'Pick up';

  @override
  String get shipmentDetail_locked =>
      'You must unlock a profile to view the shipment.';

  @override
  String get shipmentDetail_notFound => 'The selected shipment does not exist.';

  @override
  String get shipmentDetail_loadError => 'Could not load the shipment.';

  @override
  String shipmentDetail_changeStatus(Object status, Object action) {
    return 'Change status to $status ($action)';
  }

  @override
  String get shipmentDetail_deleteConfirm => 'Delete this shipment?';

  @override
  String get shipmentDetail_deleteError => 'Could not delete the shipment.';

  @override
  String get shipmentDetail_title => 'Shipment details';

  @override
  String get shipmentDetail_recipient => 'Recipient';

  @override
  String get shipmentDetail_dates => 'Dates';

  @override
  String get shipmentDetail_created => 'Created';

  @override
  String get shipmentDetail_shipped => 'Shipped';

  @override
  String get shipmentDetail_estimated => 'Estimated';

  @override
  String get shipmentDetail_cost => 'Cost';

  @override
  String get shipmentDetail_markPending => 'Mark as pending';

  @override
  String get shipmentDetail_markPaid => 'Mark as paid';

  @override
  String get shipmentDetail_viewSale => 'View sale';

  @override
  String get shipmentDetail_history => 'History';

  @override
  String get shipmentDetail_noTracking => 'No tracking number';

  @override
  String shipmentDetail_tracking(Object number) {
    return 'Tracking: $number';
  }

  @override
  String get shipmentDetail_addNoteTitle => 'Add note (optional)';

  @override
  String get stock_selectProduct => 'Select a product.';

  @override
  String get stock_adjustNotZero => 'Adjustment cannot be zero.';

  @override
  String get stock_qtyPositiveError => 'Quantity must be greater than zero.';

  @override
  String get stock_invalidUnitCost => 'Unit cost is invalid.';

  @override
  String get stock_movementRegistered => 'Inventory movement recorded.';

  @override
  String get stock_movementSaveError => 'Could not record the movement.';

  @override
  String get stock_adjustQtyLabel => 'Adjustment quantity (- or +)';

  @override
  String get stock_title => 'Stock movement';

  @override
  String get stock_adjust => 'Adjust';

  @override
  String get stock_enterNonZeroQty => 'Enter a non-zero quantity.';

  @override
  String get stock_enterPositiveQty => 'Enter a quantity greater than zero.';

  @override
  String get sales_deleteAction => 'Delete';

  @override
  String get settings_reconciliacionSinAjuste =>
      'Account reconciled with no adjustments.';

  @override
  String settings_reconciliacionConAjuste(Object amount) {
    return 'Account reconciled. Adjustment recorded: $amount';
  }

  @override
  String get settings_csvSinFilas => 'The CSV contains no rows to import.';

  @override
  String settings_importarCsvConfirmacion(Object count, Object bank) {
    return '$count rows will be imported into the $bank account. Each import creates new transactions (not idempotent). Continue?';
  }

  @override
  String get home_sinTasa => 'No rate';

  @override
  String get home_sinTasaTooltip =>
      'No exchange rate is configured for this currency.';

  @override
  String get common_add => 'Add';

  @override
  String get common_edit => 'Edit';

  @override
  String get common_delete => 'Delete';

  @override
  String get common_close => 'Close';

  @override
  String get common_back => 'Back';

  @override
  String get common_more => 'More options';

  @override
  String get common_share => 'Share';

  @override
  String get common_copy => 'Copy';

  @override
  String get common_refresh => 'Refresh';

  @override
  String get common_search => 'Search';

  @override
  String get common_clear => 'Clear';

  @override
  String get common_save => 'Save';

  @override
  String get common_cancel => 'Cancel';

  @override
  String get a11y_edit_transaction => 'Edit transaction';

  @override
  String get a11y_delete_transaction => 'Delete transaction';

  @override
  String get a11y_duplicate_transaction => 'Duplicate transaction';

  @override
  String get a11y_open_bank_detail => 'Open account details';

  @override
  String a11y_chart_label(String title, String summary) {
    return 'Chart: $title. $summary';
  }

  @override
  String get a11y_view_data => 'View data';

  @override
  String get a11y_data_table => 'Chart data';

  @override
  String get a11y_menu => 'Menu';

  @override
  String get a11y_close_dialog => 'Close dialog';

  @override
  String get a11y_scroll_to_top => 'Scroll to top';

  @override
  String get a11y_show_pin => 'Show PIN';

  @override
  String get a11y_hide_pin => 'Hide PIN';

  @override
  String get a11y_color_option => 'Select color';

  @override
  String a11y_open_debt(String name) {
    return 'Open debt with $name';
  }

  @override
  String a11y_open_savings_goal(String name) {
    return 'Open savings goal $name';
  }

  @override
  String get a11y_select_date => 'Select date';
}

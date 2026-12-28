// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Finanzas';

  @override
  String get commonSave => 'Guardar';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonDelete => 'Eliminar';

  @override
  String get commonEdit => 'Editar';

  @override
  String get commonClose => 'Cerrar';

  @override
  String get commonSearch => 'Buscar';

  @override
  String get commonClearSearch => 'Limpiar búsqueda';

  @override
  String get commonAdd => 'Agregar';

  @override
  String get commonConfirm => 'Confirmar';

  @override
  String get commonRetry => 'Reintentar';

  @override
  String get commonLoading => 'Cargando...';

  @override
  String get commonSaving => 'Guardando...';

  @override
  String get commonYes => 'Sí';

  @override
  String get commonNo => 'No';

  @override
  String get commonOk => 'Aceptar';

  @override
  String get commonBack => 'Volver';

  @override
  String get commonNext => 'Siguiente';

  @override
  String get commonContinue => 'Continuar';

  @override
  String get commonOptional => 'Opcional';

  @override
  String get commonActions => 'Acciones';

  @override
  String get commonStatus => 'Estado';

  @override
  String get commonDate => 'Fecha';

  @override
  String get commonAmount => 'Monto';

  @override
  String get commonNotes => 'Notas';

  @override
  String get commonDescription => 'Descripción';

  @override
  String get commonName => 'Nombre';

  @override
  String get commonTotal => 'Total';

  @override
  String get commonError => 'Error';

  @override
  String get commonNoResults => 'Sin resultados';

  @override
  String get commonSelectDate => 'Seleccionar fecha';

  @override
  String get commonChange => 'Cambiar';

  @override
  String get commonRemove => 'Quitar';

  @override
  String get charts_title => 'Gráficas';

  @override
  String get charts_shareTooltip => 'Compartir resumen en Excel';

  @override
  String get charts_refreshTooltip => 'Actualizar';

  @override
  String get charts_shareSubject => 'Resumen financiero';

  @override
  String charts_shareText(String fileName) {
    return 'Resumen de finanzas en Excel ($fileName)';
  }

  @override
  String get charts_shareError => 'No se pudo compartir el resumen en Excel.';

  @override
  String get charts_sectionThisMonth => 'Este mes';

  @override
  String get charts_sectionLastSixMonths => 'Últimos 6 meses';

  @override
  String get charts_expensesByCategory => 'Gastos por categoría';

  @override
  String get charts_fixedVariableAnt => 'Fijos, variables y hormiga';

  @override
  String get charts_antExpensesByCategory => 'Gastos hormiga por categoría';

  @override
  String get charts_incomeVsExpenses => 'Ingresos vs. gastos';

  @override
  String get charts_monthlyBalance => 'Balance mensual';

  @override
  String charts_projectionSummary(String spent, String projected) {
    return 'Vas gastando $spent. Proyección fin de mes: $projected';
  }

  @override
  String get charts_noMovementsLastSixMonths =>
      'Sin movimientos en los últimos 6 meses';

  @override
  String get charts_noExpensesThisMonth => 'Sin gastos este mes';

  @override
  String get charts_noAntExpensesThisMonth => 'Sin gastos hormiga este mes';

  @override
  String get charts_surplus => 'Superávit';

  @override
  String get charts_deficit => 'Déficit';

  @override
  String get charts_income => 'Ingresos';

  @override
  String get charts_expenses => 'Gastos';

  @override
  String get charts_fixed => 'Fijos';

  @override
  String get charts_variable => 'Variables';

  @override
  String get charts_ant => 'Hormiga';

  @override
  String charts_netTooltip(String month, String amount) {
    return '$month\nNeto: $amount';
  }

  @override
  String charts_incomeTooltip(String month, String amount) {
    return '$month\nIngresos: $amount';
  }

  @override
  String charts_expenseTooltip(String month, String amount) {
    return '$month\nGastos: $amount';
  }

  @override
  String charts_barTooltip(String label, String amount, int percent) {
    return '$label: $amount ($percent% del total)';
  }

  @override
  String get charts_noPreviousMonthData => 'Sin datos del mes pasado';

  @override
  String charts_comparisonIncrease(int percent) {
    return '▲ +$percent% vs mes pasado';
  }

  @override
  String charts_comparisonDecrease(int percent) {
    return '▼ $percent% vs mes pasado';
  }

  @override
  String get charts_comparisonEqual => '= igual que mes pasado';

  @override
  String get charts_others => 'Otras';

  @override
  String get lan_sendTitle => 'Enviar por LAN';

  @override
  String get lan_receiveTitle => 'Recibir por LAN';

  @override
  String get lan_sendIntro =>
      'Abre \"Recibir por LAN\" en el otro dispositivo y escanea su código QR, o escribe sus datos manualmente.';

  @override
  String get lan_scanQr => 'Escanear QR';

  @override
  String get lan_connectionDetails => 'Datos de conexión';

  @override
  String get lan_ipAddress => 'Dirección IP';

  @override
  String get lan_port => 'Puerto';

  @override
  String get lan_code => 'Código';

  @override
  String get lan_sending => 'Enviando...';

  @override
  String get lan_sendButton => 'Enviar';

  @override
  String get lan_sendComplete => 'Envío completado';

  @override
  String lan_importSummary(int inserted, int updated, int skipped) {
    return '$inserted nuevas, $updated actualizadas, $skipped saltadas.';
  }

  @override
  String get lan_qrRead => 'Código QR leído. Revisa los datos y pulsa Enviar.';

  @override
  String get lan_invalidQr => 'QR inválido';

  @override
  String get lan_cameraUnavailable =>
      'No se pudo usar la cámara. Puedes escribir los datos manualmente.';

  @override
  String get lan_pointCamera => 'Apunta la cámara al código QR del receptor';

  @override
  String get lan_receiveComplete => 'Recepción completada';

  @override
  String get lan_warnings => 'Avisos';

  @override
  String get lan_done => 'Listo';

  @override
  String get lan_startingServer => 'Iniciando recepción...';

  @override
  String get lan_scanThisCode =>
      'Escanea este código desde el otro dispositivo';

  @override
  String lan_ipPort(String host, int port) {
    return 'IP: $host · Puerto: $port';
  }

  @override
  String lan_codeValue(String token) {
    return 'Código: $token';
  }

  @override
  String get lan_orEnterManually =>
      'También puedes escribir estos datos manualmente en el otro dispositivo.';

  @override
  String get lan_receivingData => 'Recibiendo datos y fusionándolos...';

  @override
  String get lan_waitingConnection => 'Esperando conexión...';

  @override
  String get reports_title => 'Reportes de negocio';

  @override
  String reports_from(String date) {
    return 'Desde: $date';
  }

  @override
  String reports_to(String date) {
    return 'Hasta: $date';
  }

  @override
  String get reports_monthlyProfit => 'Utilidad mensual';

  @override
  String get reports_monthlyProfitSubtitle =>
      'Basado en compras y ventas del mes';

  @override
  String get reports_topProductsByRevenue => 'Top productos por ingreso';

  @override
  String reports_units(int quantity) {
    return '$quantity uds';
  }

  @override
  String get reports_topProductsByQuantity => 'Top productos por cantidad';

  @override
  String get reports_marginByProduct => 'Margen por producto';

  @override
  String get reports_topCustomers => 'Clientes top';

  @override
  String get reports_slowMovers => 'Productos sin movimiento';

  @override
  String get reports_slowMoversSubtitle => 'Sin ventas en 30 días';

  @override
  String get reports_noData => 'Sin datos';

  @override
  String get reports_sales => 'Ventas';

  @override
  String get reports_purchases => 'Compras';

  @override
  String get reports_profit => 'Ganancia';

  @override
  String reports_monthSummary(String sales, String purchases, String profit) {
    return 'Ventas: $sales · Compras: $purchases · Ganancia: $profit';
  }

  @override
  String reports_priceCost(String price, String cost) {
    return 'Precio: $price · Costo: $cost';
  }

  @override
  String reports_soldEstimatedMargin(int quantity, String margin) {
    return 'vendidos $quantity · margen estimado $margin';
  }

  @override
  String reports_customerStats(int count, String revenue) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count órdenes',
      one: '1 orden',
      zero: '0 órdenes',
    );
    return '$_temp0 · $revenue';
  }

  @override
  String reports_stockNoSales(int stock, String unit) {
    return 'Stock: $stock $unit · sin ventas en 30 días';
  }

  @override
  String profile_unlockTitle(String name) {
    return 'Desbloquear \"$name\"';
  }

  @override
  String profile_lockoutMessage(int seconds) {
    return 'Perfil bloqueado temporalmente. Espera $seconds s o usa tu código de recuperación.';
  }

  @override
  String get profile_recoveryCodeLabel => 'Código de recuperación';

  @override
  String get profile_pinLabel4Or6 => 'PIN (4 o 6 dígitos)';

  @override
  String get profile_useBiometric => 'Usar biometría';

  @override
  String get profile_backToPin => 'Volver al PIN';

  @override
  String get profile_useRecoveryCode => 'Usar código de recuperación';

  @override
  String get profile_unlockButton => 'Desbloquear';

  @override
  String get profile_unlockFailed =>
      'No se pudo desbloquear el perfil. Inténtalo de nuevo.';

  @override
  String get profile_unlockBiometricFailed =>
      'No se pudo desbloquear con biometría.';

  @override
  String get profile_pickerTitle => 'Selecciona un perfil';

  @override
  String profile_lockedWait(String countdown) {
    return 'Bloqueado · espera $countdown';
  }

  @override
  String profile_lastUsed(String date) {
    return 'Último uso: $date';
  }

  @override
  String get profile_noRecentUse => 'Sin uso reciente';

  @override
  String profile_maxProfilesReached(int count) {
    return 'Límite de $count perfiles alcanzado.';
  }

  @override
  String get profile_newProfile => 'Nuevo perfil';

  @override
  String get profile_createFailed =>
      'No se pudo crear el perfil. Inténtalo de nuevo.';

  @override
  String get profile_recoveryCodeCopied =>
      'Código de recuperación copiado al portapapeles.';

  @override
  String get profile_setupSubtitle =>
      'Configura un nombre y un PIN para proteger tus datos financieros.';

  @override
  String get profile_profileType => 'Tipo de perfil';

  @override
  String get profile_typePersonal => 'Personal';

  @override
  String get profile_typeBusiness => 'Empresa';

  @override
  String get profile_businessName => 'Nombre comercial';

  @override
  String get profile_businessFeatures =>
      'Podrás gestionar productos, stock, ventas y compras';

  @override
  String get profile_profileNameLabel => 'Nombre del perfil';

  @override
  String get profile_profileNameHint => 'Ej. Personal';

  @override
  String get profile_nameRequired => 'Ingresa un nombre para el perfil.';

  @override
  String get profile_nameTooLong => 'Máximo 40 caracteres.';

  @override
  String get profile_pinLengthLabel => 'Longitud del PIN';

  @override
  String profile_pinDigits(int count) {
    return '$count dígitos';
  }

  @override
  String profile_pinFieldLabel(int count) {
    return 'PIN ($count dígitos)';
  }

  @override
  String profile_pinLengthError(int count) {
    return 'El PIN debe tener $count dígitos.';
  }

  @override
  String get profile_confirmPin => 'Confirmar PIN';

  @override
  String get profile_pinMismatch => 'Los PIN no coinciden.';

  @override
  String get profile_creatingProfile => 'Creando perfil...';

  @override
  String get profile_createProfileButton => 'Crear perfil';

  @override
  String get profile_saveRecoveryCodeTitle =>
      'Guarda tu código de recuperación';

  @override
  String get profile_recoveryCodeWarning =>
      'Este código se muestra una sola vez al crear el perfil. Si olvidas tu PIN, será la única forma de recuperar tus datos.';

  @override
  String get profile_copyButton => 'Copiar';

  @override
  String get profile_recoveryCodeConfirmed =>
      'Lo copié y lo guardé en un lugar seguro';

  @override
  String get profile_welcomeTitle => 'Bienvenido a Arca';

  @override
  String get profile_firstProfileSubtitle =>
      'Crea tu primer perfil para proteger tus finanzas en este dispositivo.';

  @override
  String get txTitle => 'Movimientos';

  @override
  String get txLoadMore => 'Cargar más';

  @override
  String get txSearchHint => 'Buscar por descripción o nota...';

  @override
  String get txMultipleSelection => 'Selección múltiple';

  @override
  String get txNewTransaction => 'Nuevo movimiento';

  @override
  String get txCancelSelection => 'Cancelar selección';

  @override
  String get txSelectAll => 'Seleccionar todos';

  @override
  String get txDeleteSelected => 'Eliminar seleccionados';

  @override
  String txSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seleccionados',
      one: '1 seleccionado',
    );
    return '$_temp0';
  }

  @override
  String get txSelectMultiple => 'Seleccionar varios';

  @override
  String get txDelete => 'Eliminar';

  @override
  String get txUndo => 'Deshacer';

  @override
  String get txAccount => 'Cuenta';

  @override
  String get txAccountBankLabel => 'Cuenta / Banco *';

  @override
  String get txDeletedAccount => 'Cuenta eliminada';

  @override
  String get txIncome => 'Ingreso';

  @override
  String get txExpense => 'Gasto';

  @override
  String get txIncomePlural => 'Ingresos';

  @override
  String get txExpensesPlural => 'Gastos';

  @override
  String get txAntBadge => 'Hormiga';

  @override
  String get txAntPlural => 'Hormigas';

  @override
  String get txAntExpense => 'Gasto hormiga';

  @override
  String get txAntExpenseSubtitle => 'Pequeños gastos diarios que se acumulan';

  @override
  String get txType => 'Tipo';

  @override
  String get txCategory => 'Categoría';

  @override
  String get txClassification => 'Clasificación';

  @override
  String get txNoCategory => 'Sin categoría';

  @override
  String get txFilterByType => 'Filtrar por tipo';

  @override
  String get txFilterByAccount => 'Filtrar por cuenta';

  @override
  String get txFilterByCategory => 'Filtrar por categoría';

  @override
  String get txFilterByDate => 'Filtrar por fecha';

  @override
  String get txFilterAll => 'Todos';

  @override
  String get txFilterExpensesOnly => 'Solo gastos';

  @override
  String get txFilterIncomeOnly => 'Solo ingresos';

  @override
  String get txFilterAntExpensesOnly => 'Solo gastos hormiga';

  @override
  String get txFilterAllAccounts => 'Todas las cuentas';

  @override
  String get txFilterAllCategories => 'Todas las categorías';

  @override
  String get txAnyDate => 'Cualquier fecha';

  @override
  String get txThisMonth => 'Este mes';

  @override
  String get txLast7Days => 'Últimos 7 días';

  @override
  String get txCustomRange => 'Elegir rango personalizado...';

  @override
  String get txClearFilters => 'Limpiar';

  @override
  String get txEmptyFiltered =>
      'No hay movimientos que coincidan con los filtros';

  @override
  String get txEmptyFilteredHint =>
      'Prueba cambiando la búsqueda o los filtros.';

  @override
  String get txEmpty => 'Aún no hay movimientos registrados';

  @override
  String get txEmptyHint =>
      'Usa el botón + para registrar tu primer movimiento.';

  @override
  String get txNewIncome => 'Nuevo ingreso';

  @override
  String get txNewExpense => 'Nuevo gasto';

  @override
  String get txQuickIncome => 'Ingreso rápido';

  @override
  String get txQuickExpense => 'Gasto rápido';

  @override
  String get txIncomeSaved => 'Ingreso registrado.';

  @override
  String get txExpenseSaved => 'Gasto registrado.';

  @override
  String get txDuplicate => 'Duplicar';

  @override
  String get txDuplicated => 'Movimiento duplicado.';

  @override
  String txDeletedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count movimientos eliminados.',
      one: 'Movimiento eliminado.',
    );
    return '$_temp0';
  }

  @override
  String get txErrorNoAccount =>
      'Debes seleccionar o crear una cuenta antes de guardar.';

  @override
  String get txErrorInvalidAmount => 'Ingresa un monto válido mayor que cero.';

  @override
  String get txErrorEnterAmount => 'Ingresa un monto.';

  @override
  String get txErrorInvalidExpression => 'Expresión matemática inválida.';

  @override
  String get txErrorNegativeAmount => 'El monto no puede ser negativo.';

  @override
  String get txErrorAmountPositive => 'El monto debe ser mayor que cero.';

  @override
  String get txSaveFailed =>
      'No se pudo guardar el movimiento. Inténtalo de nuevo.';

  @override
  String get txSelectAccount => 'Selecciona una cuenta.';

  @override
  String get txNoActiveAccounts =>
      'No hay cuentas activas. Crea una cuenta en Ajustes para registrar movimientos.';

  @override
  String get txCategoryOptional => 'Categoría (opcional)';

  @override
  String get txDescriptionHint => 'Ej. Almuerzo, café, pago de luz...';

  @override
  String get txNote => 'Nota';

  @override
  String get txNoteOptional => 'Nota (opcional)';

  @override
  String get txSaveAsTemplate => 'Guardar como plantilla';

  @override
  String get txSaveAsTemplateSubtitle =>
      'Reutiliza este movimiento con un toque';

  @override
  String get txTemplateNameOptional => 'Nombre de la plantilla (opcional)';

  @override
  String get txTemplateNameHint => 'Si lo dejas vacío se usará la descripción';

  @override
  String get txSaveTransaction => 'Guardar movimiento';

  @override
  String get txQuickTemplates => 'Plantillas rápidas';

  @override
  String get txAmountHint => '0.00 o 12*3';

  @override
  String get txCompleteOperation => 'Completa la operación (ej. 12*3)';

  @override
  String get txCalculateResult => 'Calcular resultado';

  @override
  String get txDismissAlert => 'Descartar alerta';

  @override
  String get products_activate => 'Activar';

  @override
  String get products_activated => 'Producto activado.';

  @override
  String get products_active => 'Activo';

  @override
  String get products_activeSubtitle => 'Los productos inactivos no se ofrecen';

  @override
  String get products_adjustAction => 'Ajustar';

  @override
  String get products_adjustIn => 'Ajuste (+)';

  @override
  String get products_adjustOut => 'Ajuste (-)';

  @override
  String get products_allProducts => 'Todos los productos';

  @override
  String get products_barcode => 'Código de barras';

  @override
  String get products_category => 'Categoría';

  @override
  String get products_clearFilters => 'Limpiar filtros';

  @override
  String products_codeValue(Object value) {
    return 'Cód: $value';
  }

  @override
  String get products_cost => 'Costo';

  @override
  String products_costValue(Object amount) {
    return 'Costo $amount';
  }

  @override
  String products_currentStockValue(Object stock, Object unit) {
    return 'Stock actual: $stock $unit';
  }

  @override
  String get products_deactivate => 'Desactivar';

  @override
  String get products_deactivated => 'Producto desactivado.';

  @override
  String get products_delete => 'Borrar';

  @override
  String products_deleteConfirm(Object name) {
    return '¿Borrar \"$name\"? Los movimientos de inventario se conservarán.';
  }

  @override
  String get products_deleteTitle => 'Borrar producto';

  @override
  String get products_deleted => 'Producto borrado.';

  @override
  String get products_detailTitle => 'Producto';

  @override
  String get products_details => 'Datos del producto';

  @override
  String get products_editTitle => 'Editar producto';

  @override
  String get products_emptySubtitle =>
      'Toca \"Nuevo producto\" para agregar el primero.';

  @override
  String get products_emptyTitle => 'Aún no hay productos';

  @override
  String get products_errCostPriceNonNegative =>
      'El costo y el precio deben ser mayores o iguales a 0.';

  @override
  String get products_errInvalidExpression => 'Expresión inválida.';

  @override
  String get products_errMinStockNegative =>
      'El stock mínimo no puede ser negativo.';

  @override
  String get products_errNameRequired => 'Ingresa un nombre para el producto.';

  @override
  String get products_errNonNegative => 'No puede ser negativo.';

  @override
  String get products_errReviewCostPrice =>
      'Revisa el costo y el precio de venta.';

  @override
  String get products_errSaveFailed => 'No se pudo guardar el producto.';

  @override
  String get products_filterByProduct => 'Filtrar por producto';

  @override
  String get products_from => 'Desde';

  @override
  String products_fromDate(Object date) {
    return 'Desde: $date';
  }

  @override
  String get products_inactive => 'Inactivo';

  @override
  String get products_lowStockBadge => 'Bajo stock';

  @override
  String get products_lowStockOnly => 'Solo bajo stock';

  @override
  String get products_minStock => 'Stock mínimo';

  @override
  String products_minStockValue(Object stock, Object unit) {
    return 'Stock mínimo: $stock $unit';
  }

  @override
  String get products_movementIn => 'Entrada';

  @override
  String products_movementInQty(Object quantity) {
    return 'Entrada · +$quantity';
  }

  @override
  String get products_movementOut => 'Salida';

  @override
  String products_movementOutQty(Object quantity) {
    return 'Salida · -$quantity';
  }

  @override
  String get products_movementsLoadError =>
      'No se pudieron cargar los movimientos.';

  @override
  String get products_new => 'Nuevo producto';

  @override
  String get products_noMovements => 'Sin movimientos de inventario';

  @override
  String get products_noMovementsFiltered => 'Prueba con otros filtros.';

  @override
  String get products_noMovementsHint =>
      'Registra una entrada o salida desde un producto.';

  @override
  String get products_noMovementsRecorded => 'Sin movimientos registrados';

  @override
  String get products_noResultsSubtitle =>
      'Prueba con otro término o quita los filtros.';

  @override
  String get products_notFound => 'Producto no encontrado.';

  @override
  String get products_recentMovements => 'Últimos movimientos';

  @override
  String get products_salePrice => 'Precio venta';

  @override
  String get products_salePriceLabel => 'Precio de venta';

  @override
  String get products_searchHint => 'Nombre, SKU o código de barras';

  @override
  String get products_searchLabel => 'Buscar producto';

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
  String get products_tabMovements => 'Movimientos';

  @override
  String get products_tabProducts => 'Productos';

  @override
  String get products_title => 'Almacén';

  @override
  String get products_to => 'Hasta';

  @override
  String products_toDate(Object date) {
    return 'Hasta: $date';
  }

  @override
  String get products_uncategorized => 'Sin categoría';

  @override
  String get products_unit => 'Unidad';

  @override
  String get products_unitBox => 'Caja';

  @override
  String get products_unitKg => 'Kilogramo (kg)';

  @override
  String get products_unitL => 'Litro (l)';

  @override
  String get products_unitUnit => 'Unidad';

  @override
  String get products_viewAll => 'Ver todo';

  @override
  String get purchases_addProduct => 'Agregar producto';

  @override
  String get purchases_bank => 'Banco';

  @override
  String get purchases_clearDates => 'Limpiar fechas';

  @override
  String get purchases_created => 'Compra creada';

  @override
  String purchases_dateWithValue(Object date) {
    return 'Fecha: $date';
  }

  @override
  String get purchases_deleteAction => 'Borrar';

  @override
  String get purchases_deleteFailed => 'No se pudo borrar la compra.';

  @override
  String get purchases_deleteMessage =>
      '¿Borrar esta compra? El stock de los productos bajará y se eliminará el gasto asociado.';

  @override
  String get purchases_deleteTitle => 'Borrar compra';

  @override
  String get purchases_deleted => 'Compra borrada.';

  @override
  String get purchases_detailTitle => 'Detalle de compra';

  @override
  String get purchases_emptyFilteredSubtitle =>
      'Prueba con otro estado o rango de fechas.';

  @override
  String get purchases_emptyFilteredTitle => 'Sin compras para este filtro';

  @override
  String get purchases_emptySubtitle =>
      'Toca \"Nueva compra\" para registrar la primera.';

  @override
  String get purchases_emptyTitle => 'Aún no hay compras';

  @override
  String get purchases_errorAddProduct =>
      'Agrega al menos un producto a la compra.';

  @override
  String get purchases_errorInvalidTax => 'El impuesto no es válido.';

  @override
  String get purchases_errorLocked =>
      'Debes desbloquear un perfil para ver la compra.';

  @override
  String get purchases_errorNegativeCost => 'El costo no puede ser negativo.';

  @override
  String get purchases_errorQuantity =>
      'La cantidad de cada línea debe ser mayor que cero.';

  @override
  String get purchases_errorSelectBank => 'Selecciona un banco.';

  @override
  String get purchases_errorSelectProduct =>
      'Selecciona un producto en cada línea de la compra.';

  @override
  String get purchases_errorUnitCost => 'Ingresa un costo unitario válido.';

  @override
  String get purchases_filterAll => 'Todas';

  @override
  String get purchases_filterPaid => 'Pagadas';

  @override
  String get purchases_filterUnpaid => 'Pendientes de pago';

  @override
  String get purchases_from => 'Desde';

  @override
  String purchases_fromWithDate(Object date) {
    return 'Desde: $date';
  }

  @override
  String get purchases_loadFailed => 'No se pudo cargar la compra.';

  @override
  String get purchases_markPaid => 'Marcar pagada';

  @override
  String get purchases_markUnpaid => 'Marcar pendiente';

  @override
  String get purchases_markedPaid => 'Compra marcada como pagada.';

  @override
  String get purchases_markedUnpaid => 'Compra marcada como pendiente de pago.';

  @override
  String get purchases_new => 'Nueva compra';

  @override
  String get purchases_noSupplier => 'Sin proveedor';

  @override
  String get purchases_notFound => 'La compra seleccionada no existe.';

  @override
  String get purchases_paidDate => 'Fecha pago';

  @override
  String get purchases_product => 'Producto';

  @override
  String purchases_productNumbered(Object number) {
    return 'Producto $number';
  }

  @override
  String get purchases_products => 'Productos';

  @override
  String get purchases_quantity => 'Cantidad';

  @override
  String get purchases_removeLine => 'Quitar línea';

  @override
  String get purchases_saveFailed => 'No se pudo guardar la compra.';

  @override
  String get purchases_selectBank => 'Selecciona un banco';

  @override
  String get purchases_statusPaid => 'Pagada';

  @override
  String get purchases_statusPending => 'Pendiente';

  @override
  String purchases_stockPreview(
    Object current,
    Object unit,
    Object qty,
    Object after,
  ) {
    return 'Stock actual: $current $unit · después: $current+$qty = $after $unit';
  }

  @override
  String get purchases_subtotal => 'Subtotal';

  @override
  String get purchases_supplier => 'Proveedor';

  @override
  String get purchases_tax => 'Impuesto';

  @override
  String get purchases_title => 'Compras';

  @override
  String get purchases_to => 'Hasta';

  @override
  String purchases_toWithDate(Object date) {
    return 'Hasta: $date';
  }

  @override
  String get purchases_undo => 'Deshacer';

  @override
  String get purchases_unitCost => 'Costo unitario';

  @override
  String get purchases_viewDetail => 'Ver detalle';

  @override
  String get suppliers_activate => 'Activar';

  @override
  String get suppliers_activated => 'Proveedor activado.';

  @override
  String get suppliers_active => 'Activo';

  @override
  String get suppliers_deactivate => 'Desactivar';

  @override
  String get suppliers_deactivated => 'Proveedor desactivado.';

  @override
  String get suppliers_deleteAction => 'Borrar';

  @override
  String suppliers_deleteMessage(Object name) {
    return '¿Borrar a \"$name\"?';
  }

  @override
  String get suppliers_deleteTitle => 'Borrar proveedor';

  @override
  String get suppliers_deleted => 'Proveedor borrado.';

  @override
  String get suppliers_editTitle => 'Editar proveedor';

  @override
  String get suppliers_email => 'Email';

  @override
  String get suppliers_emptySearchSubtitle =>
      'Prueba con otro término de búsqueda.';

  @override
  String get suppliers_emptySubtitle =>
      'Toca \"Nuevo proveedor\" para agregar el primero.';

  @override
  String get suppliers_emptyTitle => 'Aún no hay proveedores';

  @override
  String get suppliers_errorEmail => 'Ingresa un email válido.';

  @override
  String get suppliers_errorName => 'Ingresa un nombre para el proveedor.';

  @override
  String get suppliers_inactive => 'Inactivo';

  @override
  String get suppliers_new => 'Nuevo proveedor';

  @override
  String get suppliers_phone => 'Teléfono';

  @override
  String get suppliers_saveFailed => 'No se pudo guardar el proveedor.';

  @override
  String get suppliers_searchHint => 'Nombre, teléfono o email';

  @override
  String get suppliers_searchLabel => 'Buscar proveedor';

  @override
  String get suppliers_title => 'Proveedores';

  @override
  String get sales_addProduct => 'Agregar producto';

  @override
  String get sales_bank => 'Banco';

  @override
  String get sales_clearDates => 'Limpiar fechas';

  @override
  String get sales_created => 'Venta creada';

  @override
  String get sales_customer => 'Cliente';

  @override
  String sales_dateLabel(Object date) {
    return 'Fecha: $date';
  }

  @override
  String get sales_deleteConfirm =>
      '¿Borrar esta venta? Se restaurará el stock de los productos y se eliminará el ingreso asociado.';

  @override
  String get sales_deleteSale => 'Borrar venta';

  @override
  String get sales_deleted => 'Venta borrada.';

  @override
  String get sales_emptyFilterSubtitle =>
      'Prueba con otro estado o rango de fechas.';

  @override
  String get sales_emptyFilterTitle => 'Sin ventas para este filtro';

  @override
  String get sales_emptySubtitle =>
      'Toca \"Nueva venta\" para registrar la primera.';

  @override
  String get sales_emptyTitle => 'Aún no hay ventas';

  @override
  String get sales_errorAddProduct => 'Agrega al menos un producto a la venta.';

  @override
  String get sales_errorNegativePrice => 'El precio no puede ser negativo.';

  @override
  String get sales_errorQuantity =>
      'La cantidad de cada línea debe ser mayor que cero.';

  @override
  String get sales_errorSave => 'No se pudo guardar la venta.';

  @override
  String get sales_errorSelectBank => 'Selecciona un banco.';

  @override
  String get sales_errorSelectLineProduct =>
      'Selecciona un producto en cada línea de la venta.';

  @override
  String get sales_errorTax => 'El impuesto no es válido.';

  @override
  String get sales_errorUnitPrice => 'Ingresa un precio unitario válido.';

  @override
  String get sales_filterAll => 'Todas';

  @override
  String get sales_filterPaid => 'Pagadas';

  @override
  String get sales_filterUnpaid => 'Pendientes de cobro';

  @override
  String get sales_from => 'Desde';

  @override
  String sales_fromDate(Object date) {
    return 'Desde: $date';
  }

  @override
  String sales_insufficientStock(Object available, Object requested) {
    return 'Stock insuficiente: hay $available, pides $requested';
  }

  @override
  String get sales_markPaid => 'Marcar pagada';

  @override
  String get sales_markUnpaid => 'Marcar pendiente';

  @override
  String get sales_markedPaid => 'Venta marcada como pagada.';

  @override
  String get sales_markedUnpaid => 'Venta marcada como pendiente de cobro.';

  @override
  String get sales_newSale => 'Nueva venta';

  @override
  String get sales_noCustomer => 'Sin cliente';

  @override
  String get sales_paymentDate => 'Fecha pago';

  @override
  String get sales_product => 'Producto';

  @override
  String sales_productNumber(Object number) {
    return 'Producto $number';
  }

  @override
  String get sales_products => 'Productos';

  @override
  String get sales_quantity => 'Cantidad';

  @override
  String get sales_removeLine => 'Quitar línea';

  @override
  String get sales_selectBank => 'Selecciona un banco';

  @override
  String get sales_statusPaid => 'Pagada';

  @override
  String get sales_statusPending => 'Pendiente';

  @override
  String sales_stockAvailable(Object stock, Object unit) {
    return 'Stock disponible: $stock $unit';
  }

  @override
  String get sales_subtotal => 'Subtotal';

  @override
  String get sales_tax => 'Impuesto';

  @override
  String get sales_title => 'Ventas';

  @override
  String get sales_to => 'Hasta';

  @override
  String sales_toDate(Object date) {
    return 'Hasta: $date';
  }

  @override
  String get sales_undo => 'Deshacer';

  @override
  String get sales_unitPrice => 'Precio unitario';

  @override
  String get sales_viewDetail => 'Ver detalle';

  @override
  String get customers_newCustomer => 'Nuevo cliente';

  @override
  String get savings_activate => 'Activar';

  @override
  String get savings_clearDeadline => 'Quitar fecha límite';

  @override
  String savings_daysRemaining(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Quedan $days días',
      one: 'Queda 1 día',
      zero: 'Vence hoy',
    );
    return '$_temp0';
  }

  @override
  String get savings_deactivate => 'Desactivar';

  @override
  String get savings_deadlineLabel => 'Fecha límite';

  @override
  String savings_deadlineWithDate(Object date) {
    return 'Fecha límite: $date';
  }

  @override
  String savings_deadlineWithDateStatus(Object date, Object status) {
    return 'Fecha límite: $date · $status';
  }

  @override
  String get savings_deleteAction => 'Borrar';

  @override
  String savings_deleteGoalConfirm(Object name) {
    return '¿Borrar \"$name\"? Sus aportes dejarán de mostrarse.';
  }

  @override
  String get savings_deleteGoalTitle => 'Borrar meta de ahorro';

  @override
  String get savings_editGoalTitle => 'Editar meta de ahorro';

  @override
  String get savings_emptySubtitle =>
      'Toca \"Nueva meta\" para empezar a ahorrar para tus objetivos.';

  @override
  String get savings_emptyTitle => 'Aún no tienes metas de ahorro';

  @override
  String get savings_goalActivated => 'Meta activada.';

  @override
  String get savings_goalActiveStatus => 'Meta activa';

  @override
  String get savings_goalCompleted => 'Meta completada';

  @override
  String savings_goalCounts(int active, int completed) {
    String _temp0 = intl.Intl.pluralLogic(
      active,
      locale: localeName,
      other: '$active metas activas',
      one: '1 meta activa',
    );
    String _temp1 = intl.Intl.pluralLogic(
      completed,
      locale: localeName,
      other: '$completed completadas',
      one: '1 completada',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get savings_goalDeactivated => 'Meta desactivada.';

  @override
  String get savings_goalDeleted => 'Meta de ahorro borrada.';

  @override
  String get savings_goalInactiveStatus => 'Meta inactiva';

  @override
  String get savings_goalNameLabel => 'Nombre de la meta';

  @override
  String get savings_goalNameRequired => 'Ingresa un nombre para la meta.';

  @override
  String get savings_goalsTitle => 'Metas de ahorro';

  @override
  String get savings_inactiveGoalsHint =>
      'Las metas inactivas no se muestran en el resumen';

  @override
  String get savings_invalidTargetAmount => 'Ingresa un monto objetivo válido.';

  @override
  String get savings_linkedAccountLabel => 'Cuenta asociada';

  @override
  String get savings_newGoal => 'Nueva meta';

  @override
  String get savings_newGoalTitle => 'Nueva meta de ahorro';

  @override
  String get savings_noDeadline => 'Sin fecha límite';

  @override
  String get savings_noLinkedAccount => 'Sin cuenta asociada';

  @override
  String get savings_pickDate => 'Elegir fecha';

  @override
  String savings_progressOfTarget(Object saved, Object target) {
    return '$saved de $target';
  }

  @override
  String savings_remainingAmount(Object amount) {
    return 'Falta $amount';
  }

  @override
  String get savings_saveError => 'No se pudo guardar la meta de ahorro.';

  @override
  String get savings_statusCompleted => 'Completada';

  @override
  String get savings_statusInactive => 'Inactiva';

  @override
  String get savings_statusOverdue => 'Vencida';

  @override
  String get savings_targetAmountLabel => 'Monto objetivo';

  @override
  String get savings_totalSavings => 'Ahorro total';

  @override
  String get scheduled_activate => 'Activar';

  @override
  String get scheduled_activated => 'Programado activado.';

  @override
  String get scheduled_active => 'Activo';

  @override
  String get scheduled_activeHelper =>
      'Los programados inactivos no aparecen como pendientes';

  @override
  String get scheduled_activeInstallments => 'Cuotas activas';

  @override
  String get scheduled_amountPerInstallment => 'Monto por cuota';

  @override
  String get scheduled_bankLabel => 'Banco';

  @override
  String scheduled_bankLabelInactive(Object bank) {
    return '$bank (inactiva)';
  }

  @override
  String get scheduled_cardLast4Hint => 'Opcional, ej. 1234';

  @override
  String get scheduled_cardLast4Label => 'Últimos 4 del plástico';

  @override
  String get scheduled_categoryLabel => 'Categoría';

  @override
  String get scheduled_completed => 'Completada';

  @override
  String get scheduled_created => 'Programado creado.';

  @override
  String scheduled_day(Object day) {
    return 'Día $day';
  }

  @override
  String scheduled_dayAmount(Object day, Object amount) {
    return 'Día $day · $amount';
  }

  @override
  String get scheduled_dayHelper =>
      'Día del mes en que se espera el movimiento';

  @override
  String get scheduled_dayLabel => 'Día';

  @override
  String get scheduled_dayRangeError => 'Ingresa un día entre 1 y 31.';

  @override
  String get scheduled_deactivate => 'Desactivar';

  @override
  String get scheduled_deactivated => 'Programado desactivado.';

  @override
  String get scheduled_deleteMessage =>
      'Se quitará de los pendientes. Los movimientos ya registrados se conservarán.';

  @override
  String scheduled_deleteTitle(Object name) {
    return 'Eliminar \"$name\"';
  }

  @override
  String get scheduled_deleted => 'Programado eliminado.';

  @override
  String scheduled_descriptionHint(Object name) {
    return 'Por defecto: $name';
  }

  @override
  String get scheduled_descriptionOptional => 'Descripción (opcional)';

  @override
  String get scheduled_editTitle => 'Editar programado';

  @override
  String get scheduled_emptyFixedExpenses => 'Sin gastos fijos programados';

  @override
  String get scheduled_emptyHint => 'Toca \"Nuevo\" para agregar uno.';

  @override
  String get scheduled_emptyIncome => 'Sin ingresos programados';

  @override
  String get scheduled_emptyInstallments => 'Sin compras en cuotas';

  @override
  String get scheduled_inactive => 'Inactivo';

  @override
  String scheduled_incomeRegistered(Object name) {
    return 'Ingreso registrado: $name.';
  }

  @override
  String scheduled_installmentDetail(Object paid, Object total, Object amount) {
    return '$paid/$total cuotas · $amount c/u';
  }

  @override
  String scheduled_installmentOf(Object current, Object total) {
    return 'Cuota $current de $total';
  }

  @override
  String scheduled_installmentPaid(Object number, Object name) {
    return 'Cuota $number pagada: $name.';
  }

  @override
  String scheduled_installmentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuotas',
      one: '1 cuota',
    );
    return '$_temp0';
  }

  @override
  String get scheduled_invalidAmount =>
      'Ingresa un monto válido mayor que cero.';

  @override
  String get scheduled_invalidDay => 'El día debe estar entre 1 y 31.';

  @override
  String get scheduled_invalidInstallments =>
      'Ingresa un total de cuotas mayor que cero.';

  @override
  String scheduled_monthSkipped(Object name) {
    return 'Mes omitido: $name.';
  }

  @override
  String get scheduled_nameHint => 'Ej. Sueldo, Internet, Nevera...';

  @override
  String get scheduled_nameRequired => 'Ingresa un nombre.';

  @override
  String get scheduled_new => 'Nuevo';

  @override
  String get scheduled_newFixedExpenseTitle => 'Nuevo gasto fijo';

  @override
  String get scheduled_newIncomeTitle => 'Nuevo ingreso programado';

  @override
  String get scheduled_newInstallmentTitle => 'Nueva compra en cuotas';

  @override
  String get scheduled_noAccount => 'Sin cuenta';

  @override
  String get scheduled_noActiveInstallments => 'Sin cuotas activas';

  @override
  String get scheduled_noCategory => 'Sin categoría';

  @override
  String get scheduled_noPending => 'Sin pendientes este mes';

  @override
  String get scheduled_overdue => 'vencido';

  @override
  String scheduled_payInstallment(Object number) {
    return 'Pagar cuota $number';
  }

  @override
  String scheduled_paymentRegistered(Object name) {
    return 'Pago registrado: $name.';
  }

  @override
  String scheduled_pendingExpenseDetail(Object day, Object amount) {
    return 'Día $day · Gasto fijo · $amount';
  }

  @override
  String scheduled_pendingIncomeDetail(Object day, Object amount) {
    return 'Día $day · Ingreso · $amount';
  }

  @override
  String get scheduled_pendingThisMonth => 'Pendientes del mes';

  @override
  String scheduled_perUnitAmount(Object amount) {
    return '$amount c/u';
  }

  @override
  String scheduled_remainingAmount(Object amount) {
    return 'Faltan $amount';
  }

  @override
  String get scheduled_saveError =>
      'No se pudo guardar el programado. Inténtalo de nuevo.';

  @override
  String scheduled_skipExpenseConfirm(Object name) {
    return '¿No se pagó \"$name\" este mes? Se marcará el período como omitido sin afectar tu saldo.';
  }

  @override
  String get scheduled_skipExpenseHint => 'no se pagó este mes';

  @override
  String scheduled_skipIncomeConfirm(Object name) {
    return '¿No se recibió \"$name\" este mes? Se marcará el período como omitido sin afectar tu saldo.';
  }

  @override
  String get scheduled_skipIncomeHint => 'no se recibió este mes';

  @override
  String get scheduled_skipThisMonth => 'Saltar este mes';

  @override
  String get scheduled_startDate => 'Fecha de inicio';

  @override
  String get scheduled_tabFixedExpenses => 'Fijos';

  @override
  String get scheduled_tabIncome => 'Ingresos';

  @override
  String get scheduled_tabInstallments => 'Cuotas';

  @override
  String get scheduled_title => 'Programados';

  @override
  String get scheduled_totalInstallmentsHint => 'Ej. 12';

  @override
  String get scheduled_totalInstallmentsLabel => 'Total de cuotas';

  @override
  String get scheduled_undo => 'Deshacer';

  @override
  String get scheduled_updated => 'Programado actualizado.';

  @override
  String get shipments_address => 'Dirección';

  @override
  String get shipments_associatedSale => 'Venta asociada';

  @override
  String get shipments_carrier => 'Transportista';

  @override
  String get shipments_carrierHint => 'Ej. MRW, Zoom, DHL';

  @override
  String get shipments_cost => 'Costo del envío';

  @override
  String get shipments_costInfo =>
      'El costo de envío es informativo. Si querés registrarlo como gasto, agregalo manualmente en Movimientos.';

  @override
  String get shipments_created => 'Envío creado';

  @override
  String get shipments_deleteAction => 'Borrar';

  @override
  String shipments_deleteConfirm(Object carrier, Object recipient) {
    return '¿Borrar el envío de $carrier para \"$recipient\"?';
  }

  @override
  String get shipments_deleteTitle => 'Borrar envío';

  @override
  String get shipments_deleted => 'Envío borrado.';

  @override
  String get shipments_emptyFilteredHint =>
      'Prueba con otro filtro o búsqueda.';

  @override
  String get shipments_emptyHint =>
      'Toca \"Nuevo envío\" para registrar el primero.';

  @override
  String get shipments_emptyTitle => 'Aún no hay envíos';

  @override
  String get shipments_errorAddress => 'Ingresa la dirección de entrega.';

  @override
  String get shipments_errorCarrier => 'Ingresa el transportista.';

  @override
  String get shipments_errorInvalidCost => 'Ingresa un costo de envío válido.';

  @override
  String get shipments_errorNegativeCost =>
      'El costo del envío no puede ser negativo.';

  @override
  String get shipments_errorRecipient => 'Ingresa el nombre del destinatario.';

  @override
  String get shipments_errorSave => 'No se pudo guardar el envío.';

  @override
  String shipments_estimatedDate(Object date) {
    return 'Fecha estimada: $date';
  }

  @override
  String get shipments_estimatedDateOptional =>
      'Fecha estimada de entrega (opcional)';

  @override
  String shipments_estimatedOn(Object date) {
    return 'Est: $date';
  }

  @override
  String get shipments_filterAll => 'Todos';

  @override
  String get shipments_filterDelivered => 'Entregados';

  @override
  String get shipments_filterFailed => 'Fallidos';

  @override
  String get shipments_filterInTransit => 'En tránsito';

  @override
  String get shipments_filterPending => 'Pendientes';

  @override
  String get shipments_isPaid => '¿Pagado?';

  @override
  String get shipments_linkedToSale => 'Asociado a venta';

  @override
  String get shipments_monthApr => 'abr';

  @override
  String get shipments_monthAug => 'ago';

  @override
  String get shipments_monthDec => 'dic';

  @override
  String get shipments_monthFeb => 'feb';

  @override
  String get shipments_monthJan => 'ene';

  @override
  String get shipments_monthJul => 'jul';

  @override
  String get shipments_monthJun => 'jun';

  @override
  String get shipments_monthMar => 'mar';

  @override
  String get shipments_monthMay => 'may';

  @override
  String get shipments_monthNov => 'nov';

  @override
  String get shipments_monthOct => 'oct';

  @override
  String get shipments_monthSep => 'sep';

  @override
  String get shipments_new => 'Nuevo envío';

  @override
  String get shipments_noAssociatedSale => 'Sin venta asociada';

  @override
  String get shipments_noCustomer => 'Sin cliente';

  @override
  String get shipments_other => 'Otro.';

  @override
  String get shipments_paid => 'Pagado';

  @override
  String get shipments_recipientName => 'Nombre del destinatario';

  @override
  String get shipments_removeDate => 'Quitar fecha';

  @override
  String shipments_saleOption(Object day, Object month) {
    return 'Venta $day $month';
  }

  @override
  String get shipments_searchHint => 'Tracking, transportista o destinatario';

  @override
  String get shipments_searchLabel => 'Buscar envío';

  @override
  String shipments_shippedOn(Object date) {
    return 'Enviado: $date';
  }

  @override
  String get shipments_statusDelivered => 'Entregado';

  @override
  String get shipments_statusFailed => 'Fallido';

  @override
  String get shipments_statusInTransit => 'En tránsito';

  @override
  String get shipments_statusPending => 'Pendiente';

  @override
  String get shipments_statusPickedUp => 'Recogido';

  @override
  String get shipments_statusReturned => 'Devuelto';

  @override
  String get shipments_title => 'Envíos';

  @override
  String get shipments_trackingHint => 'Ej. ABC123';

  @override
  String get shipments_trackingNumber => 'Número de seguimiento';

  @override
  String get shipments_undo => 'Deshacer';

  @override
  String get shipments_unpaid => 'Pendiente';

  @override
  String get navHome => 'Inicio';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get commonProfileLockedShare =>
      'Debes desbloquear un perfil para compartir el resumen.';

  @override
  String get commonNote => 'Nota';

  @override
  String get commonUndo => 'Deshacer';

  @override
  String get commonRegistering => 'Registrando...';

  @override
  String get commonProduct => 'Producto';

  @override
  String get commonNoteOptional => 'Nota (opcional)';

  @override
  String get commonTryAgain => 'Intenta de nuevo.';

  @override
  String get customers_title => 'Clientes';

  @override
  String get customers_deleteTitle => 'Borrar cliente';

  @override
  String customers_deleteMessage(Object name) {
    return '¿Borrar a \"$name\"?';
  }

  @override
  String get customers_deleteAction => 'Borrar';

  @override
  String get customers_deleted => 'Cliente borrado.';

  @override
  String get customers_activate => 'Activar';

  @override
  String get customers_deactivate => 'Desactivar';

  @override
  String get customers_activated => 'Cliente activado.';

  @override
  String get customers_deactivated => 'Cliente desactivado.';

  @override
  String get customers_searchLabel => 'Buscar cliente';

  @override
  String get customers_searchHint => 'Nombre, teléfono o email';

  @override
  String get customers_emptyTitle => 'Aún no hay clientes';

  @override
  String get customers_emptySubtitle =>
      'Toca \"Nuevo cliente\" para agregar el primero.';

  @override
  String get customers_emptySearchSubtitle =>
      'Prueba con otro término de búsqueda.';

  @override
  String get customers_inactive => 'Inactivo';

  @override
  String get customers_saveError => 'No se pudo guardar el cliente.';

  @override
  String get customers_editTitle => 'Editar cliente';

  @override
  String get customers_nameRequired => 'Ingresa un nombre para el cliente.';

  @override
  String get customers_phone => 'Teléfono';

  @override
  String get customers_email => 'Email';

  @override
  String get customers_emailInvalid => 'Ingresa un email válido.';

  @override
  String get customers_active => 'Activo';

  @override
  String get debtDetail_paymentRegistered => 'Pago registrado.';

  @override
  String get debtDetail_deletePaymentTitle => 'Eliminar pago';

  @override
  String get debtDetail_deletePaymentConfirm =>
      '¿Eliminar este pago de la deuda?';

  @override
  String get debtDetail_paymentDeleted => 'Pago eliminado.';

  @override
  String get debtDetail_notFound => 'Deuda no encontrada.';

  @override
  String get debtDetail_editTooltip => 'Editar deuda';

  @override
  String get debtDetail_registerPayment => 'Registrar pago';

  @override
  String get debtDetail_paymentsTitle => 'Pagos registrados';

  @override
  String get debtDetail_paymentsLoadError => 'No se pudieron cargar los pagos.';

  @override
  String get debtDetail_noPaymentsTitle => 'Sin pagos registrados';

  @override
  String get debtDetail_noPaymentsSubtitle =>
      'Registra tu primer pago para reducir la deuda.';

  @override
  String get debtDetail_progressTitle => 'Avance de la deuda';

  @override
  String get debtDetail_noBalance => 'Sin saldo pendiente';

  @override
  String get debtDetail_dueDateLabel => 'Vencimiento';

  @override
  String debtDetail_dueDateStatus(Object date, Object status) {
    return '$date · $status';
  }

  @override
  String get debtDetail_paymentFallback => 'Pago';

  @override
  String debtDetail_paymentLinked(Object date) {
    return '$date · Movimiento vinculado';
  }

  @override
  String get debtDetail_deletePaymentTooltip => 'Eliminar pago';

  @override
  String get debtForm_invalidAmount => 'Ingresa un monto principal válido.';

  @override
  String get debtForm_saveError => 'No se pudo guardar la deuda.';

  @override
  String get debtForm_newTitle => 'Nueva deuda';

  @override
  String get debtForm_editTitle => 'Editar deuda';

  @override
  String get debtForm_counterparty => 'Contraparte';

  @override
  String get debtForm_counterpartyHint => 'Ej. Juan Pérez o banco';

  @override
  String get debtForm_counterpartyRequired =>
      'Ingresa un nombre para la deuda.';

  @override
  String get debtForm_principalLabel => 'Monto principal';

  @override
  String get debtForm_dueDateLabel => 'Fecha de vencimiento';

  @override
  String get debtForm_noDueDate => 'Sin vencimiento';

  @override
  String get debtForm_pickDate => 'Elegir fecha';

  @override
  String get debtForm_removeDueDate => 'Quitar vencimiento';

  @override
  String get debtForm_notesOptional => 'Notas (opcional)';

  @override
  String get debtForm_active => 'Deuda activa';

  @override
  String get debtForm_activeHelper =>
      'Las deudas inactivas no se muestran en el resumen';

  @override
  String get debtPayment_invalidAmount => 'Ingresa un monto válido.';

  @override
  String get debtPayment_saveError => 'No se pudo registrar el pago.';

  @override
  String get debtPayment_newTitle => 'Nuevo pago';

  @override
  String get debtPayment_amountLabel => 'Monto del pago';

  @override
  String get debtPayment_linkLabel => 'Vincular a un movimiento (opcional)';

  @override
  String get debtPayment_noLink => 'Sin movimiento vinculado';

  @override
  String get debtPayment_saveButton => 'Guardar pago';

  @override
  String get debts_title => 'Deudas y préstamos';

  @override
  String get debts_new => 'Nueva deuda';

  @override
  String get debts_deleteTitle => 'Borrar deuda';

  @override
  String debts_deleteConfirm(Object name) {
    return '¿Borrar la deuda con \"$name\"? Sus pagos dejarán de mostrarse.';
  }

  @override
  String get debts_deleteAction => 'Borrar';

  @override
  String get debts_deleted => 'Deuda borrada.';

  @override
  String get debts_settled => 'Deuda saldada';

  @override
  String get debts_activeStatus => 'Deuda activa';

  @override
  String get debts_inactiveStatus => 'Deuda inactiva';

  @override
  String get debts_deactivate => 'Desactivar';

  @override
  String get debts_activate => 'Activar';

  @override
  String get debts_deactivated => 'Deuda desactivada.';

  @override
  String get debts_activated => 'Deuda activada.';

  @override
  String get debts_filterAll => 'Todas';

  @override
  String get debts_owedToMe => 'Me deben';

  @override
  String get debts_iOwe => 'Debo';

  @override
  String get debts_emptyTitle => 'Aún no tienes deudas registradas';

  @override
  String get debts_emptySubtitle =>
      'Registra lo que te deben o lo que debes para llevar el control.';

  @override
  String get debts_emptyFiltered => 'No hay deudas en esta categoría';

  @override
  String get debts_summaryTitle => 'Resumen de deudas';

  @override
  String debts_summaryCounts(int active, int overdue) {
    String _temp0 = intl.Intl.pluralLogic(
      active,
      locale: localeName,
      other: '$active deudas activas',
      one: '1 deuda activa',
    );
    String _temp1 = intl.Intl.pluralLogic(
      overdue,
      locale: localeName,
      other: '$overdue vencidas',
      one: '1 vencida',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get debts_inactiveChip => 'Inactiva';

  @override
  String get debts_paidChip => 'Pagada';

  @override
  String get debts_overdueChip => 'Vencida';

  @override
  String debts_paidOfTotal(Object paid, Object total) {
    return 'Pagado $paid / $total';
  }

  @override
  String debts_remaining(Object amount) {
    return 'Falta $amount';
  }

  @override
  String debts_dueDate(Object date) {
    return 'Vencimiento: $date';
  }

  @override
  String debts_dueDateWithStatus(Object date, Object status) {
    return 'Vencimiento: $date · $status';
  }

  @override
  String debts_daysRemaining(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Quedan $days días',
      one: 'Queda 1 día',
      zero: 'Vence hoy',
    );
    return '$_temp0';
  }

  @override
  String get home_business => 'Negocio';

  @override
  String home_monthSales(Object count, Object amount) {
    return 'Ventas: $count · $amount';
  }

  @override
  String home_monthPurchases(Object count, Object amount) {
    return 'Compras: $count · $amount';
  }

  @override
  String home_pendingShipments(Object count) {
    return 'Envíos pendientes: $count';
  }

  @override
  String home_productsActive(int count) {
    return '$count productos activos';
  }

  @override
  String home_lowStock(int count) {
    return '$count con bajo stock';
  }

  @override
  String get home_savingsEmptyHint => 'Crea metas para alcanzar tus objetivos';

  @override
  String home_andMore(Object count) {
    return 'y $count más';
  }

  @override
  String get home_debtsHint => 'Registra lo que te deben o lo que debes';

  @override
  String home_activeDebts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count deudas activas',
      one: '1 deuda activa',
    );
    return '$_temp0';
  }

  @override
  String home_overdueDebts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vencidas',
      one: '1 vencida',
    );
    return '$_temp0';
  }

  @override
  String get home_remainingMoney => 'Dinero restante';

  @override
  String home_equivalent(Object amount) {
    return 'Equivalente: $amount';
  }

  @override
  String get home_expectedIncome => 'Ingresos esp.';

  @override
  String get home_pendingFixed => 'Fijos pend.';

  @override
  String get home_spent => 'Gastado';

  @override
  String get home_inAccounts => 'En cuentas';

  @override
  String get home_categoryBudgets => 'Presupuestos por categoría';

  @override
  String home_budgetItem(Object spent, Object budget, Object percent) {
    return '$spent / $budget ($percent%)';
  }

  @override
  String get home_latestTransactions => 'Últimos movimientos';

  @override
  String get home_viewAll => 'Ver todos';

  @override
  String get home_noTransactionsTitle =>
      'Aún no tienes movimientos registrados';

  @override
  String get home_noTransactionsSubtitle =>
      'Toca \"Nuevo gasto\" para agregar el primero.';

  @override
  String get home_lockProfile => 'Bloquear perfil';

  @override
  String get saleDetail_locked =>
      'Debes desbloquear un perfil para ver la venta.';

  @override
  String get saleDetail_notFound => 'La venta seleccionada no existe.';

  @override
  String get saleDetail_loadError => 'No se pudo cargar la venta.';

  @override
  String get saleDetail_deleteError => 'No se pudo borrar la venta.';

  @override
  String get saleDetail_title => 'Detalle de venta';

  @override
  String get saleDetail_bank => 'Banco';

  @override
  String get saleDetail_createShipment => 'Crear envío para esta venta';

  @override
  String get saleDetail_noShipments => 'Sin envíos para esta venta';

  @override
  String get savingsDetail_withdrawalRegistered => 'Retiro registrado.';

  @override
  String get savingsDetail_contributionRegistered => 'Aporte registrado.';

  @override
  String get savingsDetail_deleteMovementTitle => 'Eliminar movimiento';

  @override
  String get savingsDetail_deleteWithdrawalConfirm =>
      '¿Eliminar este retiro de la meta?';

  @override
  String get savingsDetail_deleteContributionConfirm =>
      '¿Eliminar este aporte de la meta?';

  @override
  String get savingsDetail_movementDeleted => 'Movimiento eliminado.';

  @override
  String get savingsDetail_notFound => 'Meta de ahorro no encontrada.';

  @override
  String get savingsDetail_editTooltip => 'Editar meta';

  @override
  String get savingsDetail_deleteAction => 'Borrar meta';

  @override
  String get savingsDetail_contribute => 'Aportar';

  @override
  String get savingsDetail_withdraw => 'Retirar';

  @override
  String get savingsDetail_contributionsTitle => 'Aportes y retiros';

  @override
  String get savingsDetail_loadError =>
      'No se pudieron cargar los movimientos.';

  @override
  String get savingsDetail_tryAgain => 'Intenta de nuevo.';

  @override
  String get savingsDetail_emptyTitle => 'Sin aportes registrados';

  @override
  String get savingsDetail_emptySubtitle =>
      'Registra tu primer aporte para avanzar hacia la meta.';

  @override
  String get savingsDetail_progressTitle => 'Avance de la meta';

  @override
  String get savingsDetail_goalReached => 'Objetivo alcanzado';

  @override
  String savingsDetail_deadlineValue(Object date, Object status) {
    return '$date · $status';
  }

  @override
  String savingsDetail_progressSummary(Object percent, Object status) {
    return '$percent% · $status';
  }

  @override
  String get savingsDetail_account => 'Cuenta';

  @override
  String get savingsDetail_title => 'Meta de ahorro';

  @override
  String get savingsSheet_invalidAmount => 'Ingresa un monto válido.';

  @override
  String get savingsSheet_saveError => 'No se pudo registrar el movimiento.';

  @override
  String get savingsSheet_newWithdrawal => 'Nuevo retiro';

  @override
  String get savingsSheet_newContribution => 'Nuevo aporte';

  @override
  String get savingsSheet_withdrawal => 'Retiro';

  @override
  String get savingsSheet_contribution => 'Aporte';

  @override
  String get savingsSheet_amountWithdraw => 'Monto a retirar';

  @override
  String get savingsSheet_amountContribution => 'Monto del aporte';

  @override
  String get savingsSheet_registerWithdrawal => 'Registrar retiro';

  @override
  String get savingsSheet_registerContribution => 'Registrar aporte';

  @override
  String get settings_desbloqueoBiometricoActivado =>
      'Desbloqueo biométrico activado.';

  @override
  String get settings_desbloqueoBiometricoDesactivado =>
      'Desbloqueo biométrico desactivado.';

  @override
  String get settings_cancelar => 'Cancelar';

  @override
  String get settings_eliminar => 'Eliminar';

  @override
  String get settings_debesDesbloquearUnPerfilParaExportarTusDatos =>
      'Debes desbloquear un perfil para exportar tus datos.';

  @override
  String get settings_copiaDeSeguridadArca => 'Copia de seguridad Arca';

  @override
  String get settings_archivoFinanzasListoParaCompartir =>
      'Archivo .finanzas listo para compartir.';

  @override
  String get settings_noSePudoExportarElArchivoFinanzas =>
      'No se pudo exportar el archivo .finanzas.';

  @override
  String get settings_noSePudoLeerElArchivoSeleccionado =>
      'No se pudo leer el archivo seleccionado.';

  @override
  String get settings_importarFinanzas => 'Importar .finanzas';

  @override
  String get settings_estoFusionaraLosDatosDelArchivoConLosActuales =>
      'Esto fusionará los datos del archivo con los actuales. ';

  @override
  String get settings_lasEntradasMasRecientesDelArchivoSobreescribiran =>
      'Las entradas más recientes del archivo sobreescribirán las tuyas ';

  @override
  String get settings_porUuidContinuar => 'por UUID. ¿Continuar?';

  @override
  String get settings_importar => 'Importar';

  @override
  String get settings_debesDesbloquearUnPerfilParaImportarDatos =>
      'Debes desbloquear un perfil para importar datos.';

  @override
  String get settings_importacionCompletada => 'Importación completada';

  @override
  String get settings_noSePudoImportarElArchivoFinanzas =>
      'No se pudo importar el archivo .finanzas.';

  @override
  String get settings_finanzasEnExcel => 'Finanzas en Excel';

  @override
  String get settings_archivoExcelListoParaCompartir =>
      'Archivo Excel listo para compartir.';

  @override
  String get settings_noSePudoCompartirElArchivoExcel =>
      'No se pudo compartir el archivo Excel.';

  @override
  String get settings_movimientosEnCsv => 'Movimientos en CSV';

  @override
  String get settings_archivoCsvListoParaCompartir =>
      'Archivo CSV listo para compartir.';

  @override
  String get settings_noSePudoCompartirElArchivoCsv =>
      'No se pudo compartir el archivo CSV.';

  @override
  String get settings_creaAlMenosUnaCuentaActivaAntesDeImportarUnCsv =>
      'Crea al menos una cuenta activa antes de importar un CSV.';

  @override
  String get settings_importacionCsvCompletada => 'Importación CSV completada';

  @override
  String get settings_noSePudoImportarElArchivoCsv =>
      'No se pudo importar el archivo CSV.';

  @override
  String get settings_cuentaCreada => 'Cuenta creada.';

  @override
  String get settings_cuentaActualizada => 'Cuenta actualizada.';

  @override
  String get settings_reconciliarCuenta => 'Reconciliar cuenta';

  @override
  String get settings_saldoReal => 'Saldo real';

  @override
  String get settings_ej15000 => 'Ej. 150.00';

  @override
  String get settings_cuentaReconciliada => 'Cuenta reconciliada.';

  @override
  String get settings_ingresaCuantosEurEquivalenA1Usd =>
      'Ingresa cuántos EUR equivalen a 1 USD.';

  @override
  String get settings_unidadesPor1Usd => 'Unidades por 1 USD';

  @override
  String get settings_ej092 => 'Ej. 0.92';

  @override
  String get settings_ej3650 => 'Ej. 36.50';

  @override
  String get settings_guardar => 'Guardar';

  @override
  String get settings_tasasActualizadas => 'Tasas actualizadas.';

  @override
  String get settings_noSePudieronActualizarLasTasas =>
      'No se pudieron actualizar las tasas.';

  @override
  String get settings_losMovimientosHistoricosSeConservaranSinCuentaAs =>
      'Los movimientos históricos se conservarán sin cuenta asociada.';

  @override
  String get settings_cuentaEliminada => 'Cuenta eliminada.';

  @override
  String get settings_categoriaCreada => 'Categoría creada.';

  @override
  String get settings_categoriaActualizada => 'Categoría actualizada.';

  @override
  String get settings_lasSubcategoriasPasaranASerPrincipalesYLosMovimi =>
      'Las subcategorías pasarán a ser principales y los movimientos quedarán sin categoría.';

  @override
  String get settings_categoriaEliminada => 'Categoría eliminada.';

  @override
  String get settings_plantillaCreada => 'Plantilla creada.';

  @override
  String get settings_plantillaActualizada => 'Plantilla actualizada.';

  @override
  String get settings_estaAccionNoEliminaLosMovimientosYaRegistrados =>
      'Esta acción no elimina los movimientos ya registrados.';

  @override
  String get settings_plantillaEliminada => 'Plantilla eliminada.';

  @override
  String get settings_ingresaUnPresupuestoValidoMayorQueCero =>
      'Ingresa un presupuesto válido mayor que cero.';

  @override
  String get settings_alertasInteligentesActivadas =>
      'Alertas inteligentes activadas.';

  @override
  String get settings_alertasInteligentesDesactivadas =>
      'Alertas inteligentes desactivadas.';

  @override
  String get settings_noSeConcedioElPermisoDeNotificacionesActivaloEnL =>
      'No se concedió el permiso de notificaciones. Actívalo en los ajustes del sistema.';

  @override
  String get settings_notificacionesDeVencimientoActivadas =>
      'Notificaciones de vencimiento activadas.';

  @override
  String get settings_notificacionesDeVencimientoDesactivadas =>
      'Notificaciones de vencimiento desactivadas.';

  @override
  String get settings_noSePudoActualizarLaPreferenciaDeNotificaciones =>
      'No se pudo actualizar la preferencia de notificaciones.';

  @override
  String get settings_datosDelNegocio => 'Datos del negocio';

  @override
  String get settings_nombreComercial => 'Nombre comercial';

  @override
  String get settings_datosDelNegocioActualizados =>
      'Datos del negocio actualizados.';

  @override
  String get settings_codigoDeRecuperacion => 'Código de recuperación';

  @override
  String get settings_codigoCopiadoAlPortapapeles =>
      'Código copiado al portapapeles.';

  @override
  String get settings_cerrar => 'Cerrar';

  @override
  String get settings_ajustes => 'Ajustes';

  @override
  String get settings_perfilActivo => 'Perfil activo';

  @override
  String get settings_sesionDesbloqueada => 'Sesión desbloqueada';

  @override
  String get settings_verRecuperacion => 'Ver recuperación';

  @override
  String get settings_bloquearPerfil => 'Bloquear perfil';

  @override
  String get settings_negocio => 'Negocio';

  @override
  String get settings_tipoEmpresa => 'Tipo: Empresa';

  @override
  String get settings_sinNombreComercialNiRifNit =>
      'Sin nombre comercial ni RIF/NIT';

  @override
  String get settings_gestionaLosClientesDeTuNegocio =>
      'Gestiona los clientes de tu negocio';

  @override
  String get settings_registraVentasYConsultaTuHistorial =>
      'Registra ventas y consulta tu historial';

  @override
  String get settings_gestionaLosProveedoresDeTuNegocio =>
      'Gestiona los proveedores de tu negocio';

  @override
  String get settings_registraComprasYConsultaTuHistorial =>
      'Registra compras y consulta tu historial';

  @override
  String get settings_envios => 'Envíos';

  @override
  String get settings_gestionaEnviosYSuEstadoDeEntrega =>
      'Gestiona envíos y su estado de entrega';

  @override
  String get settings_reportesDeNegocio => 'Reportes de negocio';

  @override
  String get settings_utilidadProductosTopMargenesYClientes =>
      'Utilidad, productos top, márgenes y clientes';

  @override
  String get settings_cuentasYBancos => 'Cuentas y bancos';

  @override
  String get settings_agregar => 'Agregar';

  @override
  String get settings_sinCuentasRegistradas => 'Sin cuentas registradas';

  @override
  String get settings_editarCuenta => 'Editar cuenta';

  @override
  String get settings_eliminarCuenta => 'Eliminar cuenta';

  @override
  String get settings_categorias => 'Categorías';

  @override
  String get settings_gastos => 'Gastos';

  @override
  String get settings_ingresos => 'Ingresos';

  @override
  String get settings_sinCategoriasEnEstaSeccion =>
      'Sin categorías en esta sección';

  @override
  String get settings_plantillas => 'Plantillas';

  @override
  String get settings_sinPlantillasGuardadas => 'Sin plantillas guardadas';

  @override
  String get settings_creaPlantillasAquiOAlRegistrarUnMovimiento =>
      'Crea plantillas aquí o al registrar un movimiento.';

  @override
  String get settings_montoLibre => 'Monto libre';

  @override
  String get settings_editarPlantilla => 'Editar plantilla';

  @override
  String get settings_eliminarPlantilla => 'Eliminar plantilla';

  @override
  String get settings_presupuestosMensuales => 'Presupuestos mensuales';

  @override
  String get settings_sinCategoriasDeGasto => 'Sin categorías de gasto';

  @override
  String get settings_alertasYNotificaciones => 'Alertas y notificaciones';

  @override
  String get settings_alertasInteligentes => 'Alertas inteligentes';

  @override
  String get settings_avisosDeAumentoDeGastoYPresupuestosExcedidos =>
      'Avisos de aumento de gasto y presupuestos excedidos';

  @override
  String get settings_notificacionesDeVencimiento =>
      'Notificaciones de vencimiento';

  @override
  String get settings_recordatoriosElDiaProgramadoALas900 =>
      'Recordatorios el día programado a las 9:00';

  @override
  String get settings_desbloqueoBiometrico => 'Desbloqueo biométrico';

  @override
  String get settings_noDisponibleEnEsteDispositivo =>
      'No disponible en este dispositivo';

  @override
  String get settings_usaTuHuellaOFaceIdParaDesbloquear =>
      'Usa tu huella o Face ID para desbloquear';

  @override
  String get settings_desbloqueaTuPerfilConHuellaOFaceId =>
      'Desbloquea tu perfil con huella o Face ID';

  @override
  String get settings_monedaYTasas => 'Moneda y tasas';

  @override
  String get settings_monedaPreferida => 'Moneda preferida';

  @override
  String get settings_bolivarVes => 'Bolívar (VES)';

  @override
  String get settings_euroEur => 'Euro (EUR)';

  @override
  String get settings_tasasDelBcv1UsdTasa => 'Tasas del BCV (1 USD = tasa)';

  @override
  String get settings_actualizarBcv => 'Actualizar BCV';

  @override
  String get settings_datosYSincronizacion => 'Datos y sincronización';

  @override
  String get settings_exportarFinanzas => 'Exportar .finanzas';

  @override
  String get settings_copiaCifradaDeTodasTusCuentasCategoriasYMovimien =>
      'Copia cifrada de todas tus cuentas, categorías y movimientos';

  @override
  String get settings_fusionaLosDatosDelArchivoConLosActualesPorUuid =>
      'Fusiona los datos del archivo con los actuales por UUID';

  @override
  String get settings_enviarPorLan => 'Enviar por LAN';

  @override
  String get settings_transfiereTusDatosAOtroDispositivoEnLaMismaWifi =>
      'Transfiere tus datos a otro dispositivo en la misma WiFi';

  @override
  String get settings_recibirPorLan => 'Recibir por LAN';

  @override
  String get settings_muestraUnCodigoQrParaRecibirDatosDeOtroDispositi =>
      'Muestra un código QR para recibir datos de otro dispositivo';

  @override
  String get settings_exportarExcelXlsx => 'Exportar Excel (.xlsx)';

  @override
  String get settings_movimientosResumenPorBancoPorCategoriaYMensual =>
      'Movimientos, resumen por banco, por categoría y mensual';

  @override
  String get settings_exportarCsv => 'Exportar CSV';

  @override
  String get settings_listaDeMovimientosCompatibleConHojasDeCalculo =>
      'Lista de movimientos compatible con hojas de cálculo';

  @override
  String get settings_importarCsv => 'Importar CSV';

  @override
  String get settings_creaMovimientosDesdeUnCsvEnLaCuentaQueElijas =>
      'Crea movimientos desde un CSV en la cuenta que elijas';

  @override
  String get settings_ahorro => 'Ahorro';

  @override
  String get settings_metasDeAhorro => 'Metas de ahorro';

  @override
  String get settings_ahorraParaTusObjetivosYSigueTuAvance =>
      'Ahorra para tus objetivos y sigue tu avance';

  @override
  String get settings_deudas => 'Deudas';

  @override
  String get settings_deudasYPrestamos => 'Deudas y préstamos';

  @override
  String get settings_controlaLoQueTeDebenYLoQueDebes =>
      'Controla lo que te deben y lo que debes';

  @override
  String get settings_seleccionaLaCuentaDondeSeCrearanLosMovimientosDe =>
      'Selecciona la cuenta donde se crearán los movimientos del CSV. ';

  @override
  String get settings_laMonedaDelArchivoSeIgnoraYSeUsaLaDeLaCuenta =>
      'La moneda del archivo se ignora y se usa la de la cuenta.';

  @override
  String get settings_cuentaDestino => 'Cuenta destino';

  @override
  String get settings_manual => 'Manual';

  @override
  String get settings_sinTasaConfigurada => 'Sin tasa configurada';

  @override
  String get settings_agregarSubcategoria => 'Agregar subcategoría';

  @override
  String get settings_editarCategoria => 'Editar categoría';

  @override
  String get settings_eliminarCategoria => 'Eliminar categoría';

  @override
  String get settings_guardarPresupuesto => 'Guardar presupuesto';

  @override
  String get settings_quitarPresupuesto => 'Quitar presupuesto';

  @override
  String get settings_nuevaCuenta => 'Nueva cuenta';

  @override
  String get settings_nombre => 'Nombre';

  @override
  String get settings_ejEfectivoBanescoMercantil =>
      'Ej. Efectivo, Banesco, Mercantil';

  @override
  String get settings_ingresaUnNombre => 'Ingresa un nombre.';

  @override
  String get settings_moneda => 'Moneda';

  @override
  String get settings_vesBs => 'VES (Bs.)';

  @override
  String get settings_eur => 'EUR (€)';

  @override
  String get settings_saldoInicial => 'Saldo inicial';

  @override
  String get settings_cuentaActiva => 'Cuenta activa';

  @override
  String get settings_nuevaSubcategoria => 'Nueva subcategoría';

  @override
  String get settings_nuevaCategoria => 'Nueva categoría';

  @override
  String get settings_ejRestaurantes => 'Ej. Restaurantes';

  @override
  String get settings_categoriaPadreOpcional => 'Categoría padre (opcional)';

  @override
  String get settings_ningunaCategoriaPrincipal =>
      'Ninguna (categoría principal)';

  @override
  String get settings_presupuestoMensualOpcional =>
      'Presupuesto mensual (opcional)';

  @override
  String get settings_ej20000 => 'Ej. 200.00';

  @override
  String get settings_ingresaUnMontoValidoMayorACero =>
      'Ingresa un monto válido mayor a cero.';

  @override
  String get settings_icono => 'Ícono';

  @override
  String get settings_nuevaPlantilla => 'Nueva plantilla';

  @override
  String get settings_nombreDeLaPlantilla => 'Nombre de la plantilla';

  @override
  String get settings_ejCafePasaje => 'Ej. Café, Pasaje';

  @override
  String get settings_montoSugeridoOpcional => 'Monto sugerido (opcional)';

  @override
  String get settings_ej350 => 'Ej. 3.50';

  @override
  String get settings_cuentaOpcional => 'Cuenta (opcional)';

  @override
  String get settings_sinCuentaFija => 'Sin cuenta fija';

  @override
  String get settings_categoriaOpcional => 'Categoría (opcional)';

  @override
  String get settings_sinCategoria => 'Sin categoría';

  @override
  String get settings_descripcionPrellenadaOpcional =>
      'Descripción prellenada (opcional)';

  @override
  String get settings_notaOpcional => 'Nota (opcional)';

  @override
  String get settings_gastoHormiga => 'Gasto hormiga';

  @override
  String get settings_importMergeConfirm =>
      'Esto fusionará los datos del archivo con los actuales. Las entradas más recientes del archivo sobreescribirán las tuyas por UUID. ¿Continuar?';

  @override
  String settings_importSummary(
    Object inserted,
    Object updated,
    Object skipped,
  ) {
    return '$inserted nuevas, $updated actualizadas, $skipped saltadas.';
  }

  @override
  String settings_importWarnings(Object summary, Object errors) {
    return '$summary\n\nAvisos:\n$errors';
  }

  @override
  String settings_exportedAt(Object path) {
    return 'Copia exportada en: $path';
  }

  @override
  String settings_backupShareText(Object fileName) {
    return 'Copia cifrada de Arca ($fileName)';
  }

  @override
  String settings_excelShareText(Object fileName) {
    return 'Exportación Excel de Arca ($fileName)';
  }

  @override
  String settings_csvShareText(Object fileName) {
    return 'Exportación CSV de Arca ($fileName)';
  }

  @override
  String settings_reconcileMessage(Object name, Object amount) {
    return '$name: saldo calculado $amount';
  }

  @override
  String settings_manualRateTitle(Object currency) {
    return 'Tasa manual $currency';
  }

  @override
  String settings_manualRatePrompt(Object currency) {
    return 'Ingresa cuántos $currency equivalen a 1 USD.';
  }

  @override
  String settings_manualRateSaved(Object currency) {
    return 'Tasa manual de $currency guardada.';
  }

  @override
  String settings_preferredCurrencyChanged(Object currency) {
    return 'Moneda preferida: $currency.';
  }

  @override
  String settings_deleteBankTitle(Object name) {
    return 'Eliminar cuenta \"$name\"';
  }

  @override
  String settings_deleteCategoryTitle(Object name) {
    return 'Eliminar \"$name\"';
  }

  @override
  String settings_deleteTemplateTitle(Object name) {
    return 'Eliminar plantilla \"$name\"';
  }

  @override
  String settings_budgetRemoved(Object name) {
    return 'Presupuesto eliminado de $name.';
  }

  @override
  String settings_budgetUpdated(Object name) {
    return 'Presupuesto actualizado para $name.';
  }

  @override
  String settings_taxIdValue(Object value) {
    return 'RIF/NIT: $value';
  }

  @override
  String settings_bankBalance(Object amount) {
    return 'Saldo: $amount';
  }

  @override
  String settings_conciliada(Object date) {
    return 'Conciliada: $date';
  }

  @override
  String settings_templateUsage(Object amount, Object count) {
    return '$amount · Usos: $count';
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
    return 'Actualizado: $date';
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
    return 'Editar tasa manual de $currency';
  }

  @override
  String settings_categoryBudgetValue(Object amount) {
    return 'Presupuesto: $amount';
  }

  @override
  String settings_budgetDialogTitle(Object name) {
    return 'Presupuesto: $name';
  }

  @override
  String get settings_csvBankPickerMessage =>
      'Selecciona la cuenta donde se crearán los movimientos del CSV. La moneda del archivo se ignora y se usa la de la cuenta.';

  @override
  String get settings_reconciliar => 'Reconciliar';

  @override
  String get settings_aceptar => 'Aceptar';

  @override
  String get settings_avisos => 'Avisos:';

  @override
  String get settings_inactiva => 'Inactiva';

  @override
  String get settings_seguridad => 'Seguridad';

  @override
  String get settings_programados => 'Programados';

  @override
  String get settings_copiar => 'Copiar';

  @override
  String get settings_definir => 'Definir';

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
  String get shipmentDetail_pickUp => 'Recoger';

  @override
  String get shipmentDetail_locked =>
      'Debes desbloquear un perfil para ver el envío.';

  @override
  String get shipmentDetail_notFound => 'El envío seleccionado no existe.';

  @override
  String get shipmentDetail_loadError => 'No se pudo cargar el envío.';

  @override
  String shipmentDetail_changeStatus(Object status, Object action) {
    return 'Cambiar estado a $status ($action)';
  }

  @override
  String get shipmentDetail_deleteConfirm => '¿Borrar este envío?';

  @override
  String get shipmentDetail_deleteError => 'No se pudo borrar el envío.';

  @override
  String get shipmentDetail_title => 'Detalle de envío';

  @override
  String get shipmentDetail_recipient => 'Destinatario';

  @override
  String get shipmentDetail_dates => 'Fechas';

  @override
  String get shipmentDetail_created => 'Creado';

  @override
  String get shipmentDetail_shipped => 'Enviado';

  @override
  String get shipmentDetail_estimated => 'Estimado';

  @override
  String get shipmentDetail_cost => 'Costo';

  @override
  String get shipmentDetail_markPending => 'Marcar pendiente';

  @override
  String get shipmentDetail_markPaid => 'Marcar pagado';

  @override
  String get shipmentDetail_viewSale => 'Ver venta';

  @override
  String get shipmentDetail_history => 'Historial';

  @override
  String get shipmentDetail_noTracking => 'Sin número de seguimiento';

  @override
  String shipmentDetail_tracking(Object number) {
    return 'Tracking: $number';
  }

  @override
  String get shipmentDetail_addNoteTitle => 'Agregar nota (opcional)';

  @override
  String get stock_selectProduct => 'Selecciona un producto.';

  @override
  String get stock_adjustNotZero => 'El ajuste no puede ser cero.';

  @override
  String get stock_qtyPositiveError => 'La cantidad debe ser mayor que cero.';

  @override
  String get stock_invalidUnitCost => 'El costo unitario no es válido.';

  @override
  String get stock_movementRegistered => 'Movimiento de inventario registrado.';

  @override
  String get stock_movementSaveError => 'No se pudo registrar el movimiento.';

  @override
  String get stock_adjustQtyLabel => 'Cantidad del ajuste (- o +)';

  @override
  String get stock_title => 'Movimiento de stock';

  @override
  String get stock_adjust => 'Ajuste';

  @override
  String get stock_enterNonZeroQty => 'Ingresa una cantidad distinta de cero.';

  @override
  String get stock_enterPositiveQty => 'Ingresa una cantidad mayor que cero.';

  @override
  String get sales_deleteAction => 'Borrar';

  @override
  String get settings_reconciliacionSinAjuste =>
      'Cuenta reconciliada sin ajustes.';

  @override
  String settings_reconciliacionConAjuste(Object amount) {
    return 'Cuenta reconciliada. Ajuste registrado: $amount';
  }

  @override
  String get settings_csvSinFilas => 'El CSV no contiene filas para importar.';

  @override
  String settings_importarCsvConfirmacion(Object count, Object bank) {
    return 'Se importarán $count filas al banco $bank. Cada importación crea movimientos nuevos (no idempotente). ¿Continuar?';
  }

  @override
  String get home_sinTasa => 'Sin tasa';

  @override
  String get home_sinTasaTooltip =>
      'No hay tasa de cambio configurada para esta moneda.';

  @override
  String get common_add => 'Agregar';

  @override
  String get common_edit => 'Editar';

  @override
  String get common_delete => 'Eliminar';

  @override
  String get common_close => 'Cerrar';

  @override
  String get common_back => 'Volver';

  @override
  String get common_more => 'Más opciones';

  @override
  String get common_share => 'Compartir';

  @override
  String get common_copy => 'Copiar';

  @override
  String get common_refresh => 'Actualizar';

  @override
  String get common_search => 'Buscar';

  @override
  String get common_clear => 'Limpiar';

  @override
  String get common_save => 'Guardar';

  @override
  String get common_cancel => 'Cancelar';

  @override
  String get a11y_edit_transaction => 'Editar movimiento';

  @override
  String get a11y_delete_transaction => 'Eliminar movimiento';

  @override
  String get a11y_duplicate_transaction => 'Duplicar movimiento';

  @override
  String get a11y_open_bank_detail => 'Abrir detalle de la cuenta';

  @override
  String a11y_chart_label(String title, String summary) {
    return 'Gráfico: $title. $summary';
  }

  @override
  String get a11y_view_data => 'Ver datos';

  @override
  String get a11y_data_table => 'Datos del gráfico';

  @override
  String get a11y_menu => 'Menú';

  @override
  String get a11y_close_dialog => 'Cerrar diálogo';

  @override
  String get a11y_scroll_to_top => 'Ir arriba';

  @override
  String get a11y_show_pin => 'Mostrar PIN';

  @override
  String get a11y_hide_pin => 'Ocultar PIN';

  @override
  String get a11y_color_option => 'Seleccionar color';

  @override
  String a11y_open_debt(String name) {
    return 'Abrir deuda con $name';
  }

  @override
  String a11y_open_savings_goal(String name) {
    return 'Abrir meta de ahorro $name';
  }

  @override
  String get a11y_select_date => 'Seleccionar fecha';
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// Nombre de la aplicación.
  ///
  /// In es, this message translates to:
  /// **'Finanzas'**
  String get appTitle;

  /// No description provided for @commonSave.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get commonSave;

  /// No description provided for @commonCancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get commonCancel;

  /// No description provided for @commonDelete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get commonDelete;

  /// No description provided for @commonEdit.
  ///
  /// In es, this message translates to:
  /// **'Editar'**
  String get commonEdit;

  /// No description provided for @commonClose.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get commonClose;

  /// No description provided for @commonSearch.
  ///
  /// In es, this message translates to:
  /// **'Buscar'**
  String get commonSearch;

  /// No description provided for @commonClearSearch.
  ///
  /// In es, this message translates to:
  /// **'Limpiar búsqueda'**
  String get commonClearSearch;

  /// No description provided for @commonAdd.
  ///
  /// In es, this message translates to:
  /// **'Agregar'**
  String get commonAdd;

  /// No description provided for @commonConfirm.
  ///
  /// In es, this message translates to:
  /// **'Confirmar'**
  String get commonConfirm;

  /// No description provided for @commonRetry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get commonRetry;

  /// No description provided for @commonLoading.
  ///
  /// In es, this message translates to:
  /// **'Cargando...'**
  String get commonLoading;

  /// No description provided for @commonSaving.
  ///
  /// In es, this message translates to:
  /// **'Guardando...'**
  String get commonSaving;

  /// No description provided for @commonYes.
  ///
  /// In es, this message translates to:
  /// **'Sí'**
  String get commonYes;

  /// No description provided for @commonNo.
  ///
  /// In es, this message translates to:
  /// **'No'**
  String get commonNo;

  /// No description provided for @commonOk.
  ///
  /// In es, this message translates to:
  /// **'Aceptar'**
  String get commonOk;

  /// No description provided for @commonBack.
  ///
  /// In es, this message translates to:
  /// **'Volver'**
  String get commonBack;

  /// No description provided for @commonNext.
  ///
  /// In es, this message translates to:
  /// **'Siguiente'**
  String get commonNext;

  /// No description provided for @commonContinue.
  ///
  /// In es, this message translates to:
  /// **'Continuar'**
  String get commonContinue;

  /// No description provided for @commonOptional.
  ///
  /// In es, this message translates to:
  /// **'Opcional'**
  String get commonOptional;

  /// No description provided for @commonActions.
  ///
  /// In es, this message translates to:
  /// **'Acciones'**
  String get commonActions;

  /// No description provided for @commonStatus.
  ///
  /// In es, this message translates to:
  /// **'Estado'**
  String get commonStatus;

  /// No description provided for @commonDate.
  ///
  /// In es, this message translates to:
  /// **'Fecha'**
  String get commonDate;

  /// No description provided for @commonAmount.
  ///
  /// In es, this message translates to:
  /// **'Monto'**
  String get commonAmount;

  /// No description provided for @commonNotes.
  ///
  /// In es, this message translates to:
  /// **'Notas'**
  String get commonNotes;

  /// No description provided for @commonDescription.
  ///
  /// In es, this message translates to:
  /// **'Descripción'**
  String get commonDescription;

  /// No description provided for @commonName.
  ///
  /// In es, this message translates to:
  /// **'Nombre'**
  String get commonName;

  /// No description provided for @commonTotal.
  ///
  /// In es, this message translates to:
  /// **'Total'**
  String get commonTotal;

  /// No description provided for @commonError.
  ///
  /// In es, this message translates to:
  /// **'Error'**
  String get commonError;

  /// No description provided for @commonNoResults.
  ///
  /// In es, this message translates to:
  /// **'Sin resultados'**
  String get commonNoResults;

  /// No description provided for @commonSelectDate.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar fecha'**
  String get commonSelectDate;

  /// No description provided for @commonChange.
  ///
  /// In es, this message translates to:
  /// **'Cambiar'**
  String get commonChange;

  /// No description provided for @commonRemove.
  ///
  /// In es, this message translates to:
  /// **'Quitar'**
  String get commonRemove;

  /// No description provided for @charts_title.
  ///
  /// In es, this message translates to:
  /// **'Gráficas'**
  String get charts_title;

  /// No description provided for @charts_shareTooltip.
  ///
  /// In es, this message translates to:
  /// **'Compartir resumen en Excel'**
  String get charts_shareTooltip;

  /// No description provided for @charts_refreshTooltip.
  ///
  /// In es, this message translates to:
  /// **'Actualizar'**
  String get charts_refreshTooltip;

  /// No description provided for @charts_shareSubject.
  ///
  /// In es, this message translates to:
  /// **'Resumen financiero'**
  String get charts_shareSubject;

  /// No description provided for @charts_shareText.
  ///
  /// In es, this message translates to:
  /// **'Resumen de finanzas en Excel ({fileName})'**
  String charts_shareText(String fileName);

  /// No description provided for @charts_shareError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo compartir el resumen en Excel.'**
  String get charts_shareError;

  /// No description provided for @charts_sectionThisMonth.
  ///
  /// In es, this message translates to:
  /// **'Este mes'**
  String get charts_sectionThisMonth;

  /// No description provided for @charts_sectionLastSixMonths.
  ///
  /// In es, this message translates to:
  /// **'Últimos 6 meses'**
  String get charts_sectionLastSixMonths;

  /// No description provided for @charts_expensesByCategory.
  ///
  /// In es, this message translates to:
  /// **'Gastos por categoría'**
  String get charts_expensesByCategory;

  /// No description provided for @charts_fixedVariableAnt.
  ///
  /// In es, this message translates to:
  /// **'Fijos, variables y hormiga'**
  String get charts_fixedVariableAnt;

  /// No description provided for @charts_antExpensesByCategory.
  ///
  /// In es, this message translates to:
  /// **'Gastos hormiga por categoría'**
  String get charts_antExpensesByCategory;

  /// No description provided for @charts_incomeVsExpenses.
  ///
  /// In es, this message translates to:
  /// **'Ingresos vs. gastos'**
  String get charts_incomeVsExpenses;

  /// No description provided for @charts_monthlyBalance.
  ///
  /// In es, this message translates to:
  /// **'Balance mensual'**
  String get charts_monthlyBalance;

  /// No description provided for @charts_projectionSummary.
  ///
  /// In es, this message translates to:
  /// **'Vas gastando {spent}. Proyección fin de mes: {projected}'**
  String charts_projectionSummary(String spent, String projected);

  /// No description provided for @charts_noMovementsLastSixMonths.
  ///
  /// In es, this message translates to:
  /// **'Sin movimientos en los últimos 6 meses'**
  String get charts_noMovementsLastSixMonths;

  /// No description provided for @charts_noExpensesThisMonth.
  ///
  /// In es, this message translates to:
  /// **'Sin gastos este mes'**
  String get charts_noExpensesThisMonth;

  /// No description provided for @charts_noAntExpensesThisMonth.
  ///
  /// In es, this message translates to:
  /// **'Sin gastos hormiga este mes'**
  String get charts_noAntExpensesThisMonth;

  /// No description provided for @charts_surplus.
  ///
  /// In es, this message translates to:
  /// **'Superávit'**
  String get charts_surplus;

  /// No description provided for @charts_deficit.
  ///
  /// In es, this message translates to:
  /// **'Déficit'**
  String get charts_deficit;

  /// No description provided for @charts_income.
  ///
  /// In es, this message translates to:
  /// **'Ingresos'**
  String get charts_income;

  /// No description provided for @charts_expenses.
  ///
  /// In es, this message translates to:
  /// **'Gastos'**
  String get charts_expenses;

  /// No description provided for @charts_fixed.
  ///
  /// In es, this message translates to:
  /// **'Fijos'**
  String get charts_fixed;

  /// No description provided for @charts_variable.
  ///
  /// In es, this message translates to:
  /// **'Variables'**
  String get charts_variable;

  /// No description provided for @charts_ant.
  ///
  /// In es, this message translates to:
  /// **'Hormiga'**
  String get charts_ant;

  /// No description provided for @charts_netTooltip.
  ///
  /// In es, this message translates to:
  /// **'{month}\nNeto: {amount}'**
  String charts_netTooltip(String month, String amount);

  /// No description provided for @charts_incomeTooltip.
  ///
  /// In es, this message translates to:
  /// **'{month}\nIngresos: {amount}'**
  String charts_incomeTooltip(String month, String amount);

  /// No description provided for @charts_expenseTooltip.
  ///
  /// In es, this message translates to:
  /// **'{month}\nGastos: {amount}'**
  String charts_expenseTooltip(String month, String amount);

  /// No description provided for @charts_barTooltip.
  ///
  /// In es, this message translates to:
  /// **'{label}: {amount} ({percent}% del total)'**
  String charts_barTooltip(String label, String amount, int percent);

  /// No description provided for @charts_noPreviousMonthData.
  ///
  /// In es, this message translates to:
  /// **'Sin datos del mes pasado'**
  String get charts_noPreviousMonthData;

  /// No description provided for @charts_comparisonIncrease.
  ///
  /// In es, this message translates to:
  /// **'▲ +{percent}% vs mes pasado'**
  String charts_comparisonIncrease(int percent);

  /// No description provided for @charts_comparisonDecrease.
  ///
  /// In es, this message translates to:
  /// **'▼ {percent}% vs mes pasado'**
  String charts_comparisonDecrease(int percent);

  /// No description provided for @charts_comparisonEqual.
  ///
  /// In es, this message translates to:
  /// **'= igual que mes pasado'**
  String get charts_comparisonEqual;

  /// No description provided for @charts_others.
  ///
  /// In es, this message translates to:
  /// **'Otras'**
  String get charts_others;

  /// No description provided for @lan_sendTitle.
  ///
  /// In es, this message translates to:
  /// **'Enviar por LAN'**
  String get lan_sendTitle;

  /// No description provided for @lan_receiveTitle.
  ///
  /// In es, this message translates to:
  /// **'Recibir por LAN'**
  String get lan_receiveTitle;

  /// No description provided for @lan_sendIntro.
  ///
  /// In es, this message translates to:
  /// **'Abre \"Recibir por LAN\" en el otro dispositivo y escanea su código QR, o escribe sus datos manualmente.'**
  String get lan_sendIntro;

  /// No description provided for @lan_scanQr.
  ///
  /// In es, this message translates to:
  /// **'Escanear QR'**
  String get lan_scanQr;

  /// No description provided for @lan_connectionDetails.
  ///
  /// In es, this message translates to:
  /// **'Datos de conexión'**
  String get lan_connectionDetails;

  /// No description provided for @lan_ipAddress.
  ///
  /// In es, this message translates to:
  /// **'Dirección IP'**
  String get lan_ipAddress;

  /// No description provided for @lan_port.
  ///
  /// In es, this message translates to:
  /// **'Puerto'**
  String get lan_port;

  /// No description provided for @lan_code.
  ///
  /// In es, this message translates to:
  /// **'Código'**
  String get lan_code;

  /// No description provided for @lan_sending.
  ///
  /// In es, this message translates to:
  /// **'Enviando...'**
  String get lan_sending;

  /// No description provided for @lan_sendButton.
  ///
  /// In es, this message translates to:
  /// **'Enviar'**
  String get lan_sendButton;

  /// No description provided for @lan_sendComplete.
  ///
  /// In es, this message translates to:
  /// **'Envío completado'**
  String get lan_sendComplete;

  /// No description provided for @lan_importSummary.
  ///
  /// In es, this message translates to:
  /// **'{inserted} nuevas, {updated} actualizadas, {skipped} saltadas.'**
  String lan_importSummary(int inserted, int updated, int skipped);

  /// No description provided for @lan_qrRead.
  ///
  /// In es, this message translates to:
  /// **'Código QR leído. Revisa los datos y pulsa Enviar.'**
  String get lan_qrRead;

  /// No description provided for @lan_invalidQr.
  ///
  /// In es, this message translates to:
  /// **'QR inválido'**
  String get lan_invalidQr;

  /// No description provided for @lan_cameraUnavailable.
  ///
  /// In es, this message translates to:
  /// **'No se pudo usar la cámara. Puedes escribir los datos manualmente.'**
  String get lan_cameraUnavailable;

  /// No description provided for @lan_pointCamera.
  ///
  /// In es, this message translates to:
  /// **'Apunta la cámara al código QR del receptor'**
  String get lan_pointCamera;

  /// No description provided for @lan_receiveComplete.
  ///
  /// In es, this message translates to:
  /// **'Recepción completada'**
  String get lan_receiveComplete;

  /// No description provided for @lan_warnings.
  ///
  /// In es, this message translates to:
  /// **'Avisos'**
  String get lan_warnings;

  /// No description provided for @lan_done.
  ///
  /// In es, this message translates to:
  /// **'Listo'**
  String get lan_done;

  /// No description provided for @lan_startingServer.
  ///
  /// In es, this message translates to:
  /// **'Iniciando recepción...'**
  String get lan_startingServer;

  /// No description provided for @lan_scanThisCode.
  ///
  /// In es, this message translates to:
  /// **'Escanea este código desde el otro dispositivo'**
  String get lan_scanThisCode;

  /// No description provided for @lan_ipPort.
  ///
  /// In es, this message translates to:
  /// **'IP: {host} · Puerto: {port}'**
  String lan_ipPort(String host, int port);

  /// No description provided for @lan_codeValue.
  ///
  /// In es, this message translates to:
  /// **'Código: {token}'**
  String lan_codeValue(String token);

  /// No description provided for @lan_orEnterManually.
  ///
  /// In es, this message translates to:
  /// **'También puedes escribir estos datos manualmente en el otro dispositivo.'**
  String get lan_orEnterManually;

  /// No description provided for @lan_receivingData.
  ///
  /// In es, this message translates to:
  /// **'Recibiendo datos y fusionándolos...'**
  String get lan_receivingData;

  /// No description provided for @lan_waitingConnection.
  ///
  /// In es, this message translates to:
  /// **'Esperando conexión...'**
  String get lan_waitingConnection;

  /// No description provided for @reports_title.
  ///
  /// In es, this message translates to:
  /// **'Reportes de negocio'**
  String get reports_title;

  /// No description provided for @reports_from.
  ///
  /// In es, this message translates to:
  /// **'Desde: {date}'**
  String reports_from(String date);

  /// No description provided for @reports_to.
  ///
  /// In es, this message translates to:
  /// **'Hasta: {date}'**
  String reports_to(String date);

  /// No description provided for @reports_monthlyProfit.
  ///
  /// In es, this message translates to:
  /// **'Utilidad mensual'**
  String get reports_monthlyProfit;

  /// No description provided for @reports_monthlyProfitSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Basado en compras y ventas del mes'**
  String get reports_monthlyProfitSubtitle;

  /// No description provided for @reports_topProductsByRevenue.
  ///
  /// In es, this message translates to:
  /// **'Top productos por ingreso'**
  String get reports_topProductsByRevenue;

  /// No description provided for @reports_units.
  ///
  /// In es, this message translates to:
  /// **'{quantity} uds'**
  String reports_units(int quantity);

  /// No description provided for @reports_topProductsByQuantity.
  ///
  /// In es, this message translates to:
  /// **'Top productos por cantidad'**
  String get reports_topProductsByQuantity;

  /// No description provided for @reports_marginByProduct.
  ///
  /// In es, this message translates to:
  /// **'Margen por producto'**
  String get reports_marginByProduct;

  /// No description provided for @reports_topCustomers.
  ///
  /// In es, this message translates to:
  /// **'Clientes top'**
  String get reports_topCustomers;

  /// No description provided for @reports_slowMovers.
  ///
  /// In es, this message translates to:
  /// **'Productos sin movimiento'**
  String get reports_slowMovers;

  /// No description provided for @reports_slowMoversSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Sin ventas en 30 días'**
  String get reports_slowMoversSubtitle;

  /// No description provided for @reports_noData.
  ///
  /// In es, this message translates to:
  /// **'Sin datos'**
  String get reports_noData;

  /// No description provided for @reports_sales.
  ///
  /// In es, this message translates to:
  /// **'Ventas'**
  String get reports_sales;

  /// No description provided for @reports_purchases.
  ///
  /// In es, this message translates to:
  /// **'Compras'**
  String get reports_purchases;

  /// No description provided for @reports_profit.
  ///
  /// In es, this message translates to:
  /// **'Ganancia'**
  String get reports_profit;

  /// No description provided for @reports_monthSummary.
  ///
  /// In es, this message translates to:
  /// **'Ventas: {sales} · Compras: {purchases} · Ganancia: {profit}'**
  String reports_monthSummary(String sales, String purchases, String profit);

  /// No description provided for @reports_priceCost.
  ///
  /// In es, this message translates to:
  /// **'Precio: {price} · Costo: {cost}'**
  String reports_priceCost(String price, String cost);

  /// No description provided for @reports_soldEstimatedMargin.
  ///
  /// In es, this message translates to:
  /// **'vendidos {quantity} · margen estimado {margin}'**
  String reports_soldEstimatedMargin(int quantity, String margin);

  /// No description provided for @reports_customerStats.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{0 órdenes} =1{1 orden} other{{count} órdenes}} · {revenue}'**
  String reports_customerStats(int count, String revenue);

  /// No description provided for @reports_stockNoSales.
  ///
  /// In es, this message translates to:
  /// **'Stock: {stock} {unit} · sin ventas en 30 días'**
  String reports_stockNoSales(int stock, String unit);

  /// No description provided for @profile_unlockTitle.
  ///
  /// In es, this message translates to:
  /// **'Desbloquear \"{name}\"'**
  String profile_unlockTitle(String name);

  /// No description provided for @profile_lockoutMessage.
  ///
  /// In es, this message translates to:
  /// **'Perfil bloqueado temporalmente. Espera {seconds} s o usa tu código de recuperación.'**
  String profile_lockoutMessage(int seconds);

  /// No description provided for @profile_recoveryCodeLabel.
  ///
  /// In es, this message translates to:
  /// **'Código de recuperación'**
  String get profile_recoveryCodeLabel;

  /// No description provided for @profile_pinLabel4Or6.
  ///
  /// In es, this message translates to:
  /// **'PIN (4 o 6 dígitos)'**
  String get profile_pinLabel4Or6;

  /// No description provided for @profile_useBiometric.
  ///
  /// In es, this message translates to:
  /// **'Usar biometría'**
  String get profile_useBiometric;

  /// No description provided for @profile_backToPin.
  ///
  /// In es, this message translates to:
  /// **'Volver al PIN'**
  String get profile_backToPin;

  /// No description provided for @profile_useRecoveryCode.
  ///
  /// In es, this message translates to:
  /// **'Usar código de recuperación'**
  String get profile_useRecoveryCode;

  /// No description provided for @profile_unlockButton.
  ///
  /// In es, this message translates to:
  /// **'Desbloquear'**
  String get profile_unlockButton;

  /// No description provided for @profile_unlockFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo desbloquear el perfil. Inténtalo de nuevo.'**
  String get profile_unlockFailed;

  /// No description provided for @profile_unlockBiometricFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo desbloquear con biometría.'**
  String get profile_unlockBiometricFailed;

  /// No description provided for @profile_pickerTitle.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un perfil'**
  String get profile_pickerTitle;

  /// No description provided for @profile_lockedWait.
  ///
  /// In es, this message translates to:
  /// **'Bloqueado · espera {countdown}'**
  String profile_lockedWait(String countdown);

  /// No description provided for @profile_lastUsed.
  ///
  /// In es, this message translates to:
  /// **'Último uso: {date}'**
  String profile_lastUsed(String date);

  /// No description provided for @profile_noRecentUse.
  ///
  /// In es, this message translates to:
  /// **'Sin uso reciente'**
  String get profile_noRecentUse;

  /// No description provided for @profile_maxProfilesReached.
  ///
  /// In es, this message translates to:
  /// **'Límite de {count} perfiles alcanzado.'**
  String profile_maxProfilesReached(int count);

  /// No description provided for @profile_newProfile.
  ///
  /// In es, this message translates to:
  /// **'Nuevo perfil'**
  String get profile_newProfile;

  /// No description provided for @profile_createFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo crear el perfil. Inténtalo de nuevo.'**
  String get profile_createFailed;

  /// No description provided for @profile_recoveryCodeCopied.
  ///
  /// In es, this message translates to:
  /// **'Código de recuperación copiado al portapapeles.'**
  String get profile_recoveryCodeCopied;

  /// No description provided for @profile_setupSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Configura un nombre y un PIN para proteger tus datos financieros.'**
  String get profile_setupSubtitle;

  /// No description provided for @profile_profileType.
  ///
  /// In es, this message translates to:
  /// **'Tipo de perfil'**
  String get profile_profileType;

  /// No description provided for @profile_typePersonal.
  ///
  /// In es, this message translates to:
  /// **'Personal'**
  String get profile_typePersonal;

  /// No description provided for @profile_typeBusiness.
  ///
  /// In es, this message translates to:
  /// **'Empresa'**
  String get profile_typeBusiness;

  /// No description provided for @profile_businessName.
  ///
  /// In es, this message translates to:
  /// **'Nombre comercial'**
  String get profile_businessName;

  /// No description provided for @profile_businessFeatures.
  ///
  /// In es, this message translates to:
  /// **'Podrás gestionar productos, stock, ventas y compras'**
  String get profile_businessFeatures;

  /// No description provided for @profile_profileNameLabel.
  ///
  /// In es, this message translates to:
  /// **'Nombre del perfil'**
  String get profile_profileNameLabel;

  /// No description provided for @profile_profileNameHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. Personal'**
  String get profile_profileNameHint;

  /// No description provided for @profile_nameRequired.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un nombre para el perfil.'**
  String get profile_nameRequired;

  /// No description provided for @profile_nameTooLong.
  ///
  /// In es, this message translates to:
  /// **'Máximo 40 caracteres.'**
  String get profile_nameTooLong;

  /// No description provided for @profile_pinLengthLabel.
  ///
  /// In es, this message translates to:
  /// **'Longitud del PIN'**
  String get profile_pinLengthLabel;

  /// No description provided for @profile_pinDigits.
  ///
  /// In es, this message translates to:
  /// **'{count} dígitos'**
  String profile_pinDigits(int count);

  /// No description provided for @profile_pinFieldLabel.
  ///
  /// In es, this message translates to:
  /// **'PIN ({count} dígitos)'**
  String profile_pinFieldLabel(int count);

  /// No description provided for @profile_pinLengthError.
  ///
  /// In es, this message translates to:
  /// **'El PIN debe tener {count} dígitos.'**
  String profile_pinLengthError(int count);

  /// No description provided for @profile_confirmPin.
  ///
  /// In es, this message translates to:
  /// **'Confirmar PIN'**
  String get profile_confirmPin;

  /// No description provided for @profile_pinMismatch.
  ///
  /// In es, this message translates to:
  /// **'Los PIN no coinciden.'**
  String get profile_pinMismatch;

  /// No description provided for @profile_creatingProfile.
  ///
  /// In es, this message translates to:
  /// **'Creando perfil...'**
  String get profile_creatingProfile;

  /// No description provided for @profile_createProfileButton.
  ///
  /// In es, this message translates to:
  /// **'Crear perfil'**
  String get profile_createProfileButton;

  /// No description provided for @profile_saveRecoveryCodeTitle.
  ///
  /// In es, this message translates to:
  /// **'Guarda tu código de recuperación'**
  String get profile_saveRecoveryCodeTitle;

  /// No description provided for @profile_recoveryCodeWarning.
  ///
  /// In es, this message translates to:
  /// **'Este código se muestra una sola vez al crear el perfil. Si olvidas tu PIN, será la única forma de recuperar tus datos.'**
  String get profile_recoveryCodeWarning;

  /// No description provided for @profile_copyButton.
  ///
  /// In es, this message translates to:
  /// **'Copiar'**
  String get profile_copyButton;

  /// No description provided for @profile_recoveryCodeConfirmed.
  ///
  /// In es, this message translates to:
  /// **'Lo copié y lo guardé en un lugar seguro'**
  String get profile_recoveryCodeConfirmed;

  /// No description provided for @profile_welcomeTitle.
  ///
  /// In es, this message translates to:
  /// **'Bienvenido a Arca'**
  String get profile_welcomeTitle;

  /// No description provided for @profile_firstProfileSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Crea tu primer perfil para proteger tus finanzas en este dispositivo.'**
  String get profile_firstProfileSubtitle;

  /// No description provided for @txTitle.
  ///
  /// In es, this message translates to:
  /// **'Movimientos'**
  String get txTitle;

  /// No description provided for @txLoadMore.
  ///
  /// In es, this message translates to:
  /// **'Cargar más'**
  String get txLoadMore;

  /// No description provided for @txSearchHint.
  ///
  /// In es, this message translates to:
  /// **'Buscar por descripción o nota...'**
  String get txSearchHint;

  /// No description provided for @txMultipleSelection.
  ///
  /// In es, this message translates to:
  /// **'Selección múltiple'**
  String get txMultipleSelection;

  /// No description provided for @txNewTransaction.
  ///
  /// In es, this message translates to:
  /// **'Nuevo movimiento'**
  String get txNewTransaction;

  /// No description provided for @txCancelSelection.
  ///
  /// In es, this message translates to:
  /// **'Cancelar selección'**
  String get txCancelSelection;

  /// No description provided for @txSelectAll.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar todos'**
  String get txSelectAll;

  /// No description provided for @txDeleteSelected.
  ///
  /// In es, this message translates to:
  /// **'Eliminar seleccionados'**
  String get txDeleteSelected;

  /// No description provided for @txSelectedCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 seleccionado} other{{count} seleccionados}}'**
  String txSelectedCount(int count);

  /// No description provided for @txSelectMultiple.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar varios'**
  String get txSelectMultiple;

  /// No description provided for @txDelete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get txDelete;

  /// No description provided for @txUndo.
  ///
  /// In es, this message translates to:
  /// **'Deshacer'**
  String get txUndo;

  /// No description provided for @txAccount.
  ///
  /// In es, this message translates to:
  /// **'Cuenta'**
  String get txAccount;

  /// No description provided for @txAccountBankLabel.
  ///
  /// In es, this message translates to:
  /// **'Cuenta / Banco *'**
  String get txAccountBankLabel;

  /// No description provided for @txDeletedAccount.
  ///
  /// In es, this message translates to:
  /// **'Cuenta eliminada'**
  String get txDeletedAccount;

  /// No description provided for @txIncome.
  ///
  /// In es, this message translates to:
  /// **'Ingreso'**
  String get txIncome;

  /// No description provided for @txExpense.
  ///
  /// In es, this message translates to:
  /// **'Gasto'**
  String get txExpense;

  /// No description provided for @txIncomePlural.
  ///
  /// In es, this message translates to:
  /// **'Ingresos'**
  String get txIncomePlural;

  /// No description provided for @txExpensesPlural.
  ///
  /// In es, this message translates to:
  /// **'Gastos'**
  String get txExpensesPlural;

  /// No description provided for @txAntBadge.
  ///
  /// In es, this message translates to:
  /// **'Hormiga'**
  String get txAntBadge;

  /// No description provided for @txAntPlural.
  ///
  /// In es, this message translates to:
  /// **'Hormigas'**
  String get txAntPlural;

  /// No description provided for @txAntExpense.
  ///
  /// In es, this message translates to:
  /// **'Gasto hormiga'**
  String get txAntExpense;

  /// No description provided for @txAntExpenseSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Pequeños gastos diarios que se acumulan'**
  String get txAntExpenseSubtitle;

  /// No description provided for @txType.
  ///
  /// In es, this message translates to:
  /// **'Tipo'**
  String get txType;

  /// No description provided for @txCategory.
  ///
  /// In es, this message translates to:
  /// **'Categoría'**
  String get txCategory;

  /// No description provided for @txClassification.
  ///
  /// In es, this message translates to:
  /// **'Clasificación'**
  String get txClassification;

  /// No description provided for @txNoCategory.
  ///
  /// In es, this message translates to:
  /// **'Sin categoría'**
  String get txNoCategory;

  /// No description provided for @txFilterByType.
  ///
  /// In es, this message translates to:
  /// **'Filtrar por tipo'**
  String get txFilterByType;

  /// No description provided for @txFilterByAccount.
  ///
  /// In es, this message translates to:
  /// **'Filtrar por cuenta'**
  String get txFilterByAccount;

  /// No description provided for @txFilterByCategory.
  ///
  /// In es, this message translates to:
  /// **'Filtrar por categoría'**
  String get txFilterByCategory;

  /// No description provided for @txFilterByDate.
  ///
  /// In es, this message translates to:
  /// **'Filtrar por fecha'**
  String get txFilterByDate;

  /// No description provided for @txFilterAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get txFilterAll;

  /// No description provided for @txFilterExpensesOnly.
  ///
  /// In es, this message translates to:
  /// **'Solo gastos'**
  String get txFilterExpensesOnly;

  /// No description provided for @txFilterIncomeOnly.
  ///
  /// In es, this message translates to:
  /// **'Solo ingresos'**
  String get txFilterIncomeOnly;

  /// No description provided for @txFilterAntExpensesOnly.
  ///
  /// In es, this message translates to:
  /// **'Solo gastos hormiga'**
  String get txFilterAntExpensesOnly;

  /// No description provided for @txFilterAllAccounts.
  ///
  /// In es, this message translates to:
  /// **'Todas las cuentas'**
  String get txFilterAllAccounts;

  /// No description provided for @txFilterAllCategories.
  ///
  /// In es, this message translates to:
  /// **'Todas las categorías'**
  String get txFilterAllCategories;

  /// No description provided for @txAnyDate.
  ///
  /// In es, this message translates to:
  /// **'Cualquier fecha'**
  String get txAnyDate;

  /// No description provided for @txThisMonth.
  ///
  /// In es, this message translates to:
  /// **'Este mes'**
  String get txThisMonth;

  /// No description provided for @txLast7Days.
  ///
  /// In es, this message translates to:
  /// **'Últimos 7 días'**
  String get txLast7Days;

  /// No description provided for @txCustomRange.
  ///
  /// In es, this message translates to:
  /// **'Elegir rango personalizado...'**
  String get txCustomRange;

  /// No description provided for @txClearFilters.
  ///
  /// In es, this message translates to:
  /// **'Limpiar'**
  String get txClearFilters;

  /// No description provided for @txEmptyFiltered.
  ///
  /// In es, this message translates to:
  /// **'No hay movimientos que coincidan con los filtros'**
  String get txEmptyFiltered;

  /// No description provided for @txEmptyFilteredHint.
  ///
  /// In es, this message translates to:
  /// **'Prueba cambiando la búsqueda o los filtros.'**
  String get txEmptyFilteredHint;

  /// No description provided for @txEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay movimientos registrados'**
  String get txEmpty;

  /// No description provided for @txEmptyHint.
  ///
  /// In es, this message translates to:
  /// **'Usa el botón + para registrar tu primer movimiento.'**
  String get txEmptyHint;

  /// No description provided for @txNewIncome.
  ///
  /// In es, this message translates to:
  /// **'Nuevo ingreso'**
  String get txNewIncome;

  /// No description provided for @txNewExpense.
  ///
  /// In es, this message translates to:
  /// **'Nuevo gasto'**
  String get txNewExpense;

  /// No description provided for @txQuickIncome.
  ///
  /// In es, this message translates to:
  /// **'Ingreso rápido'**
  String get txQuickIncome;

  /// No description provided for @txQuickExpense.
  ///
  /// In es, this message translates to:
  /// **'Gasto rápido'**
  String get txQuickExpense;

  /// No description provided for @txIncomeSaved.
  ///
  /// In es, this message translates to:
  /// **'Ingreso registrado.'**
  String get txIncomeSaved;

  /// No description provided for @txExpenseSaved.
  ///
  /// In es, this message translates to:
  /// **'Gasto registrado.'**
  String get txExpenseSaved;

  /// No description provided for @txDuplicate.
  ///
  /// In es, this message translates to:
  /// **'Duplicar'**
  String get txDuplicate;

  /// No description provided for @txDuplicated.
  ///
  /// In es, this message translates to:
  /// **'Movimiento duplicado.'**
  String get txDuplicated;

  /// No description provided for @txDeletedCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Movimiento eliminado.} other{{count} movimientos eliminados.}}'**
  String txDeletedCount(int count);

  /// No description provided for @txErrorNoAccount.
  ///
  /// In es, this message translates to:
  /// **'Debes seleccionar o crear una cuenta antes de guardar.'**
  String get txErrorNoAccount;

  /// No description provided for @txErrorInvalidAmount.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un monto válido mayor que cero.'**
  String get txErrorInvalidAmount;

  /// No description provided for @txErrorEnterAmount.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un monto.'**
  String get txErrorEnterAmount;

  /// No description provided for @txErrorInvalidExpression.
  ///
  /// In es, this message translates to:
  /// **'Expresión matemática inválida.'**
  String get txErrorInvalidExpression;

  /// No description provided for @txErrorNegativeAmount.
  ///
  /// In es, this message translates to:
  /// **'El monto no puede ser negativo.'**
  String get txErrorNegativeAmount;

  /// No description provided for @txErrorAmountPositive.
  ///
  /// In es, this message translates to:
  /// **'El monto debe ser mayor que cero.'**
  String get txErrorAmountPositive;

  /// No description provided for @txSaveFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el movimiento. Inténtalo de nuevo.'**
  String get txSaveFailed;

  /// No description provided for @txSelectAccount.
  ///
  /// In es, this message translates to:
  /// **'Selecciona una cuenta.'**
  String get txSelectAccount;

  /// No description provided for @txNoActiveAccounts.
  ///
  /// In es, this message translates to:
  /// **'No hay cuentas activas. Crea una cuenta en Ajustes para registrar movimientos.'**
  String get txNoActiveAccounts;

  /// No description provided for @txCategoryOptional.
  ///
  /// In es, this message translates to:
  /// **'Categoría (opcional)'**
  String get txCategoryOptional;

  /// No description provided for @txDescriptionHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. Almuerzo, café, pago de luz...'**
  String get txDescriptionHint;

  /// No description provided for @txNote.
  ///
  /// In es, this message translates to:
  /// **'Nota'**
  String get txNote;

  /// No description provided for @txNoteOptional.
  ///
  /// In es, this message translates to:
  /// **'Nota (opcional)'**
  String get txNoteOptional;

  /// No description provided for @txSaveAsTemplate.
  ///
  /// In es, this message translates to:
  /// **'Guardar como plantilla'**
  String get txSaveAsTemplate;

  /// No description provided for @txSaveAsTemplateSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Reutiliza este movimiento con un toque'**
  String get txSaveAsTemplateSubtitle;

  /// No description provided for @txTemplateNameOptional.
  ///
  /// In es, this message translates to:
  /// **'Nombre de la plantilla (opcional)'**
  String get txTemplateNameOptional;

  /// No description provided for @txTemplateNameHint.
  ///
  /// In es, this message translates to:
  /// **'Si lo dejas vacío se usará la descripción'**
  String get txTemplateNameHint;

  /// No description provided for @txSaveTransaction.
  ///
  /// In es, this message translates to:
  /// **'Guardar movimiento'**
  String get txSaveTransaction;

  /// No description provided for @txQuickTemplates.
  ///
  /// In es, this message translates to:
  /// **'Plantillas rápidas'**
  String get txQuickTemplates;

  /// No description provided for @txAmountHint.
  ///
  /// In es, this message translates to:
  /// **'0.00 o 12*3'**
  String get txAmountHint;

  /// No description provided for @txCompleteOperation.
  ///
  /// In es, this message translates to:
  /// **'Completa la operación (ej. 12*3)'**
  String get txCompleteOperation;

  /// No description provided for @txCalculateResult.
  ///
  /// In es, this message translates to:
  /// **'Calcular resultado'**
  String get txCalculateResult;

  /// No description provided for @txDismissAlert.
  ///
  /// In es, this message translates to:
  /// **'Descartar alerta'**
  String get txDismissAlert;

  /// No description provided for @products_activate.
  ///
  /// In es, this message translates to:
  /// **'Activar'**
  String get products_activate;

  /// No description provided for @products_activated.
  ///
  /// In es, this message translates to:
  /// **'Producto activado.'**
  String get products_activated;

  /// No description provided for @products_active.
  ///
  /// In es, this message translates to:
  /// **'Activo'**
  String get products_active;

  /// No description provided for @products_activeSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Los productos inactivos no se ofrecen'**
  String get products_activeSubtitle;

  /// No description provided for @products_adjustAction.
  ///
  /// In es, this message translates to:
  /// **'Ajustar'**
  String get products_adjustAction;

  /// No description provided for @products_adjustIn.
  ///
  /// In es, this message translates to:
  /// **'Ajuste (+)'**
  String get products_adjustIn;

  /// No description provided for @products_adjustOut.
  ///
  /// In es, this message translates to:
  /// **'Ajuste (-)'**
  String get products_adjustOut;

  /// No description provided for @products_allProducts.
  ///
  /// In es, this message translates to:
  /// **'Todos los productos'**
  String get products_allProducts;

  /// No description provided for @products_barcode.
  ///
  /// In es, this message translates to:
  /// **'Código de barras'**
  String get products_barcode;

  /// No description provided for @products_category.
  ///
  /// In es, this message translates to:
  /// **'Categoría'**
  String get products_category;

  /// No description provided for @products_clearFilters.
  ///
  /// In es, this message translates to:
  /// **'Limpiar filtros'**
  String get products_clearFilters;

  /// No description provided for @products_codeValue.
  ///
  /// In es, this message translates to:
  /// **'Cód: {value}'**
  String products_codeValue(Object value);

  /// No description provided for @products_cost.
  ///
  /// In es, this message translates to:
  /// **'Costo'**
  String get products_cost;

  /// No description provided for @products_costValue.
  ///
  /// In es, this message translates to:
  /// **'Costo {amount}'**
  String products_costValue(Object amount);

  /// No description provided for @products_currentStockValue.
  ///
  /// In es, this message translates to:
  /// **'Stock actual: {stock} {unit}'**
  String products_currentStockValue(Object stock, Object unit);

  /// No description provided for @products_deactivate.
  ///
  /// In es, this message translates to:
  /// **'Desactivar'**
  String get products_deactivate;

  /// No description provided for @products_deactivated.
  ///
  /// In es, this message translates to:
  /// **'Producto desactivado.'**
  String get products_deactivated;

  /// No description provided for @products_delete.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get products_delete;

  /// No description provided for @products_deleteConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar \"{name}\"? Los movimientos de inventario se conservarán.'**
  String products_deleteConfirm(Object name);

  /// No description provided for @products_deleteTitle.
  ///
  /// In es, this message translates to:
  /// **'Borrar producto'**
  String get products_deleteTitle;

  /// No description provided for @products_deleted.
  ///
  /// In es, this message translates to:
  /// **'Producto borrado.'**
  String get products_deleted;

  /// No description provided for @products_detailTitle.
  ///
  /// In es, this message translates to:
  /// **'Producto'**
  String get products_detailTitle;

  /// No description provided for @products_details.
  ///
  /// In es, this message translates to:
  /// **'Datos del producto'**
  String get products_details;

  /// No description provided for @products_editTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar producto'**
  String get products_editTitle;

  /// No description provided for @products_emptySubtitle.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Nuevo producto\" para agregar el primero.'**
  String get products_emptySubtitle;

  /// No description provided for @products_emptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay productos'**
  String get products_emptyTitle;

  /// No description provided for @products_errCostPriceNonNegative.
  ///
  /// In es, this message translates to:
  /// **'El costo y el precio deben ser mayores o iguales a 0.'**
  String get products_errCostPriceNonNegative;

  /// No description provided for @products_errInvalidExpression.
  ///
  /// In es, this message translates to:
  /// **'Expresión inválida.'**
  String get products_errInvalidExpression;

  /// No description provided for @products_errMinStockNegative.
  ///
  /// In es, this message translates to:
  /// **'El stock mínimo no puede ser negativo.'**
  String get products_errMinStockNegative;

  /// No description provided for @products_errNameRequired.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un nombre para el producto.'**
  String get products_errNameRequired;

  /// No description provided for @products_errNonNegative.
  ///
  /// In es, this message translates to:
  /// **'No puede ser negativo.'**
  String get products_errNonNegative;

  /// No description provided for @products_errReviewCostPrice.
  ///
  /// In es, this message translates to:
  /// **'Revisa el costo y el precio de venta.'**
  String get products_errReviewCostPrice;

  /// No description provided for @products_errSaveFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el producto.'**
  String get products_errSaveFailed;

  /// No description provided for @products_filterByProduct.
  ///
  /// In es, this message translates to:
  /// **'Filtrar por producto'**
  String get products_filterByProduct;

  /// No description provided for @products_from.
  ///
  /// In es, this message translates to:
  /// **'Desde'**
  String get products_from;

  /// No description provided for @products_fromDate.
  ///
  /// In es, this message translates to:
  /// **'Desde: {date}'**
  String products_fromDate(Object date);

  /// No description provided for @products_inactive.
  ///
  /// In es, this message translates to:
  /// **'Inactivo'**
  String get products_inactive;

  /// No description provided for @products_lowStockBadge.
  ///
  /// In es, this message translates to:
  /// **'Bajo stock'**
  String get products_lowStockBadge;

  /// No description provided for @products_lowStockOnly.
  ///
  /// In es, this message translates to:
  /// **'Solo bajo stock'**
  String get products_lowStockOnly;

  /// No description provided for @products_minStock.
  ///
  /// In es, this message translates to:
  /// **'Stock mínimo'**
  String get products_minStock;

  /// No description provided for @products_minStockValue.
  ///
  /// In es, this message translates to:
  /// **'Stock mínimo: {stock} {unit}'**
  String products_minStockValue(Object stock, Object unit);

  /// No description provided for @products_movementIn.
  ///
  /// In es, this message translates to:
  /// **'Entrada'**
  String get products_movementIn;

  /// No description provided for @products_movementInQty.
  ///
  /// In es, this message translates to:
  /// **'Entrada · +{quantity}'**
  String products_movementInQty(Object quantity);

  /// No description provided for @products_movementOut.
  ///
  /// In es, this message translates to:
  /// **'Salida'**
  String get products_movementOut;

  /// No description provided for @products_movementOutQty.
  ///
  /// In es, this message translates to:
  /// **'Salida · -{quantity}'**
  String products_movementOutQty(Object quantity);

  /// No description provided for @products_movementsLoadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron cargar los movimientos.'**
  String get products_movementsLoadError;

  /// No description provided for @products_new.
  ///
  /// In es, this message translates to:
  /// **'Nuevo producto'**
  String get products_new;

  /// No description provided for @products_noMovements.
  ///
  /// In es, this message translates to:
  /// **'Sin movimientos de inventario'**
  String get products_noMovements;

  /// No description provided for @products_noMovementsFiltered.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otros filtros.'**
  String get products_noMovementsFiltered;

  /// No description provided for @products_noMovementsHint.
  ///
  /// In es, this message translates to:
  /// **'Registra una entrada o salida desde un producto.'**
  String get products_noMovementsHint;

  /// No description provided for @products_noMovementsRecorded.
  ///
  /// In es, this message translates to:
  /// **'Sin movimientos registrados'**
  String get products_noMovementsRecorded;

  /// No description provided for @products_noResultsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otro término o quita los filtros.'**
  String get products_noResultsSubtitle;

  /// No description provided for @products_notFound.
  ///
  /// In es, this message translates to:
  /// **'Producto no encontrado.'**
  String get products_notFound;

  /// No description provided for @products_recentMovements.
  ///
  /// In es, this message translates to:
  /// **'Últimos movimientos'**
  String get products_recentMovements;

  /// No description provided for @products_salePrice.
  ///
  /// In es, this message translates to:
  /// **'Precio venta'**
  String get products_salePrice;

  /// No description provided for @products_salePriceLabel.
  ///
  /// In es, this message translates to:
  /// **'Precio de venta'**
  String get products_salePriceLabel;

  /// No description provided for @products_searchHint.
  ///
  /// In es, this message translates to:
  /// **'Nombre, SKU o código de barras'**
  String get products_searchHint;

  /// No description provided for @products_searchLabel.
  ///
  /// In es, this message translates to:
  /// **'Buscar producto'**
  String get products_searchLabel;

  /// No description provided for @products_skuValue.
  ///
  /// In es, this message translates to:
  /// **'SKU: {sku}'**
  String products_skuValue(Object sku);

  /// No description provided for @products_stockLabel.
  ///
  /// In es, this message translates to:
  /// **'Stock: {stock} {unit}'**
  String products_stockLabel(Object stock, Object unit);

  /// No description provided for @products_stockSummary.
  ///
  /// In es, this message translates to:
  /// **'Stock {stock} {unit}'**
  String products_stockSummary(Object stock, Object unit);

  /// No description provided for @products_tabMovements.
  ///
  /// In es, this message translates to:
  /// **'Movimientos'**
  String get products_tabMovements;

  /// No description provided for @products_tabProducts.
  ///
  /// In es, this message translates to:
  /// **'Productos'**
  String get products_tabProducts;

  /// No description provided for @products_title.
  ///
  /// In es, this message translates to:
  /// **'Almacén'**
  String get products_title;

  /// No description provided for @products_to.
  ///
  /// In es, this message translates to:
  /// **'Hasta'**
  String get products_to;

  /// No description provided for @products_toDate.
  ///
  /// In es, this message translates to:
  /// **'Hasta: {date}'**
  String products_toDate(Object date);

  /// No description provided for @products_uncategorized.
  ///
  /// In es, this message translates to:
  /// **'Sin categoría'**
  String get products_uncategorized;

  /// No description provided for @products_unit.
  ///
  /// In es, this message translates to:
  /// **'Unidad'**
  String get products_unit;

  /// No description provided for @products_unitBox.
  ///
  /// In es, this message translates to:
  /// **'Caja'**
  String get products_unitBox;

  /// No description provided for @products_unitKg.
  ///
  /// In es, this message translates to:
  /// **'Kilogramo (kg)'**
  String get products_unitKg;

  /// No description provided for @products_unitL.
  ///
  /// In es, this message translates to:
  /// **'Litro (l)'**
  String get products_unitL;

  /// No description provided for @products_unitUnit.
  ///
  /// In es, this message translates to:
  /// **'Unidad'**
  String get products_unitUnit;

  /// No description provided for @products_viewAll.
  ///
  /// In es, this message translates to:
  /// **'Ver todo'**
  String get products_viewAll;

  /// No description provided for @purchases_addProduct.
  ///
  /// In es, this message translates to:
  /// **'Agregar producto'**
  String get purchases_addProduct;

  /// No description provided for @purchases_bank.
  ///
  /// In es, this message translates to:
  /// **'Banco'**
  String get purchases_bank;

  /// No description provided for @purchases_clearDates.
  ///
  /// In es, this message translates to:
  /// **'Limpiar fechas'**
  String get purchases_clearDates;

  /// No description provided for @purchases_created.
  ///
  /// In es, this message translates to:
  /// **'Compra creada'**
  String get purchases_created;

  /// No description provided for @purchases_dateWithValue.
  ///
  /// In es, this message translates to:
  /// **'Fecha: {date}'**
  String purchases_dateWithValue(Object date);

  /// No description provided for @purchases_deleteAction.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get purchases_deleteAction;

  /// No description provided for @purchases_deleteFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo borrar la compra.'**
  String get purchases_deleteFailed;

  /// No description provided for @purchases_deleteMessage.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar esta compra? El stock de los productos bajará y se eliminará el gasto asociado.'**
  String get purchases_deleteMessage;

  /// No description provided for @purchases_deleteTitle.
  ///
  /// In es, this message translates to:
  /// **'Borrar compra'**
  String get purchases_deleteTitle;

  /// No description provided for @purchases_deleted.
  ///
  /// In es, this message translates to:
  /// **'Compra borrada.'**
  String get purchases_deleted;

  /// No description provided for @purchases_detailTitle.
  ///
  /// In es, this message translates to:
  /// **'Detalle de compra'**
  String get purchases_detailTitle;

  /// No description provided for @purchases_emptyFilteredSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otro estado o rango de fechas.'**
  String get purchases_emptyFilteredSubtitle;

  /// No description provided for @purchases_emptyFilteredTitle.
  ///
  /// In es, this message translates to:
  /// **'Sin compras para este filtro'**
  String get purchases_emptyFilteredTitle;

  /// No description provided for @purchases_emptySubtitle.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Nueva compra\" para registrar la primera.'**
  String get purchases_emptySubtitle;

  /// No description provided for @purchases_emptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay compras'**
  String get purchases_emptyTitle;

  /// No description provided for @purchases_errorAddProduct.
  ///
  /// In es, this message translates to:
  /// **'Agrega al menos un producto a la compra.'**
  String get purchases_errorAddProduct;

  /// No description provided for @purchases_errorInvalidTax.
  ///
  /// In es, this message translates to:
  /// **'El impuesto no es válido.'**
  String get purchases_errorInvalidTax;

  /// No description provided for @purchases_errorLocked.
  ///
  /// In es, this message translates to:
  /// **'Debes desbloquear un perfil para ver la compra.'**
  String get purchases_errorLocked;

  /// No description provided for @purchases_errorNegativeCost.
  ///
  /// In es, this message translates to:
  /// **'El costo no puede ser negativo.'**
  String get purchases_errorNegativeCost;

  /// No description provided for @purchases_errorQuantity.
  ///
  /// In es, this message translates to:
  /// **'La cantidad de cada línea debe ser mayor que cero.'**
  String get purchases_errorQuantity;

  /// No description provided for @purchases_errorSelectBank.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un banco.'**
  String get purchases_errorSelectBank;

  /// No description provided for @purchases_errorSelectProduct.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un producto en cada línea de la compra.'**
  String get purchases_errorSelectProduct;

  /// No description provided for @purchases_errorUnitCost.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un costo unitario válido.'**
  String get purchases_errorUnitCost;

  /// No description provided for @purchases_filterAll.
  ///
  /// In es, this message translates to:
  /// **'Todas'**
  String get purchases_filterAll;

  /// No description provided for @purchases_filterPaid.
  ///
  /// In es, this message translates to:
  /// **'Pagadas'**
  String get purchases_filterPaid;

  /// No description provided for @purchases_filterUnpaid.
  ///
  /// In es, this message translates to:
  /// **'Pendientes de pago'**
  String get purchases_filterUnpaid;

  /// No description provided for @purchases_from.
  ///
  /// In es, this message translates to:
  /// **'Desde'**
  String get purchases_from;

  /// No description provided for @purchases_fromWithDate.
  ///
  /// In es, this message translates to:
  /// **'Desde: {date}'**
  String purchases_fromWithDate(Object date);

  /// No description provided for @purchases_loadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar la compra.'**
  String get purchases_loadFailed;

  /// No description provided for @purchases_markPaid.
  ///
  /// In es, this message translates to:
  /// **'Marcar pagada'**
  String get purchases_markPaid;

  /// No description provided for @purchases_markUnpaid.
  ///
  /// In es, this message translates to:
  /// **'Marcar pendiente'**
  String get purchases_markUnpaid;

  /// No description provided for @purchases_markedPaid.
  ///
  /// In es, this message translates to:
  /// **'Compra marcada como pagada.'**
  String get purchases_markedPaid;

  /// No description provided for @purchases_markedUnpaid.
  ///
  /// In es, this message translates to:
  /// **'Compra marcada como pendiente de pago.'**
  String get purchases_markedUnpaid;

  /// No description provided for @purchases_new.
  ///
  /// In es, this message translates to:
  /// **'Nueva compra'**
  String get purchases_new;

  /// No description provided for @purchases_noSupplier.
  ///
  /// In es, this message translates to:
  /// **'Sin proveedor'**
  String get purchases_noSupplier;

  /// No description provided for @purchases_notFound.
  ///
  /// In es, this message translates to:
  /// **'La compra seleccionada no existe.'**
  String get purchases_notFound;

  /// No description provided for @purchases_paidDate.
  ///
  /// In es, this message translates to:
  /// **'Fecha pago'**
  String get purchases_paidDate;

  /// No description provided for @purchases_product.
  ///
  /// In es, this message translates to:
  /// **'Producto'**
  String get purchases_product;

  /// No description provided for @purchases_productNumbered.
  ///
  /// In es, this message translates to:
  /// **'Producto {number}'**
  String purchases_productNumbered(Object number);

  /// No description provided for @purchases_products.
  ///
  /// In es, this message translates to:
  /// **'Productos'**
  String get purchases_products;

  /// No description provided for @purchases_quantity.
  ///
  /// In es, this message translates to:
  /// **'Cantidad'**
  String get purchases_quantity;

  /// No description provided for @purchases_removeLine.
  ///
  /// In es, this message translates to:
  /// **'Quitar línea'**
  String get purchases_removeLine;

  /// No description provided for @purchases_saveFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar la compra.'**
  String get purchases_saveFailed;

  /// No description provided for @purchases_selectBank.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un banco'**
  String get purchases_selectBank;

  /// No description provided for @purchases_statusPaid.
  ///
  /// In es, this message translates to:
  /// **'Pagada'**
  String get purchases_statusPaid;

  /// No description provided for @purchases_statusPending.
  ///
  /// In es, this message translates to:
  /// **'Pendiente'**
  String get purchases_statusPending;

  /// No description provided for @purchases_stockPreview.
  ///
  /// In es, this message translates to:
  /// **'Stock actual: {current} {unit} · después: {current}+{qty} = {after} {unit}'**
  String purchases_stockPreview(
    Object current,
    Object unit,
    Object qty,
    Object after,
  );

  /// No description provided for @purchases_subtotal.
  ///
  /// In es, this message translates to:
  /// **'Subtotal'**
  String get purchases_subtotal;

  /// No description provided for @purchases_supplier.
  ///
  /// In es, this message translates to:
  /// **'Proveedor'**
  String get purchases_supplier;

  /// No description provided for @purchases_tax.
  ///
  /// In es, this message translates to:
  /// **'Impuesto'**
  String get purchases_tax;

  /// No description provided for @purchases_title.
  ///
  /// In es, this message translates to:
  /// **'Compras'**
  String get purchases_title;

  /// No description provided for @purchases_to.
  ///
  /// In es, this message translates to:
  /// **'Hasta'**
  String get purchases_to;

  /// No description provided for @purchases_toWithDate.
  ///
  /// In es, this message translates to:
  /// **'Hasta: {date}'**
  String purchases_toWithDate(Object date);

  /// No description provided for @purchases_undo.
  ///
  /// In es, this message translates to:
  /// **'Deshacer'**
  String get purchases_undo;

  /// No description provided for @purchases_unitCost.
  ///
  /// In es, this message translates to:
  /// **'Costo unitario'**
  String get purchases_unitCost;

  /// No description provided for @purchases_viewDetail.
  ///
  /// In es, this message translates to:
  /// **'Ver detalle'**
  String get purchases_viewDetail;

  /// No description provided for @suppliers_activate.
  ///
  /// In es, this message translates to:
  /// **'Activar'**
  String get suppliers_activate;

  /// No description provided for @suppliers_activated.
  ///
  /// In es, this message translates to:
  /// **'Proveedor activado.'**
  String get suppliers_activated;

  /// No description provided for @suppliers_active.
  ///
  /// In es, this message translates to:
  /// **'Activo'**
  String get suppliers_active;

  /// No description provided for @suppliers_deactivate.
  ///
  /// In es, this message translates to:
  /// **'Desactivar'**
  String get suppliers_deactivate;

  /// No description provided for @suppliers_deactivated.
  ///
  /// In es, this message translates to:
  /// **'Proveedor desactivado.'**
  String get suppliers_deactivated;

  /// No description provided for @suppliers_deleteAction.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get suppliers_deleteAction;

  /// No description provided for @suppliers_deleteMessage.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar a \"{name}\"?'**
  String suppliers_deleteMessage(Object name);

  /// No description provided for @suppliers_deleteTitle.
  ///
  /// In es, this message translates to:
  /// **'Borrar proveedor'**
  String get suppliers_deleteTitle;

  /// No description provided for @suppliers_deleted.
  ///
  /// In es, this message translates to:
  /// **'Proveedor borrado.'**
  String get suppliers_deleted;

  /// No description provided for @suppliers_editTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar proveedor'**
  String get suppliers_editTitle;

  /// No description provided for @suppliers_email.
  ///
  /// In es, this message translates to:
  /// **'Email'**
  String get suppliers_email;

  /// No description provided for @suppliers_emptySearchSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otro término de búsqueda.'**
  String get suppliers_emptySearchSubtitle;

  /// No description provided for @suppliers_emptySubtitle.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Nuevo proveedor\" para agregar el primero.'**
  String get suppliers_emptySubtitle;

  /// No description provided for @suppliers_emptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay proveedores'**
  String get suppliers_emptyTitle;

  /// No description provided for @suppliers_errorEmail.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un email válido.'**
  String get suppliers_errorEmail;

  /// No description provided for @suppliers_errorName.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un nombre para el proveedor.'**
  String get suppliers_errorName;

  /// No description provided for @suppliers_inactive.
  ///
  /// In es, this message translates to:
  /// **'Inactivo'**
  String get suppliers_inactive;

  /// No description provided for @suppliers_new.
  ///
  /// In es, this message translates to:
  /// **'Nuevo proveedor'**
  String get suppliers_new;

  /// No description provided for @suppliers_phone.
  ///
  /// In es, this message translates to:
  /// **'Teléfono'**
  String get suppliers_phone;

  /// No description provided for @suppliers_saveFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el proveedor.'**
  String get suppliers_saveFailed;

  /// No description provided for @suppliers_searchHint.
  ///
  /// In es, this message translates to:
  /// **'Nombre, teléfono o email'**
  String get suppliers_searchHint;

  /// No description provided for @suppliers_searchLabel.
  ///
  /// In es, this message translates to:
  /// **'Buscar proveedor'**
  String get suppliers_searchLabel;

  /// No description provided for @suppliers_title.
  ///
  /// In es, this message translates to:
  /// **'Proveedores'**
  String get suppliers_title;

  /// No description provided for @sales_addProduct.
  ///
  /// In es, this message translates to:
  /// **'Agregar producto'**
  String get sales_addProduct;

  /// No description provided for @sales_bank.
  ///
  /// In es, this message translates to:
  /// **'Banco'**
  String get sales_bank;

  /// No description provided for @sales_clearDates.
  ///
  /// In es, this message translates to:
  /// **'Limpiar fechas'**
  String get sales_clearDates;

  /// No description provided for @sales_created.
  ///
  /// In es, this message translates to:
  /// **'Venta creada'**
  String get sales_created;

  /// No description provided for @sales_customer.
  ///
  /// In es, this message translates to:
  /// **'Cliente'**
  String get sales_customer;

  /// No description provided for @sales_dateLabel.
  ///
  /// In es, this message translates to:
  /// **'Fecha: {date}'**
  String sales_dateLabel(Object date);

  /// No description provided for @sales_deleteConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar esta venta? Se restaurará el stock de los productos y se eliminará el ingreso asociado.'**
  String get sales_deleteConfirm;

  /// No description provided for @sales_deleteSale.
  ///
  /// In es, this message translates to:
  /// **'Borrar venta'**
  String get sales_deleteSale;

  /// No description provided for @sales_deleted.
  ///
  /// In es, this message translates to:
  /// **'Venta borrada.'**
  String get sales_deleted;

  /// No description provided for @sales_emptyFilterSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otro estado o rango de fechas.'**
  String get sales_emptyFilterSubtitle;

  /// No description provided for @sales_emptyFilterTitle.
  ///
  /// In es, this message translates to:
  /// **'Sin ventas para este filtro'**
  String get sales_emptyFilterTitle;

  /// No description provided for @sales_emptySubtitle.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Nueva venta\" para registrar la primera.'**
  String get sales_emptySubtitle;

  /// No description provided for @sales_emptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay ventas'**
  String get sales_emptyTitle;

  /// No description provided for @sales_errorAddProduct.
  ///
  /// In es, this message translates to:
  /// **'Agrega al menos un producto a la venta.'**
  String get sales_errorAddProduct;

  /// No description provided for @sales_errorNegativePrice.
  ///
  /// In es, this message translates to:
  /// **'El precio no puede ser negativo.'**
  String get sales_errorNegativePrice;

  /// No description provided for @sales_errorQuantity.
  ///
  /// In es, this message translates to:
  /// **'La cantidad de cada línea debe ser mayor que cero.'**
  String get sales_errorQuantity;

  /// No description provided for @sales_errorSave.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar la venta.'**
  String get sales_errorSave;

  /// No description provided for @sales_errorSelectBank.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un banco.'**
  String get sales_errorSelectBank;

  /// No description provided for @sales_errorSelectLineProduct.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un producto en cada línea de la venta.'**
  String get sales_errorSelectLineProduct;

  /// No description provided for @sales_errorTax.
  ///
  /// In es, this message translates to:
  /// **'El impuesto no es válido.'**
  String get sales_errorTax;

  /// No description provided for @sales_errorUnitPrice.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un precio unitario válido.'**
  String get sales_errorUnitPrice;

  /// No description provided for @sales_filterAll.
  ///
  /// In es, this message translates to:
  /// **'Todas'**
  String get sales_filterAll;

  /// No description provided for @sales_filterPaid.
  ///
  /// In es, this message translates to:
  /// **'Pagadas'**
  String get sales_filterPaid;

  /// No description provided for @sales_filterUnpaid.
  ///
  /// In es, this message translates to:
  /// **'Pendientes de cobro'**
  String get sales_filterUnpaid;

  /// No description provided for @sales_from.
  ///
  /// In es, this message translates to:
  /// **'Desde'**
  String get sales_from;

  /// No description provided for @sales_fromDate.
  ///
  /// In es, this message translates to:
  /// **'Desde: {date}'**
  String sales_fromDate(Object date);

  /// No description provided for @sales_insufficientStock.
  ///
  /// In es, this message translates to:
  /// **'Stock insuficiente: hay {available}, pides {requested}'**
  String sales_insufficientStock(Object available, Object requested);

  /// No description provided for @sales_markPaid.
  ///
  /// In es, this message translates to:
  /// **'Marcar pagada'**
  String get sales_markPaid;

  /// No description provided for @sales_markUnpaid.
  ///
  /// In es, this message translates to:
  /// **'Marcar pendiente'**
  String get sales_markUnpaid;

  /// No description provided for @sales_markedPaid.
  ///
  /// In es, this message translates to:
  /// **'Venta marcada como pagada.'**
  String get sales_markedPaid;

  /// No description provided for @sales_markedUnpaid.
  ///
  /// In es, this message translates to:
  /// **'Venta marcada como pendiente de cobro.'**
  String get sales_markedUnpaid;

  /// No description provided for @sales_newSale.
  ///
  /// In es, this message translates to:
  /// **'Nueva venta'**
  String get sales_newSale;

  /// No description provided for @sales_noCustomer.
  ///
  /// In es, this message translates to:
  /// **'Sin cliente'**
  String get sales_noCustomer;

  /// No description provided for @sales_paymentDate.
  ///
  /// In es, this message translates to:
  /// **'Fecha pago'**
  String get sales_paymentDate;

  /// No description provided for @sales_product.
  ///
  /// In es, this message translates to:
  /// **'Producto'**
  String get sales_product;

  /// No description provided for @sales_productNumber.
  ///
  /// In es, this message translates to:
  /// **'Producto {number}'**
  String sales_productNumber(Object number);

  /// No description provided for @sales_products.
  ///
  /// In es, this message translates to:
  /// **'Productos'**
  String get sales_products;

  /// No description provided for @sales_quantity.
  ///
  /// In es, this message translates to:
  /// **'Cantidad'**
  String get sales_quantity;

  /// No description provided for @sales_removeLine.
  ///
  /// In es, this message translates to:
  /// **'Quitar línea'**
  String get sales_removeLine;

  /// No description provided for @sales_selectBank.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un banco'**
  String get sales_selectBank;

  /// No description provided for @sales_statusPaid.
  ///
  /// In es, this message translates to:
  /// **'Pagada'**
  String get sales_statusPaid;

  /// No description provided for @sales_statusPending.
  ///
  /// In es, this message translates to:
  /// **'Pendiente'**
  String get sales_statusPending;

  /// No description provided for @sales_stockAvailable.
  ///
  /// In es, this message translates to:
  /// **'Stock disponible: {stock} {unit}'**
  String sales_stockAvailable(Object stock, Object unit);

  /// No description provided for @sales_subtotal.
  ///
  /// In es, this message translates to:
  /// **'Subtotal'**
  String get sales_subtotal;

  /// No description provided for @sales_tax.
  ///
  /// In es, this message translates to:
  /// **'Impuesto'**
  String get sales_tax;

  /// No description provided for @sales_title.
  ///
  /// In es, this message translates to:
  /// **'Ventas'**
  String get sales_title;

  /// No description provided for @sales_to.
  ///
  /// In es, this message translates to:
  /// **'Hasta'**
  String get sales_to;

  /// No description provided for @sales_toDate.
  ///
  /// In es, this message translates to:
  /// **'Hasta: {date}'**
  String sales_toDate(Object date);

  /// No description provided for @sales_undo.
  ///
  /// In es, this message translates to:
  /// **'Deshacer'**
  String get sales_undo;

  /// No description provided for @sales_unitPrice.
  ///
  /// In es, this message translates to:
  /// **'Precio unitario'**
  String get sales_unitPrice;

  /// No description provided for @sales_viewDetail.
  ///
  /// In es, this message translates to:
  /// **'Ver detalle'**
  String get sales_viewDetail;

  /// No description provided for @customers_newCustomer.
  ///
  /// In es, this message translates to:
  /// **'Nuevo cliente'**
  String get customers_newCustomer;

  /// No description provided for @savings_activate.
  ///
  /// In es, this message translates to:
  /// **'Activar'**
  String get savings_activate;

  /// No description provided for @savings_clearDeadline.
  ///
  /// In es, this message translates to:
  /// **'Quitar fecha límite'**
  String get savings_clearDeadline;

  /// No description provided for @savings_daysRemaining.
  ///
  /// In es, this message translates to:
  /// **'{days, plural, =0{Vence hoy} =1{Queda 1 día} other{Quedan {days} días}}'**
  String savings_daysRemaining(int days);

  /// No description provided for @savings_deactivate.
  ///
  /// In es, this message translates to:
  /// **'Desactivar'**
  String get savings_deactivate;

  /// No description provided for @savings_deadlineLabel.
  ///
  /// In es, this message translates to:
  /// **'Fecha límite'**
  String get savings_deadlineLabel;

  /// No description provided for @savings_deadlineWithDate.
  ///
  /// In es, this message translates to:
  /// **'Fecha límite: {date}'**
  String savings_deadlineWithDate(Object date);

  /// No description provided for @savings_deadlineWithDateStatus.
  ///
  /// In es, this message translates to:
  /// **'Fecha límite: {date} · {status}'**
  String savings_deadlineWithDateStatus(Object date, Object status);

  /// No description provided for @savings_deleteAction.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get savings_deleteAction;

  /// No description provided for @savings_deleteGoalConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar \"{name}\"? Sus aportes dejarán de mostrarse.'**
  String savings_deleteGoalConfirm(Object name);

  /// No description provided for @savings_deleteGoalTitle.
  ///
  /// In es, this message translates to:
  /// **'Borrar meta de ahorro'**
  String get savings_deleteGoalTitle;

  /// No description provided for @savings_editGoalTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar meta de ahorro'**
  String get savings_editGoalTitle;

  /// No description provided for @savings_emptySubtitle.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Nueva meta\" para empezar a ahorrar para tus objetivos.'**
  String get savings_emptySubtitle;

  /// No description provided for @savings_emptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no tienes metas de ahorro'**
  String get savings_emptyTitle;

  /// No description provided for @savings_goalActivated.
  ///
  /// In es, this message translates to:
  /// **'Meta activada.'**
  String get savings_goalActivated;

  /// No description provided for @savings_goalActiveStatus.
  ///
  /// In es, this message translates to:
  /// **'Meta activa'**
  String get savings_goalActiveStatus;

  /// No description provided for @savings_goalCompleted.
  ///
  /// In es, this message translates to:
  /// **'Meta completada'**
  String get savings_goalCompleted;

  /// No description provided for @savings_goalCounts.
  ///
  /// In es, this message translates to:
  /// **'{active, plural, =1{1 meta activa} other{{active} metas activas}} · {completed, plural, =1{1 completada} other{{completed} completadas}}'**
  String savings_goalCounts(int active, int completed);

  /// No description provided for @savings_goalDeactivated.
  ///
  /// In es, this message translates to:
  /// **'Meta desactivada.'**
  String get savings_goalDeactivated;

  /// No description provided for @savings_goalDeleted.
  ///
  /// In es, this message translates to:
  /// **'Meta de ahorro borrada.'**
  String get savings_goalDeleted;

  /// No description provided for @savings_goalInactiveStatus.
  ///
  /// In es, this message translates to:
  /// **'Meta inactiva'**
  String get savings_goalInactiveStatus;

  /// No description provided for @savings_goalNameLabel.
  ///
  /// In es, this message translates to:
  /// **'Nombre de la meta'**
  String get savings_goalNameLabel;

  /// No description provided for @savings_goalNameRequired.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un nombre para la meta.'**
  String get savings_goalNameRequired;

  /// No description provided for @savings_goalsTitle.
  ///
  /// In es, this message translates to:
  /// **'Metas de ahorro'**
  String get savings_goalsTitle;

  /// No description provided for @savings_inactiveGoalsHint.
  ///
  /// In es, this message translates to:
  /// **'Las metas inactivas no se muestran en el resumen'**
  String get savings_inactiveGoalsHint;

  /// No description provided for @savings_invalidTargetAmount.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un monto objetivo válido.'**
  String get savings_invalidTargetAmount;

  /// No description provided for @savings_linkedAccountLabel.
  ///
  /// In es, this message translates to:
  /// **'Cuenta asociada'**
  String get savings_linkedAccountLabel;

  /// No description provided for @savings_newGoal.
  ///
  /// In es, this message translates to:
  /// **'Nueva meta'**
  String get savings_newGoal;

  /// No description provided for @savings_newGoalTitle.
  ///
  /// In es, this message translates to:
  /// **'Nueva meta de ahorro'**
  String get savings_newGoalTitle;

  /// No description provided for @savings_noDeadline.
  ///
  /// In es, this message translates to:
  /// **'Sin fecha límite'**
  String get savings_noDeadline;

  /// No description provided for @savings_noLinkedAccount.
  ///
  /// In es, this message translates to:
  /// **'Sin cuenta asociada'**
  String get savings_noLinkedAccount;

  /// No description provided for @savings_pickDate.
  ///
  /// In es, this message translates to:
  /// **'Elegir fecha'**
  String get savings_pickDate;

  /// No description provided for @savings_progressOfTarget.
  ///
  /// In es, this message translates to:
  /// **'{saved} de {target}'**
  String savings_progressOfTarget(Object saved, Object target);

  /// No description provided for @savings_remainingAmount.
  ///
  /// In es, this message translates to:
  /// **'Falta {amount}'**
  String savings_remainingAmount(Object amount);

  /// No description provided for @savings_saveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar la meta de ahorro.'**
  String get savings_saveError;

  /// No description provided for @savings_statusCompleted.
  ///
  /// In es, this message translates to:
  /// **'Completada'**
  String get savings_statusCompleted;

  /// No description provided for @savings_statusInactive.
  ///
  /// In es, this message translates to:
  /// **'Inactiva'**
  String get savings_statusInactive;

  /// No description provided for @savings_statusOverdue.
  ///
  /// In es, this message translates to:
  /// **'Vencida'**
  String get savings_statusOverdue;

  /// No description provided for @savings_targetAmountLabel.
  ///
  /// In es, this message translates to:
  /// **'Monto objetivo'**
  String get savings_targetAmountLabel;

  /// No description provided for @savings_totalSavings.
  ///
  /// In es, this message translates to:
  /// **'Ahorro total'**
  String get savings_totalSavings;

  /// No description provided for @scheduled_activate.
  ///
  /// In es, this message translates to:
  /// **'Activar'**
  String get scheduled_activate;

  /// No description provided for @scheduled_activated.
  ///
  /// In es, this message translates to:
  /// **'Programado activado.'**
  String get scheduled_activated;

  /// No description provided for @scheduled_active.
  ///
  /// In es, this message translates to:
  /// **'Activo'**
  String get scheduled_active;

  /// No description provided for @scheduled_activeHelper.
  ///
  /// In es, this message translates to:
  /// **'Los programados inactivos no aparecen como pendientes'**
  String get scheduled_activeHelper;

  /// No description provided for @scheduled_activeInstallments.
  ///
  /// In es, this message translates to:
  /// **'Cuotas activas'**
  String get scheduled_activeInstallments;

  /// No description provided for @scheduled_amountPerInstallment.
  ///
  /// In es, this message translates to:
  /// **'Monto por cuota'**
  String get scheduled_amountPerInstallment;

  /// No description provided for @scheduled_bankLabel.
  ///
  /// In es, this message translates to:
  /// **'Banco'**
  String get scheduled_bankLabel;

  /// No description provided for @scheduled_bankLabelInactive.
  ///
  /// In es, this message translates to:
  /// **'{bank} (inactiva)'**
  String scheduled_bankLabelInactive(Object bank);

  /// No description provided for @scheduled_cardLast4Hint.
  ///
  /// In es, this message translates to:
  /// **'Opcional, ej. 1234'**
  String get scheduled_cardLast4Hint;

  /// No description provided for @scheduled_cardLast4Label.
  ///
  /// In es, this message translates to:
  /// **'Últimos 4 del plástico'**
  String get scheduled_cardLast4Label;

  /// No description provided for @scheduled_categoryLabel.
  ///
  /// In es, this message translates to:
  /// **'Categoría'**
  String get scheduled_categoryLabel;

  /// No description provided for @scheduled_completed.
  ///
  /// In es, this message translates to:
  /// **'Completada'**
  String get scheduled_completed;

  /// No description provided for @scheduled_created.
  ///
  /// In es, this message translates to:
  /// **'Programado creado.'**
  String get scheduled_created;

  /// No description provided for @scheduled_day.
  ///
  /// In es, this message translates to:
  /// **'Día {day}'**
  String scheduled_day(Object day);

  /// No description provided for @scheduled_dayAmount.
  ///
  /// In es, this message translates to:
  /// **'Día {day} · {amount}'**
  String scheduled_dayAmount(Object day, Object amount);

  /// No description provided for @scheduled_dayHelper.
  ///
  /// In es, this message translates to:
  /// **'Día del mes en que se espera el movimiento'**
  String get scheduled_dayHelper;

  /// No description provided for @scheduled_dayLabel.
  ///
  /// In es, this message translates to:
  /// **'Día'**
  String get scheduled_dayLabel;

  /// No description provided for @scheduled_dayRangeError.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un día entre 1 y 31.'**
  String get scheduled_dayRangeError;

  /// No description provided for @scheduled_deactivate.
  ///
  /// In es, this message translates to:
  /// **'Desactivar'**
  String get scheduled_deactivate;

  /// No description provided for @scheduled_deactivated.
  ///
  /// In es, this message translates to:
  /// **'Programado desactivado.'**
  String get scheduled_deactivated;

  /// No description provided for @scheduled_deleteMessage.
  ///
  /// In es, this message translates to:
  /// **'Se quitará de los pendientes. Los movimientos ya registrados se conservarán.'**
  String get scheduled_deleteMessage;

  /// No description provided for @scheduled_deleteTitle.
  ///
  /// In es, this message translates to:
  /// **'Eliminar \"{name}\"'**
  String scheduled_deleteTitle(Object name);

  /// No description provided for @scheduled_deleted.
  ///
  /// In es, this message translates to:
  /// **'Programado eliminado.'**
  String get scheduled_deleted;

  /// No description provided for @scheduled_descriptionHint.
  ///
  /// In es, this message translates to:
  /// **'Por defecto: {name}'**
  String scheduled_descriptionHint(Object name);

  /// No description provided for @scheduled_descriptionOptional.
  ///
  /// In es, this message translates to:
  /// **'Descripción (opcional)'**
  String get scheduled_descriptionOptional;

  /// No description provided for @scheduled_editTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar programado'**
  String get scheduled_editTitle;

  /// No description provided for @scheduled_emptyFixedExpenses.
  ///
  /// In es, this message translates to:
  /// **'Sin gastos fijos programados'**
  String get scheduled_emptyFixedExpenses;

  /// No description provided for @scheduled_emptyHint.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Nuevo\" para agregar uno.'**
  String get scheduled_emptyHint;

  /// No description provided for @scheduled_emptyIncome.
  ///
  /// In es, this message translates to:
  /// **'Sin ingresos programados'**
  String get scheduled_emptyIncome;

  /// No description provided for @scheduled_emptyInstallments.
  ///
  /// In es, this message translates to:
  /// **'Sin compras en cuotas'**
  String get scheduled_emptyInstallments;

  /// No description provided for @scheduled_inactive.
  ///
  /// In es, this message translates to:
  /// **'Inactivo'**
  String get scheduled_inactive;

  /// No description provided for @scheduled_incomeRegistered.
  ///
  /// In es, this message translates to:
  /// **'Ingreso registrado: {name}.'**
  String scheduled_incomeRegistered(Object name);

  /// No description provided for @scheduled_installmentDetail.
  ///
  /// In es, this message translates to:
  /// **'{paid}/{total} cuotas · {amount} c/u'**
  String scheduled_installmentDetail(Object paid, Object total, Object amount);

  /// No description provided for @scheduled_installmentOf.
  ///
  /// In es, this message translates to:
  /// **'Cuota {current} de {total}'**
  String scheduled_installmentOf(Object current, Object total);

  /// No description provided for @scheduled_installmentPaid.
  ///
  /// In es, this message translates to:
  /// **'Cuota {number} pagada: {name}.'**
  String scheduled_installmentPaid(Object number, Object name);

  /// No description provided for @scheduled_installmentsCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 cuota} other{{count} cuotas}}'**
  String scheduled_installmentsCount(int count);

  /// No description provided for @scheduled_invalidAmount.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un monto válido mayor que cero.'**
  String get scheduled_invalidAmount;

  /// No description provided for @scheduled_invalidDay.
  ///
  /// In es, this message translates to:
  /// **'El día debe estar entre 1 y 31.'**
  String get scheduled_invalidDay;

  /// No description provided for @scheduled_invalidInstallments.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un total de cuotas mayor que cero.'**
  String get scheduled_invalidInstallments;

  /// No description provided for @scheduled_monthSkipped.
  ///
  /// In es, this message translates to:
  /// **'Mes omitido: {name}.'**
  String scheduled_monthSkipped(Object name);

  /// No description provided for @scheduled_nameHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. Sueldo, Internet, Nevera...'**
  String get scheduled_nameHint;

  /// No description provided for @scheduled_nameRequired.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un nombre.'**
  String get scheduled_nameRequired;

  /// No description provided for @scheduled_new.
  ///
  /// In es, this message translates to:
  /// **'Nuevo'**
  String get scheduled_new;

  /// No description provided for @scheduled_newFixedExpenseTitle.
  ///
  /// In es, this message translates to:
  /// **'Nuevo gasto fijo'**
  String get scheduled_newFixedExpenseTitle;

  /// No description provided for @scheduled_newIncomeTitle.
  ///
  /// In es, this message translates to:
  /// **'Nuevo ingreso programado'**
  String get scheduled_newIncomeTitle;

  /// No description provided for @scheduled_newInstallmentTitle.
  ///
  /// In es, this message translates to:
  /// **'Nueva compra en cuotas'**
  String get scheduled_newInstallmentTitle;

  /// No description provided for @scheduled_noAccount.
  ///
  /// In es, this message translates to:
  /// **'Sin cuenta'**
  String get scheduled_noAccount;

  /// No description provided for @scheduled_noActiveInstallments.
  ///
  /// In es, this message translates to:
  /// **'Sin cuotas activas'**
  String get scheduled_noActiveInstallments;

  /// No description provided for @scheduled_noCategory.
  ///
  /// In es, this message translates to:
  /// **'Sin categoría'**
  String get scheduled_noCategory;

  /// No description provided for @scheduled_noPending.
  ///
  /// In es, this message translates to:
  /// **'Sin pendientes este mes'**
  String get scheduled_noPending;

  /// No description provided for @scheduled_overdue.
  ///
  /// In es, this message translates to:
  /// **'vencido'**
  String get scheduled_overdue;

  /// No description provided for @scheduled_payInstallment.
  ///
  /// In es, this message translates to:
  /// **'Pagar cuota {number}'**
  String scheduled_payInstallment(Object number);

  /// No description provided for @scheduled_paymentRegistered.
  ///
  /// In es, this message translates to:
  /// **'Pago registrado: {name}.'**
  String scheduled_paymentRegistered(Object name);

  /// No description provided for @scheduled_pendingExpenseDetail.
  ///
  /// In es, this message translates to:
  /// **'Día {day} · Gasto fijo · {amount}'**
  String scheduled_pendingExpenseDetail(Object day, Object amount);

  /// No description provided for @scheduled_pendingIncomeDetail.
  ///
  /// In es, this message translates to:
  /// **'Día {day} · Ingreso · {amount}'**
  String scheduled_pendingIncomeDetail(Object day, Object amount);

  /// No description provided for @scheduled_pendingThisMonth.
  ///
  /// In es, this message translates to:
  /// **'Pendientes del mes'**
  String get scheduled_pendingThisMonth;

  /// No description provided for @scheduled_perUnitAmount.
  ///
  /// In es, this message translates to:
  /// **'{amount} c/u'**
  String scheduled_perUnitAmount(Object amount);

  /// No description provided for @scheduled_remainingAmount.
  ///
  /// In es, this message translates to:
  /// **'Faltan {amount}'**
  String scheduled_remainingAmount(Object amount);

  /// No description provided for @scheduled_saveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el programado. Inténtalo de nuevo.'**
  String get scheduled_saveError;

  /// No description provided for @scheduled_skipExpenseConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿No se pagó \"{name}\" este mes? Se marcará el período como omitido sin afectar tu saldo.'**
  String scheduled_skipExpenseConfirm(Object name);

  /// No description provided for @scheduled_skipExpenseHint.
  ///
  /// In es, this message translates to:
  /// **'no se pagó este mes'**
  String get scheduled_skipExpenseHint;

  /// No description provided for @scheduled_skipIncomeConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿No se recibió \"{name}\" este mes? Se marcará el período como omitido sin afectar tu saldo.'**
  String scheduled_skipIncomeConfirm(Object name);

  /// No description provided for @scheduled_skipIncomeHint.
  ///
  /// In es, this message translates to:
  /// **'no se recibió este mes'**
  String get scheduled_skipIncomeHint;

  /// No description provided for @scheduled_skipThisMonth.
  ///
  /// In es, this message translates to:
  /// **'Saltar este mes'**
  String get scheduled_skipThisMonth;

  /// No description provided for @scheduled_startDate.
  ///
  /// In es, this message translates to:
  /// **'Fecha de inicio'**
  String get scheduled_startDate;

  /// No description provided for @scheduled_tabFixedExpenses.
  ///
  /// In es, this message translates to:
  /// **'Fijos'**
  String get scheduled_tabFixedExpenses;

  /// No description provided for @scheduled_tabIncome.
  ///
  /// In es, this message translates to:
  /// **'Ingresos'**
  String get scheduled_tabIncome;

  /// No description provided for @scheduled_tabInstallments.
  ///
  /// In es, this message translates to:
  /// **'Cuotas'**
  String get scheduled_tabInstallments;

  /// No description provided for @scheduled_title.
  ///
  /// In es, this message translates to:
  /// **'Programados'**
  String get scheduled_title;

  /// No description provided for @scheduled_totalInstallmentsHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. 12'**
  String get scheduled_totalInstallmentsHint;

  /// No description provided for @scheduled_totalInstallmentsLabel.
  ///
  /// In es, this message translates to:
  /// **'Total de cuotas'**
  String get scheduled_totalInstallmentsLabel;

  /// No description provided for @scheduled_undo.
  ///
  /// In es, this message translates to:
  /// **'Deshacer'**
  String get scheduled_undo;

  /// No description provided for @scheduled_updated.
  ///
  /// In es, this message translates to:
  /// **'Programado actualizado.'**
  String get scheduled_updated;

  /// No description provided for @shipments_address.
  ///
  /// In es, this message translates to:
  /// **'Dirección'**
  String get shipments_address;

  /// No description provided for @shipments_associatedSale.
  ///
  /// In es, this message translates to:
  /// **'Venta asociada'**
  String get shipments_associatedSale;

  /// No description provided for @shipments_carrier.
  ///
  /// In es, this message translates to:
  /// **'Transportista'**
  String get shipments_carrier;

  /// No description provided for @shipments_carrierHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. MRW, Zoom, DHL'**
  String get shipments_carrierHint;

  /// No description provided for @shipments_cost.
  ///
  /// In es, this message translates to:
  /// **'Costo del envío'**
  String get shipments_cost;

  /// No description provided for @shipments_costInfo.
  ///
  /// In es, this message translates to:
  /// **'El costo de envío es informativo. Si querés registrarlo como gasto, agregalo manualmente en Movimientos.'**
  String get shipments_costInfo;

  /// No description provided for @shipments_created.
  ///
  /// In es, this message translates to:
  /// **'Envío creado'**
  String get shipments_created;

  /// No description provided for @shipments_deleteAction.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get shipments_deleteAction;

  /// No description provided for @shipments_deleteConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar el envío de {carrier} para \"{recipient}\"?'**
  String shipments_deleteConfirm(Object carrier, Object recipient);

  /// No description provided for @shipments_deleteTitle.
  ///
  /// In es, this message translates to:
  /// **'Borrar envío'**
  String get shipments_deleteTitle;

  /// No description provided for @shipments_deleted.
  ///
  /// In es, this message translates to:
  /// **'Envío borrado.'**
  String get shipments_deleted;

  /// No description provided for @shipments_emptyFilteredHint.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otro filtro o búsqueda.'**
  String get shipments_emptyFilteredHint;

  /// No description provided for @shipments_emptyHint.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Nuevo envío\" para registrar el primero.'**
  String get shipments_emptyHint;

  /// No description provided for @shipments_emptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay envíos'**
  String get shipments_emptyTitle;

  /// No description provided for @shipments_errorAddress.
  ///
  /// In es, this message translates to:
  /// **'Ingresa la dirección de entrega.'**
  String get shipments_errorAddress;

  /// No description provided for @shipments_errorCarrier.
  ///
  /// In es, this message translates to:
  /// **'Ingresa el transportista.'**
  String get shipments_errorCarrier;

  /// No description provided for @shipments_errorInvalidCost.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un costo de envío válido.'**
  String get shipments_errorInvalidCost;

  /// No description provided for @shipments_errorNegativeCost.
  ///
  /// In es, this message translates to:
  /// **'El costo del envío no puede ser negativo.'**
  String get shipments_errorNegativeCost;

  /// No description provided for @shipments_errorRecipient.
  ///
  /// In es, this message translates to:
  /// **'Ingresa el nombre del destinatario.'**
  String get shipments_errorRecipient;

  /// No description provided for @shipments_errorSave.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el envío.'**
  String get shipments_errorSave;

  /// No description provided for @shipments_estimatedDate.
  ///
  /// In es, this message translates to:
  /// **'Fecha estimada: {date}'**
  String shipments_estimatedDate(Object date);

  /// No description provided for @shipments_estimatedDateOptional.
  ///
  /// In es, this message translates to:
  /// **'Fecha estimada de entrega (opcional)'**
  String get shipments_estimatedDateOptional;

  /// No description provided for @shipments_estimatedOn.
  ///
  /// In es, this message translates to:
  /// **'Est: {date}'**
  String shipments_estimatedOn(Object date);

  /// No description provided for @shipments_filterAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get shipments_filterAll;

  /// No description provided for @shipments_filterDelivered.
  ///
  /// In es, this message translates to:
  /// **'Entregados'**
  String get shipments_filterDelivered;

  /// No description provided for @shipments_filterFailed.
  ///
  /// In es, this message translates to:
  /// **'Fallidos'**
  String get shipments_filterFailed;

  /// No description provided for @shipments_filterInTransit.
  ///
  /// In es, this message translates to:
  /// **'En tránsito'**
  String get shipments_filterInTransit;

  /// No description provided for @shipments_filterPending.
  ///
  /// In es, this message translates to:
  /// **'Pendientes'**
  String get shipments_filterPending;

  /// No description provided for @shipments_isPaid.
  ///
  /// In es, this message translates to:
  /// **'¿Pagado?'**
  String get shipments_isPaid;

  /// No description provided for @shipments_linkedToSale.
  ///
  /// In es, this message translates to:
  /// **'Asociado a venta'**
  String get shipments_linkedToSale;

  /// No description provided for @shipments_monthApr.
  ///
  /// In es, this message translates to:
  /// **'abr'**
  String get shipments_monthApr;

  /// No description provided for @shipments_monthAug.
  ///
  /// In es, this message translates to:
  /// **'ago'**
  String get shipments_monthAug;

  /// No description provided for @shipments_monthDec.
  ///
  /// In es, this message translates to:
  /// **'dic'**
  String get shipments_monthDec;

  /// No description provided for @shipments_monthFeb.
  ///
  /// In es, this message translates to:
  /// **'feb'**
  String get shipments_monthFeb;

  /// No description provided for @shipments_monthJan.
  ///
  /// In es, this message translates to:
  /// **'ene'**
  String get shipments_monthJan;

  /// No description provided for @shipments_monthJul.
  ///
  /// In es, this message translates to:
  /// **'jul'**
  String get shipments_monthJul;

  /// No description provided for @shipments_monthJun.
  ///
  /// In es, this message translates to:
  /// **'jun'**
  String get shipments_monthJun;

  /// No description provided for @shipments_monthMar.
  ///
  /// In es, this message translates to:
  /// **'mar'**
  String get shipments_monthMar;

  /// No description provided for @shipments_monthMay.
  ///
  /// In es, this message translates to:
  /// **'may'**
  String get shipments_monthMay;

  /// No description provided for @shipments_monthNov.
  ///
  /// In es, this message translates to:
  /// **'nov'**
  String get shipments_monthNov;

  /// No description provided for @shipments_monthOct.
  ///
  /// In es, this message translates to:
  /// **'oct'**
  String get shipments_monthOct;

  /// No description provided for @shipments_monthSep.
  ///
  /// In es, this message translates to:
  /// **'sep'**
  String get shipments_monthSep;

  /// No description provided for @shipments_new.
  ///
  /// In es, this message translates to:
  /// **'Nuevo envío'**
  String get shipments_new;

  /// No description provided for @shipments_noAssociatedSale.
  ///
  /// In es, this message translates to:
  /// **'Sin venta asociada'**
  String get shipments_noAssociatedSale;

  /// No description provided for @shipments_noCustomer.
  ///
  /// In es, this message translates to:
  /// **'Sin cliente'**
  String get shipments_noCustomer;

  /// No description provided for @shipments_other.
  ///
  /// In es, this message translates to:
  /// **'Otro.'**
  String get shipments_other;

  /// No description provided for @shipments_paid.
  ///
  /// In es, this message translates to:
  /// **'Pagado'**
  String get shipments_paid;

  /// No description provided for @shipments_recipientName.
  ///
  /// In es, this message translates to:
  /// **'Nombre del destinatario'**
  String get shipments_recipientName;

  /// No description provided for @shipments_removeDate.
  ///
  /// In es, this message translates to:
  /// **'Quitar fecha'**
  String get shipments_removeDate;

  /// No description provided for @shipments_saleOption.
  ///
  /// In es, this message translates to:
  /// **'Venta {day} {month}'**
  String shipments_saleOption(Object day, Object month);

  /// No description provided for @shipments_searchHint.
  ///
  /// In es, this message translates to:
  /// **'Tracking, transportista o destinatario'**
  String get shipments_searchHint;

  /// No description provided for @shipments_searchLabel.
  ///
  /// In es, this message translates to:
  /// **'Buscar envío'**
  String get shipments_searchLabel;

  /// No description provided for @shipments_shippedOn.
  ///
  /// In es, this message translates to:
  /// **'Enviado: {date}'**
  String shipments_shippedOn(Object date);

  /// No description provided for @shipments_statusDelivered.
  ///
  /// In es, this message translates to:
  /// **'Entregado'**
  String get shipments_statusDelivered;

  /// No description provided for @shipments_statusFailed.
  ///
  /// In es, this message translates to:
  /// **'Fallido'**
  String get shipments_statusFailed;

  /// No description provided for @shipments_statusInTransit.
  ///
  /// In es, this message translates to:
  /// **'En tránsito'**
  String get shipments_statusInTransit;

  /// No description provided for @shipments_statusPending.
  ///
  /// In es, this message translates to:
  /// **'Pendiente'**
  String get shipments_statusPending;

  /// No description provided for @shipments_statusPickedUp.
  ///
  /// In es, this message translates to:
  /// **'Recogido'**
  String get shipments_statusPickedUp;

  /// No description provided for @shipments_statusReturned.
  ///
  /// In es, this message translates to:
  /// **'Devuelto'**
  String get shipments_statusReturned;

  /// No description provided for @shipments_title.
  ///
  /// In es, this message translates to:
  /// **'Envíos'**
  String get shipments_title;

  /// No description provided for @shipments_trackingHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. ABC123'**
  String get shipments_trackingHint;

  /// No description provided for @shipments_trackingNumber.
  ///
  /// In es, this message translates to:
  /// **'Número de seguimiento'**
  String get shipments_trackingNumber;

  /// No description provided for @shipments_undo.
  ///
  /// In es, this message translates to:
  /// **'Deshacer'**
  String get shipments_undo;

  /// No description provided for @shipments_unpaid.
  ///
  /// In es, this message translates to:
  /// **'Pendiente'**
  String get shipments_unpaid;

  /// No description provided for @navHome.
  ///
  /// In es, this message translates to:
  /// **'Inicio'**
  String get navHome;

  /// No description provided for @navSettings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get navSettings;

  /// No description provided for @commonProfileLockedShare.
  ///
  /// In es, this message translates to:
  /// **'Debes desbloquear un perfil para compartir el resumen.'**
  String get commonProfileLockedShare;

  /// No description provided for @commonNote.
  ///
  /// In es, this message translates to:
  /// **'Nota'**
  String get commonNote;

  /// No description provided for @commonUndo.
  ///
  /// In es, this message translates to:
  /// **'Deshacer'**
  String get commonUndo;

  /// No description provided for @commonRegistering.
  ///
  /// In es, this message translates to:
  /// **'Registrando...'**
  String get commonRegistering;

  /// No description provided for @commonProduct.
  ///
  /// In es, this message translates to:
  /// **'Producto'**
  String get commonProduct;

  /// No description provided for @commonNoteOptional.
  ///
  /// In es, this message translates to:
  /// **'Nota (opcional)'**
  String get commonNoteOptional;

  /// No description provided for @commonTryAgain.
  ///
  /// In es, this message translates to:
  /// **'Intenta de nuevo.'**
  String get commonTryAgain;

  /// No description provided for @customers_title.
  ///
  /// In es, this message translates to:
  /// **'Clientes'**
  String get customers_title;

  /// No description provided for @customers_deleteTitle.
  ///
  /// In es, this message translates to:
  /// **'Borrar cliente'**
  String get customers_deleteTitle;

  /// No description provided for @customers_deleteMessage.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar a \"{name}\"?'**
  String customers_deleteMessage(Object name);

  /// No description provided for @customers_deleteAction.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get customers_deleteAction;

  /// No description provided for @customers_deleted.
  ///
  /// In es, this message translates to:
  /// **'Cliente borrado.'**
  String get customers_deleted;

  /// No description provided for @customers_activate.
  ///
  /// In es, this message translates to:
  /// **'Activar'**
  String get customers_activate;

  /// No description provided for @customers_deactivate.
  ///
  /// In es, this message translates to:
  /// **'Desactivar'**
  String get customers_deactivate;

  /// No description provided for @customers_activated.
  ///
  /// In es, this message translates to:
  /// **'Cliente activado.'**
  String get customers_activated;

  /// No description provided for @customers_deactivated.
  ///
  /// In es, this message translates to:
  /// **'Cliente desactivado.'**
  String get customers_deactivated;

  /// No description provided for @customers_searchLabel.
  ///
  /// In es, this message translates to:
  /// **'Buscar cliente'**
  String get customers_searchLabel;

  /// No description provided for @customers_searchHint.
  ///
  /// In es, this message translates to:
  /// **'Nombre, teléfono o email'**
  String get customers_searchHint;

  /// No description provided for @customers_emptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay clientes'**
  String get customers_emptyTitle;

  /// No description provided for @customers_emptySubtitle.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Nuevo cliente\" para agregar el primero.'**
  String get customers_emptySubtitle;

  /// No description provided for @customers_emptySearchSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otro término de búsqueda.'**
  String get customers_emptySearchSubtitle;

  /// No description provided for @customers_inactive.
  ///
  /// In es, this message translates to:
  /// **'Inactivo'**
  String get customers_inactive;

  /// No description provided for @customers_saveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el cliente.'**
  String get customers_saveError;

  /// No description provided for @customers_editTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar cliente'**
  String get customers_editTitle;

  /// No description provided for @customers_nameRequired.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un nombre para el cliente.'**
  String get customers_nameRequired;

  /// No description provided for @customers_phone.
  ///
  /// In es, this message translates to:
  /// **'Teléfono'**
  String get customers_phone;

  /// No description provided for @customers_email.
  ///
  /// In es, this message translates to:
  /// **'Email'**
  String get customers_email;

  /// No description provided for @customers_emailInvalid.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un email válido.'**
  String get customers_emailInvalid;

  /// No description provided for @customers_active.
  ///
  /// In es, this message translates to:
  /// **'Activo'**
  String get customers_active;

  /// No description provided for @debtDetail_paymentRegistered.
  ///
  /// In es, this message translates to:
  /// **'Pago registrado.'**
  String get debtDetail_paymentRegistered;

  /// No description provided for @debtDetail_deletePaymentTitle.
  ///
  /// In es, this message translates to:
  /// **'Eliminar pago'**
  String get debtDetail_deletePaymentTitle;

  /// No description provided for @debtDetail_deletePaymentConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar este pago de la deuda?'**
  String get debtDetail_deletePaymentConfirm;

  /// No description provided for @debtDetail_paymentDeleted.
  ///
  /// In es, this message translates to:
  /// **'Pago eliminado.'**
  String get debtDetail_paymentDeleted;

  /// No description provided for @debtDetail_notFound.
  ///
  /// In es, this message translates to:
  /// **'Deuda no encontrada.'**
  String get debtDetail_notFound;

  /// No description provided for @debtDetail_editTooltip.
  ///
  /// In es, this message translates to:
  /// **'Editar deuda'**
  String get debtDetail_editTooltip;

  /// No description provided for @debtDetail_registerPayment.
  ///
  /// In es, this message translates to:
  /// **'Registrar pago'**
  String get debtDetail_registerPayment;

  /// No description provided for @debtDetail_paymentsTitle.
  ///
  /// In es, this message translates to:
  /// **'Pagos registrados'**
  String get debtDetail_paymentsTitle;

  /// No description provided for @debtDetail_paymentsLoadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron cargar los pagos.'**
  String get debtDetail_paymentsLoadError;

  /// No description provided for @debtDetail_noPaymentsTitle.
  ///
  /// In es, this message translates to:
  /// **'Sin pagos registrados'**
  String get debtDetail_noPaymentsTitle;

  /// No description provided for @debtDetail_noPaymentsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Registra tu primer pago para reducir la deuda.'**
  String get debtDetail_noPaymentsSubtitle;

  /// No description provided for @debtDetail_progressTitle.
  ///
  /// In es, this message translates to:
  /// **'Avance de la deuda'**
  String get debtDetail_progressTitle;

  /// No description provided for @debtDetail_noBalance.
  ///
  /// In es, this message translates to:
  /// **'Sin saldo pendiente'**
  String get debtDetail_noBalance;

  /// No description provided for @debtDetail_dueDateLabel.
  ///
  /// In es, this message translates to:
  /// **'Vencimiento'**
  String get debtDetail_dueDateLabel;

  /// No description provided for @debtDetail_dueDateStatus.
  ///
  /// In es, this message translates to:
  /// **'{date} · {status}'**
  String debtDetail_dueDateStatus(Object date, Object status);

  /// No description provided for @debtDetail_paymentFallback.
  ///
  /// In es, this message translates to:
  /// **'Pago'**
  String get debtDetail_paymentFallback;

  /// No description provided for @debtDetail_paymentLinked.
  ///
  /// In es, this message translates to:
  /// **'{date} · Movimiento vinculado'**
  String debtDetail_paymentLinked(Object date);

  /// No description provided for @debtDetail_deletePaymentTooltip.
  ///
  /// In es, this message translates to:
  /// **'Eliminar pago'**
  String get debtDetail_deletePaymentTooltip;

  /// No description provided for @debtForm_invalidAmount.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un monto principal válido.'**
  String get debtForm_invalidAmount;

  /// No description provided for @debtForm_saveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar la deuda.'**
  String get debtForm_saveError;

  /// No description provided for @debtForm_newTitle.
  ///
  /// In es, this message translates to:
  /// **'Nueva deuda'**
  String get debtForm_newTitle;

  /// No description provided for @debtForm_editTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar deuda'**
  String get debtForm_editTitle;

  /// No description provided for @debtForm_counterparty.
  ///
  /// In es, this message translates to:
  /// **'Contraparte'**
  String get debtForm_counterparty;

  /// No description provided for @debtForm_counterpartyHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. Juan Pérez o banco'**
  String get debtForm_counterpartyHint;

  /// No description provided for @debtForm_counterpartyRequired.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un nombre para la deuda.'**
  String get debtForm_counterpartyRequired;

  /// No description provided for @debtForm_principalLabel.
  ///
  /// In es, this message translates to:
  /// **'Monto principal'**
  String get debtForm_principalLabel;

  /// No description provided for @debtForm_dueDateLabel.
  ///
  /// In es, this message translates to:
  /// **'Fecha de vencimiento'**
  String get debtForm_dueDateLabel;

  /// No description provided for @debtForm_noDueDate.
  ///
  /// In es, this message translates to:
  /// **'Sin vencimiento'**
  String get debtForm_noDueDate;

  /// No description provided for @debtForm_pickDate.
  ///
  /// In es, this message translates to:
  /// **'Elegir fecha'**
  String get debtForm_pickDate;

  /// No description provided for @debtForm_removeDueDate.
  ///
  /// In es, this message translates to:
  /// **'Quitar vencimiento'**
  String get debtForm_removeDueDate;

  /// No description provided for @debtForm_notesOptional.
  ///
  /// In es, this message translates to:
  /// **'Notas (opcional)'**
  String get debtForm_notesOptional;

  /// No description provided for @debtForm_active.
  ///
  /// In es, this message translates to:
  /// **'Deuda activa'**
  String get debtForm_active;

  /// No description provided for @debtForm_activeHelper.
  ///
  /// In es, this message translates to:
  /// **'Las deudas inactivas no se muestran en el resumen'**
  String get debtForm_activeHelper;

  /// No description provided for @debtPayment_invalidAmount.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un monto válido.'**
  String get debtPayment_invalidAmount;

  /// No description provided for @debtPayment_saveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo registrar el pago.'**
  String get debtPayment_saveError;

  /// No description provided for @debtPayment_newTitle.
  ///
  /// In es, this message translates to:
  /// **'Nuevo pago'**
  String get debtPayment_newTitle;

  /// No description provided for @debtPayment_amountLabel.
  ///
  /// In es, this message translates to:
  /// **'Monto del pago'**
  String get debtPayment_amountLabel;

  /// No description provided for @debtPayment_linkLabel.
  ///
  /// In es, this message translates to:
  /// **'Vincular a un movimiento (opcional)'**
  String get debtPayment_linkLabel;

  /// No description provided for @debtPayment_noLink.
  ///
  /// In es, this message translates to:
  /// **'Sin movimiento vinculado'**
  String get debtPayment_noLink;

  /// No description provided for @debtPayment_saveButton.
  ///
  /// In es, this message translates to:
  /// **'Guardar pago'**
  String get debtPayment_saveButton;

  /// No description provided for @debts_title.
  ///
  /// In es, this message translates to:
  /// **'Deudas y préstamos'**
  String get debts_title;

  /// No description provided for @debts_new.
  ///
  /// In es, this message translates to:
  /// **'Nueva deuda'**
  String get debts_new;

  /// No description provided for @debts_deleteTitle.
  ///
  /// In es, this message translates to:
  /// **'Borrar deuda'**
  String get debts_deleteTitle;

  /// No description provided for @debts_deleteConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar la deuda con \"{name}\"? Sus pagos dejarán de mostrarse.'**
  String debts_deleteConfirm(Object name);

  /// No description provided for @debts_deleteAction.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get debts_deleteAction;

  /// No description provided for @debts_deleted.
  ///
  /// In es, this message translates to:
  /// **'Deuda borrada.'**
  String get debts_deleted;

  /// No description provided for @debts_settled.
  ///
  /// In es, this message translates to:
  /// **'Deuda saldada'**
  String get debts_settled;

  /// No description provided for @debts_activeStatus.
  ///
  /// In es, this message translates to:
  /// **'Deuda activa'**
  String get debts_activeStatus;

  /// No description provided for @debts_inactiveStatus.
  ///
  /// In es, this message translates to:
  /// **'Deuda inactiva'**
  String get debts_inactiveStatus;

  /// No description provided for @debts_deactivate.
  ///
  /// In es, this message translates to:
  /// **'Desactivar'**
  String get debts_deactivate;

  /// No description provided for @debts_activate.
  ///
  /// In es, this message translates to:
  /// **'Activar'**
  String get debts_activate;

  /// No description provided for @debts_deactivated.
  ///
  /// In es, this message translates to:
  /// **'Deuda desactivada.'**
  String get debts_deactivated;

  /// No description provided for @debts_activated.
  ///
  /// In es, this message translates to:
  /// **'Deuda activada.'**
  String get debts_activated;

  /// No description provided for @debts_filterAll.
  ///
  /// In es, this message translates to:
  /// **'Todas'**
  String get debts_filterAll;

  /// No description provided for @debts_owedToMe.
  ///
  /// In es, this message translates to:
  /// **'Me deben'**
  String get debts_owedToMe;

  /// No description provided for @debts_iOwe.
  ///
  /// In es, this message translates to:
  /// **'Debo'**
  String get debts_iOwe;

  /// No description provided for @debts_emptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no tienes deudas registradas'**
  String get debts_emptyTitle;

  /// No description provided for @debts_emptySubtitle.
  ///
  /// In es, this message translates to:
  /// **'Registra lo que te deben o lo que debes para llevar el control.'**
  String get debts_emptySubtitle;

  /// No description provided for @debts_emptyFiltered.
  ///
  /// In es, this message translates to:
  /// **'No hay deudas en esta categoría'**
  String get debts_emptyFiltered;

  /// No description provided for @debts_summaryTitle.
  ///
  /// In es, this message translates to:
  /// **'Resumen de deudas'**
  String get debts_summaryTitle;

  /// No description provided for @debts_summaryCounts.
  ///
  /// In es, this message translates to:
  /// **'{active, plural, =1{1 deuda activa} other{{active} deudas activas}} · {overdue, plural, =1{1 vencida} other{{overdue} vencidas}}'**
  String debts_summaryCounts(int active, int overdue);

  /// No description provided for @debts_inactiveChip.
  ///
  /// In es, this message translates to:
  /// **'Inactiva'**
  String get debts_inactiveChip;

  /// No description provided for @debts_paidChip.
  ///
  /// In es, this message translates to:
  /// **'Pagada'**
  String get debts_paidChip;

  /// No description provided for @debts_overdueChip.
  ///
  /// In es, this message translates to:
  /// **'Vencida'**
  String get debts_overdueChip;

  /// No description provided for @debts_paidOfTotal.
  ///
  /// In es, this message translates to:
  /// **'Pagado {paid} / {total}'**
  String debts_paidOfTotal(Object paid, Object total);

  /// No description provided for @debts_remaining.
  ///
  /// In es, this message translates to:
  /// **'Falta {amount}'**
  String debts_remaining(Object amount);

  /// No description provided for @debts_dueDate.
  ///
  /// In es, this message translates to:
  /// **'Vencimiento: {date}'**
  String debts_dueDate(Object date);

  /// No description provided for @debts_dueDateWithStatus.
  ///
  /// In es, this message translates to:
  /// **'Vencimiento: {date} · {status}'**
  String debts_dueDateWithStatus(Object date, Object status);

  /// No description provided for @debts_daysRemaining.
  ///
  /// In es, this message translates to:
  /// **'{days, plural, =0{Vence hoy} =1{Queda 1 día} other{Quedan {days} días}}'**
  String debts_daysRemaining(int days);

  /// No description provided for @home_business.
  ///
  /// In es, this message translates to:
  /// **'Negocio'**
  String get home_business;

  /// No description provided for @home_monthSales.
  ///
  /// In es, this message translates to:
  /// **'Ventas: {count} · {amount}'**
  String home_monthSales(Object count, Object amount);

  /// No description provided for @home_monthPurchases.
  ///
  /// In es, this message translates to:
  /// **'Compras: {count} · {amount}'**
  String home_monthPurchases(Object count, Object amount);

  /// No description provided for @home_pendingShipments.
  ///
  /// In es, this message translates to:
  /// **'Envíos pendientes: {count}'**
  String home_pendingShipments(Object count);

  /// No description provided for @home_productsActive.
  ///
  /// In es, this message translates to:
  /// **'{count} productos activos'**
  String home_productsActive(int count);

  /// No description provided for @home_lowStock.
  ///
  /// In es, this message translates to:
  /// **'{count} con bajo stock'**
  String home_lowStock(int count);

  /// No description provided for @home_savingsEmptyHint.
  ///
  /// In es, this message translates to:
  /// **'Crea metas para alcanzar tus objetivos'**
  String get home_savingsEmptyHint;

  /// No description provided for @home_andMore.
  ///
  /// In es, this message translates to:
  /// **'y {count} más'**
  String home_andMore(Object count);

  /// No description provided for @home_debtsHint.
  ///
  /// In es, this message translates to:
  /// **'Registra lo que te deben o lo que debes'**
  String get home_debtsHint;

  /// No description provided for @home_activeDebts.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 deuda activa} other{{count} deudas activas}}'**
  String home_activeDebts(int count);

  /// No description provided for @home_overdueDebts.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 vencida} other{{count} vencidas}}'**
  String home_overdueDebts(int count);

  /// No description provided for @home_remainingMoney.
  ///
  /// In es, this message translates to:
  /// **'Dinero restante'**
  String get home_remainingMoney;

  /// No description provided for @home_equivalent.
  ///
  /// In es, this message translates to:
  /// **'Equivalente: {amount}'**
  String home_equivalent(Object amount);

  /// No description provided for @home_expectedIncome.
  ///
  /// In es, this message translates to:
  /// **'Ingresos esp.'**
  String get home_expectedIncome;

  /// No description provided for @home_pendingFixed.
  ///
  /// In es, this message translates to:
  /// **'Fijos pend.'**
  String get home_pendingFixed;

  /// No description provided for @home_spent.
  ///
  /// In es, this message translates to:
  /// **'Gastado'**
  String get home_spent;

  /// No description provided for @home_inAccounts.
  ///
  /// In es, this message translates to:
  /// **'En cuentas'**
  String get home_inAccounts;

  /// No description provided for @home_categoryBudgets.
  ///
  /// In es, this message translates to:
  /// **'Presupuestos por categoría'**
  String get home_categoryBudgets;

  /// No description provided for @home_budgetItem.
  ///
  /// In es, this message translates to:
  /// **'{spent} / {budget} ({percent}%)'**
  String home_budgetItem(Object spent, Object budget, Object percent);

  /// No description provided for @home_latestTransactions.
  ///
  /// In es, this message translates to:
  /// **'Últimos movimientos'**
  String get home_latestTransactions;

  /// No description provided for @home_viewAll.
  ///
  /// In es, this message translates to:
  /// **'Ver todos'**
  String get home_viewAll;

  /// No description provided for @home_noTransactionsTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no tienes movimientos registrados'**
  String get home_noTransactionsTitle;

  /// No description provided for @home_noTransactionsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Nuevo gasto\" para agregar el primero.'**
  String get home_noTransactionsSubtitle;

  /// No description provided for @home_lockProfile.
  ///
  /// In es, this message translates to:
  /// **'Bloquear perfil'**
  String get home_lockProfile;

  /// No description provided for @saleDetail_locked.
  ///
  /// In es, this message translates to:
  /// **'Debes desbloquear un perfil para ver la venta.'**
  String get saleDetail_locked;

  /// No description provided for @saleDetail_notFound.
  ///
  /// In es, this message translates to:
  /// **'La venta seleccionada no existe.'**
  String get saleDetail_notFound;

  /// No description provided for @saleDetail_loadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar la venta.'**
  String get saleDetail_loadError;

  /// No description provided for @saleDetail_deleteError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo borrar la venta.'**
  String get saleDetail_deleteError;

  /// No description provided for @saleDetail_title.
  ///
  /// In es, this message translates to:
  /// **'Detalle de venta'**
  String get saleDetail_title;

  /// No description provided for @saleDetail_bank.
  ///
  /// In es, this message translates to:
  /// **'Banco'**
  String get saleDetail_bank;

  /// No description provided for @saleDetail_createShipment.
  ///
  /// In es, this message translates to:
  /// **'Crear envío para esta venta'**
  String get saleDetail_createShipment;

  /// No description provided for @saleDetail_noShipments.
  ///
  /// In es, this message translates to:
  /// **'Sin envíos para esta venta'**
  String get saleDetail_noShipments;

  /// No description provided for @savingsDetail_withdrawalRegistered.
  ///
  /// In es, this message translates to:
  /// **'Retiro registrado.'**
  String get savingsDetail_withdrawalRegistered;

  /// No description provided for @savingsDetail_contributionRegistered.
  ///
  /// In es, this message translates to:
  /// **'Aporte registrado.'**
  String get savingsDetail_contributionRegistered;

  /// No description provided for @savingsDetail_deleteMovementTitle.
  ///
  /// In es, this message translates to:
  /// **'Eliminar movimiento'**
  String get savingsDetail_deleteMovementTitle;

  /// No description provided for @savingsDetail_deleteWithdrawalConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar este retiro de la meta?'**
  String get savingsDetail_deleteWithdrawalConfirm;

  /// No description provided for @savingsDetail_deleteContributionConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar este aporte de la meta?'**
  String get savingsDetail_deleteContributionConfirm;

  /// No description provided for @savingsDetail_movementDeleted.
  ///
  /// In es, this message translates to:
  /// **'Movimiento eliminado.'**
  String get savingsDetail_movementDeleted;

  /// No description provided for @savingsDetail_notFound.
  ///
  /// In es, this message translates to:
  /// **'Meta de ahorro no encontrada.'**
  String get savingsDetail_notFound;

  /// No description provided for @savingsDetail_editTooltip.
  ///
  /// In es, this message translates to:
  /// **'Editar meta'**
  String get savingsDetail_editTooltip;

  /// No description provided for @savingsDetail_deleteAction.
  ///
  /// In es, this message translates to:
  /// **'Borrar meta'**
  String get savingsDetail_deleteAction;

  /// No description provided for @savingsDetail_contribute.
  ///
  /// In es, this message translates to:
  /// **'Aportar'**
  String get savingsDetail_contribute;

  /// No description provided for @savingsDetail_withdraw.
  ///
  /// In es, this message translates to:
  /// **'Retirar'**
  String get savingsDetail_withdraw;

  /// No description provided for @savingsDetail_contributionsTitle.
  ///
  /// In es, this message translates to:
  /// **'Aportes y retiros'**
  String get savingsDetail_contributionsTitle;

  /// No description provided for @savingsDetail_loadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron cargar los movimientos.'**
  String get savingsDetail_loadError;

  /// No description provided for @savingsDetail_tryAgain.
  ///
  /// In es, this message translates to:
  /// **'Intenta de nuevo.'**
  String get savingsDetail_tryAgain;

  /// No description provided for @savingsDetail_emptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Sin aportes registrados'**
  String get savingsDetail_emptyTitle;

  /// No description provided for @savingsDetail_emptySubtitle.
  ///
  /// In es, this message translates to:
  /// **'Registra tu primer aporte para avanzar hacia la meta.'**
  String get savingsDetail_emptySubtitle;

  /// No description provided for @savingsDetail_progressTitle.
  ///
  /// In es, this message translates to:
  /// **'Avance de la meta'**
  String get savingsDetail_progressTitle;

  /// No description provided for @savingsDetail_goalReached.
  ///
  /// In es, this message translates to:
  /// **'Objetivo alcanzado'**
  String get savingsDetail_goalReached;

  /// No description provided for @savingsDetail_deadlineValue.
  ///
  /// In es, this message translates to:
  /// **'{date} · {status}'**
  String savingsDetail_deadlineValue(Object date, Object status);

  /// No description provided for @savingsDetail_progressSummary.
  ///
  /// In es, this message translates to:
  /// **'{percent}% · {status}'**
  String savingsDetail_progressSummary(Object percent, Object status);

  /// No description provided for @savingsDetail_account.
  ///
  /// In es, this message translates to:
  /// **'Cuenta'**
  String get savingsDetail_account;

  /// No description provided for @savingsDetail_title.
  ///
  /// In es, this message translates to:
  /// **'Meta de ahorro'**
  String get savingsDetail_title;

  /// No description provided for @savingsSheet_invalidAmount.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un monto válido.'**
  String get savingsSheet_invalidAmount;

  /// No description provided for @savingsSheet_saveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo registrar el movimiento.'**
  String get savingsSheet_saveError;

  /// No description provided for @savingsSheet_newWithdrawal.
  ///
  /// In es, this message translates to:
  /// **'Nuevo retiro'**
  String get savingsSheet_newWithdrawal;

  /// No description provided for @savingsSheet_newContribution.
  ///
  /// In es, this message translates to:
  /// **'Nuevo aporte'**
  String get savingsSheet_newContribution;

  /// No description provided for @savingsSheet_withdrawal.
  ///
  /// In es, this message translates to:
  /// **'Retiro'**
  String get savingsSheet_withdrawal;

  /// No description provided for @savingsSheet_contribution.
  ///
  /// In es, this message translates to:
  /// **'Aporte'**
  String get savingsSheet_contribution;

  /// No description provided for @savingsSheet_amountWithdraw.
  ///
  /// In es, this message translates to:
  /// **'Monto a retirar'**
  String get savingsSheet_amountWithdraw;

  /// No description provided for @savingsSheet_amountContribution.
  ///
  /// In es, this message translates to:
  /// **'Monto del aporte'**
  String get savingsSheet_amountContribution;

  /// No description provided for @savingsSheet_registerWithdrawal.
  ///
  /// In es, this message translates to:
  /// **'Registrar retiro'**
  String get savingsSheet_registerWithdrawal;

  /// No description provided for @savingsSheet_registerContribution.
  ///
  /// In es, this message translates to:
  /// **'Registrar aporte'**
  String get savingsSheet_registerContribution;

  /// No description provided for @settings_desbloqueoBiometricoActivado.
  ///
  /// In es, this message translates to:
  /// **'Desbloqueo biométrico activado.'**
  String get settings_desbloqueoBiometricoActivado;

  /// No description provided for @settings_desbloqueoBiometricoDesactivado.
  ///
  /// In es, this message translates to:
  /// **'Desbloqueo biométrico desactivado.'**
  String get settings_desbloqueoBiometricoDesactivado;

  /// No description provided for @settings_cancelar.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get settings_cancelar;

  /// No description provided for @settings_eliminar.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get settings_eliminar;

  /// No description provided for @settings_debesDesbloquearUnPerfilParaExportarTusDatos.
  ///
  /// In es, this message translates to:
  /// **'Debes desbloquear un perfil para exportar tus datos.'**
  String get settings_debesDesbloquearUnPerfilParaExportarTusDatos;

  /// No description provided for @settings_copiaDeSeguridadArca.
  ///
  /// In es, this message translates to:
  /// **'Copia de seguridad Arca'**
  String get settings_copiaDeSeguridadArca;

  /// No description provided for @settings_archivoFinanzasListoParaCompartir.
  ///
  /// In es, this message translates to:
  /// **'Archivo .finanzas listo para compartir.'**
  String get settings_archivoFinanzasListoParaCompartir;

  /// No description provided for @settings_noSePudoExportarElArchivoFinanzas.
  ///
  /// In es, this message translates to:
  /// **'No se pudo exportar el archivo .finanzas.'**
  String get settings_noSePudoExportarElArchivoFinanzas;

  /// No description provided for @settings_noSePudoLeerElArchivoSeleccionado.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer el archivo seleccionado.'**
  String get settings_noSePudoLeerElArchivoSeleccionado;

  /// No description provided for @settings_importarFinanzas.
  ///
  /// In es, this message translates to:
  /// **'Importar .finanzas'**
  String get settings_importarFinanzas;

  /// No description provided for @settings_estoFusionaraLosDatosDelArchivoConLosActuales.
  ///
  /// In es, this message translates to:
  /// **'Esto fusionará los datos del archivo con los actuales. '**
  String get settings_estoFusionaraLosDatosDelArchivoConLosActuales;

  /// No description provided for @settings_lasEntradasMasRecientesDelArchivoSobreescribiran.
  ///
  /// In es, this message translates to:
  /// **'Las entradas más recientes del archivo sobreescribirán las tuyas '**
  String get settings_lasEntradasMasRecientesDelArchivoSobreescribiran;

  /// No description provided for @settings_porUuidContinuar.
  ///
  /// In es, this message translates to:
  /// **'por UUID. ¿Continuar?'**
  String get settings_porUuidContinuar;

  /// No description provided for @settings_importar.
  ///
  /// In es, this message translates to:
  /// **'Importar'**
  String get settings_importar;

  /// No description provided for @settings_debesDesbloquearUnPerfilParaImportarDatos.
  ///
  /// In es, this message translates to:
  /// **'Debes desbloquear un perfil para importar datos.'**
  String get settings_debesDesbloquearUnPerfilParaImportarDatos;

  /// No description provided for @settings_importacionCompletada.
  ///
  /// In es, this message translates to:
  /// **'Importación completada'**
  String get settings_importacionCompletada;

  /// No description provided for @settings_noSePudoImportarElArchivoFinanzas.
  ///
  /// In es, this message translates to:
  /// **'No se pudo importar el archivo .finanzas.'**
  String get settings_noSePudoImportarElArchivoFinanzas;

  /// No description provided for @settings_finanzasEnExcel.
  ///
  /// In es, this message translates to:
  /// **'Finanzas en Excel'**
  String get settings_finanzasEnExcel;

  /// No description provided for @settings_archivoExcelListoParaCompartir.
  ///
  /// In es, this message translates to:
  /// **'Archivo Excel listo para compartir.'**
  String get settings_archivoExcelListoParaCompartir;

  /// No description provided for @settings_noSePudoCompartirElArchivoExcel.
  ///
  /// In es, this message translates to:
  /// **'No se pudo compartir el archivo Excel.'**
  String get settings_noSePudoCompartirElArchivoExcel;

  /// No description provided for @settings_movimientosEnCsv.
  ///
  /// In es, this message translates to:
  /// **'Movimientos en CSV'**
  String get settings_movimientosEnCsv;

  /// No description provided for @settings_archivoCsvListoParaCompartir.
  ///
  /// In es, this message translates to:
  /// **'Archivo CSV listo para compartir.'**
  String get settings_archivoCsvListoParaCompartir;

  /// No description provided for @settings_noSePudoCompartirElArchivoCsv.
  ///
  /// In es, this message translates to:
  /// **'No se pudo compartir el archivo CSV.'**
  String get settings_noSePudoCompartirElArchivoCsv;

  /// No description provided for @settings_creaAlMenosUnaCuentaActivaAntesDeImportarUnCsv.
  ///
  /// In es, this message translates to:
  /// **'Crea al menos una cuenta activa antes de importar un CSV.'**
  String get settings_creaAlMenosUnaCuentaActivaAntesDeImportarUnCsv;

  /// No description provided for @settings_importacionCsvCompletada.
  ///
  /// In es, this message translates to:
  /// **'Importación CSV completada'**
  String get settings_importacionCsvCompletada;

  /// No description provided for @settings_noSePudoImportarElArchivoCsv.
  ///
  /// In es, this message translates to:
  /// **'No se pudo importar el archivo CSV.'**
  String get settings_noSePudoImportarElArchivoCsv;

  /// No description provided for @settings_cuentaCreada.
  ///
  /// In es, this message translates to:
  /// **'Cuenta creada.'**
  String get settings_cuentaCreada;

  /// No description provided for @settings_cuentaActualizada.
  ///
  /// In es, this message translates to:
  /// **'Cuenta actualizada.'**
  String get settings_cuentaActualizada;

  /// No description provided for @settings_reconciliarCuenta.
  ///
  /// In es, this message translates to:
  /// **'Reconciliar cuenta'**
  String get settings_reconciliarCuenta;

  /// No description provided for @settings_saldoReal.
  ///
  /// In es, this message translates to:
  /// **'Saldo real'**
  String get settings_saldoReal;

  /// No description provided for @settings_ej15000.
  ///
  /// In es, this message translates to:
  /// **'Ej. 150.00'**
  String get settings_ej15000;

  /// No description provided for @settings_cuentaReconciliada.
  ///
  /// In es, this message translates to:
  /// **'Cuenta reconciliada.'**
  String get settings_cuentaReconciliada;

  /// No description provided for @settings_ingresaCuantosEurEquivalenA1Usd.
  ///
  /// In es, this message translates to:
  /// **'Ingresa cuántos EUR equivalen a 1 USD.'**
  String get settings_ingresaCuantosEurEquivalenA1Usd;

  /// No description provided for @settings_unidadesPor1Usd.
  ///
  /// In es, this message translates to:
  /// **'Unidades por 1 USD'**
  String get settings_unidadesPor1Usd;

  /// No description provided for @settings_ej092.
  ///
  /// In es, this message translates to:
  /// **'Ej. 0.92'**
  String get settings_ej092;

  /// No description provided for @settings_ej3650.
  ///
  /// In es, this message translates to:
  /// **'Ej. 36.50'**
  String get settings_ej3650;

  /// No description provided for @settings_guardar.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get settings_guardar;

  /// No description provided for @settings_tasasActualizadas.
  ///
  /// In es, this message translates to:
  /// **'Tasas actualizadas.'**
  String get settings_tasasActualizadas;

  /// No description provided for @settings_noSePudieronActualizarLasTasas.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron actualizar las tasas.'**
  String get settings_noSePudieronActualizarLasTasas;

  /// No description provided for @settings_losMovimientosHistoricosSeConservaranSinCuentaAs.
  ///
  /// In es, this message translates to:
  /// **'Los movimientos históricos se conservarán sin cuenta asociada.'**
  String get settings_losMovimientosHistoricosSeConservaranSinCuentaAs;

  /// No description provided for @settings_cuentaEliminada.
  ///
  /// In es, this message translates to:
  /// **'Cuenta eliminada.'**
  String get settings_cuentaEliminada;

  /// No description provided for @settings_categoriaCreada.
  ///
  /// In es, this message translates to:
  /// **'Categoría creada.'**
  String get settings_categoriaCreada;

  /// No description provided for @settings_categoriaActualizada.
  ///
  /// In es, this message translates to:
  /// **'Categoría actualizada.'**
  String get settings_categoriaActualizada;

  /// No description provided for @settings_lasSubcategoriasPasaranASerPrincipalesYLosMovimi.
  ///
  /// In es, this message translates to:
  /// **'Las subcategorías pasarán a ser principales y los movimientos quedarán sin categoría.'**
  String get settings_lasSubcategoriasPasaranASerPrincipalesYLosMovimi;

  /// No description provided for @settings_categoriaEliminada.
  ///
  /// In es, this message translates to:
  /// **'Categoría eliminada.'**
  String get settings_categoriaEliminada;

  /// No description provided for @settings_plantillaCreada.
  ///
  /// In es, this message translates to:
  /// **'Plantilla creada.'**
  String get settings_plantillaCreada;

  /// No description provided for @settings_plantillaActualizada.
  ///
  /// In es, this message translates to:
  /// **'Plantilla actualizada.'**
  String get settings_plantillaActualizada;

  /// No description provided for @settings_estaAccionNoEliminaLosMovimientosYaRegistrados.
  ///
  /// In es, this message translates to:
  /// **'Esta acción no elimina los movimientos ya registrados.'**
  String get settings_estaAccionNoEliminaLosMovimientosYaRegistrados;

  /// No description provided for @settings_plantillaEliminada.
  ///
  /// In es, this message translates to:
  /// **'Plantilla eliminada.'**
  String get settings_plantillaEliminada;

  /// No description provided for @settings_ingresaUnPresupuestoValidoMayorQueCero.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un presupuesto válido mayor que cero.'**
  String get settings_ingresaUnPresupuestoValidoMayorQueCero;

  /// No description provided for @settings_alertasInteligentesActivadas.
  ///
  /// In es, this message translates to:
  /// **'Alertas inteligentes activadas.'**
  String get settings_alertasInteligentesActivadas;

  /// No description provided for @settings_alertasInteligentesDesactivadas.
  ///
  /// In es, this message translates to:
  /// **'Alertas inteligentes desactivadas.'**
  String get settings_alertasInteligentesDesactivadas;

  /// No description provided for @settings_noSeConcedioElPermisoDeNotificacionesActivaloEnL.
  ///
  /// In es, this message translates to:
  /// **'No se concedió el permiso de notificaciones. Actívalo en los ajustes del sistema.'**
  String get settings_noSeConcedioElPermisoDeNotificacionesActivaloEnL;

  /// No description provided for @settings_notificacionesDeVencimientoActivadas.
  ///
  /// In es, this message translates to:
  /// **'Notificaciones de vencimiento activadas.'**
  String get settings_notificacionesDeVencimientoActivadas;

  /// No description provided for @settings_notificacionesDeVencimientoDesactivadas.
  ///
  /// In es, this message translates to:
  /// **'Notificaciones de vencimiento desactivadas.'**
  String get settings_notificacionesDeVencimientoDesactivadas;

  /// No description provided for @settings_noSePudoActualizarLaPreferenciaDeNotificaciones.
  ///
  /// In es, this message translates to:
  /// **'No se pudo actualizar la preferencia de notificaciones.'**
  String get settings_noSePudoActualizarLaPreferenciaDeNotificaciones;

  /// No description provided for @settings_datosDelNegocio.
  ///
  /// In es, this message translates to:
  /// **'Datos del negocio'**
  String get settings_datosDelNegocio;

  /// No description provided for @settings_nombreComercial.
  ///
  /// In es, this message translates to:
  /// **'Nombre comercial'**
  String get settings_nombreComercial;

  /// No description provided for @settings_datosDelNegocioActualizados.
  ///
  /// In es, this message translates to:
  /// **'Datos del negocio actualizados.'**
  String get settings_datosDelNegocioActualizados;

  /// No description provided for @settings_codigoDeRecuperacion.
  ///
  /// In es, this message translates to:
  /// **'Código de recuperación'**
  String get settings_codigoDeRecuperacion;

  /// No description provided for @settings_codigoCopiadoAlPortapapeles.
  ///
  /// In es, this message translates to:
  /// **'Código copiado al portapapeles.'**
  String get settings_codigoCopiadoAlPortapapeles;

  /// No description provided for @settings_cerrar.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get settings_cerrar;

  /// No description provided for @settings_ajustes.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get settings_ajustes;

  /// No description provided for @settings_perfilActivo.
  ///
  /// In es, this message translates to:
  /// **'Perfil activo'**
  String get settings_perfilActivo;

  /// No description provided for @settings_sesionDesbloqueada.
  ///
  /// In es, this message translates to:
  /// **'Sesión desbloqueada'**
  String get settings_sesionDesbloqueada;

  /// No description provided for @settings_verRecuperacion.
  ///
  /// In es, this message translates to:
  /// **'Ver recuperación'**
  String get settings_verRecuperacion;

  /// No description provided for @settings_bloquearPerfil.
  ///
  /// In es, this message translates to:
  /// **'Bloquear perfil'**
  String get settings_bloquearPerfil;

  /// No description provided for @settings_negocio.
  ///
  /// In es, this message translates to:
  /// **'Negocio'**
  String get settings_negocio;

  /// No description provided for @settings_tipoEmpresa.
  ///
  /// In es, this message translates to:
  /// **'Tipo: Empresa'**
  String get settings_tipoEmpresa;

  /// No description provided for @settings_sinNombreComercialNiRifNit.
  ///
  /// In es, this message translates to:
  /// **'Sin nombre comercial ni RIF/NIT'**
  String get settings_sinNombreComercialNiRifNit;

  /// No description provided for @settings_gestionaLosClientesDeTuNegocio.
  ///
  /// In es, this message translates to:
  /// **'Gestiona los clientes de tu negocio'**
  String get settings_gestionaLosClientesDeTuNegocio;

  /// No description provided for @settings_registraVentasYConsultaTuHistorial.
  ///
  /// In es, this message translates to:
  /// **'Registra ventas y consulta tu historial'**
  String get settings_registraVentasYConsultaTuHistorial;

  /// No description provided for @settings_gestionaLosProveedoresDeTuNegocio.
  ///
  /// In es, this message translates to:
  /// **'Gestiona los proveedores de tu negocio'**
  String get settings_gestionaLosProveedoresDeTuNegocio;

  /// No description provided for @settings_registraComprasYConsultaTuHistorial.
  ///
  /// In es, this message translates to:
  /// **'Registra compras y consulta tu historial'**
  String get settings_registraComprasYConsultaTuHistorial;

  /// No description provided for @settings_envios.
  ///
  /// In es, this message translates to:
  /// **'Envíos'**
  String get settings_envios;

  /// No description provided for @settings_gestionaEnviosYSuEstadoDeEntrega.
  ///
  /// In es, this message translates to:
  /// **'Gestiona envíos y su estado de entrega'**
  String get settings_gestionaEnviosYSuEstadoDeEntrega;

  /// No description provided for @settings_reportesDeNegocio.
  ///
  /// In es, this message translates to:
  /// **'Reportes de negocio'**
  String get settings_reportesDeNegocio;

  /// No description provided for @settings_utilidadProductosTopMargenesYClientes.
  ///
  /// In es, this message translates to:
  /// **'Utilidad, productos top, márgenes y clientes'**
  String get settings_utilidadProductosTopMargenesYClientes;

  /// No description provided for @settings_cuentasYBancos.
  ///
  /// In es, this message translates to:
  /// **'Cuentas y bancos'**
  String get settings_cuentasYBancos;

  /// No description provided for @settings_agregar.
  ///
  /// In es, this message translates to:
  /// **'Agregar'**
  String get settings_agregar;

  /// No description provided for @settings_sinCuentasRegistradas.
  ///
  /// In es, this message translates to:
  /// **'Sin cuentas registradas'**
  String get settings_sinCuentasRegistradas;

  /// No description provided for @settings_editarCuenta.
  ///
  /// In es, this message translates to:
  /// **'Editar cuenta'**
  String get settings_editarCuenta;

  /// No description provided for @settings_eliminarCuenta.
  ///
  /// In es, this message translates to:
  /// **'Eliminar cuenta'**
  String get settings_eliminarCuenta;

  /// No description provided for @settings_categorias.
  ///
  /// In es, this message translates to:
  /// **'Categorías'**
  String get settings_categorias;

  /// No description provided for @settings_gastos.
  ///
  /// In es, this message translates to:
  /// **'Gastos'**
  String get settings_gastos;

  /// No description provided for @settings_ingresos.
  ///
  /// In es, this message translates to:
  /// **'Ingresos'**
  String get settings_ingresos;

  /// No description provided for @settings_sinCategoriasEnEstaSeccion.
  ///
  /// In es, this message translates to:
  /// **'Sin categorías en esta sección'**
  String get settings_sinCategoriasEnEstaSeccion;

  /// No description provided for @settings_plantillas.
  ///
  /// In es, this message translates to:
  /// **'Plantillas'**
  String get settings_plantillas;

  /// No description provided for @settings_sinPlantillasGuardadas.
  ///
  /// In es, this message translates to:
  /// **'Sin plantillas guardadas'**
  String get settings_sinPlantillasGuardadas;

  /// No description provided for @settings_creaPlantillasAquiOAlRegistrarUnMovimiento.
  ///
  /// In es, this message translates to:
  /// **'Crea plantillas aquí o al registrar un movimiento.'**
  String get settings_creaPlantillasAquiOAlRegistrarUnMovimiento;

  /// No description provided for @settings_montoLibre.
  ///
  /// In es, this message translates to:
  /// **'Monto libre'**
  String get settings_montoLibre;

  /// No description provided for @settings_editarPlantilla.
  ///
  /// In es, this message translates to:
  /// **'Editar plantilla'**
  String get settings_editarPlantilla;

  /// No description provided for @settings_eliminarPlantilla.
  ///
  /// In es, this message translates to:
  /// **'Eliminar plantilla'**
  String get settings_eliminarPlantilla;

  /// No description provided for @settings_presupuestosMensuales.
  ///
  /// In es, this message translates to:
  /// **'Presupuestos mensuales'**
  String get settings_presupuestosMensuales;

  /// No description provided for @settings_sinCategoriasDeGasto.
  ///
  /// In es, this message translates to:
  /// **'Sin categorías de gasto'**
  String get settings_sinCategoriasDeGasto;

  /// No description provided for @settings_alertasYNotificaciones.
  ///
  /// In es, this message translates to:
  /// **'Alertas y notificaciones'**
  String get settings_alertasYNotificaciones;

  /// No description provided for @settings_alertasInteligentes.
  ///
  /// In es, this message translates to:
  /// **'Alertas inteligentes'**
  String get settings_alertasInteligentes;

  /// No description provided for @settings_avisosDeAumentoDeGastoYPresupuestosExcedidos.
  ///
  /// In es, this message translates to:
  /// **'Avisos de aumento de gasto y presupuestos excedidos'**
  String get settings_avisosDeAumentoDeGastoYPresupuestosExcedidos;

  /// No description provided for @settings_notificacionesDeVencimiento.
  ///
  /// In es, this message translates to:
  /// **'Notificaciones de vencimiento'**
  String get settings_notificacionesDeVencimiento;

  /// No description provided for @settings_recordatoriosElDiaProgramadoALas900.
  ///
  /// In es, this message translates to:
  /// **'Recordatorios el día programado a las 9:00'**
  String get settings_recordatoriosElDiaProgramadoALas900;

  /// No description provided for @settings_desbloqueoBiometrico.
  ///
  /// In es, this message translates to:
  /// **'Desbloqueo biométrico'**
  String get settings_desbloqueoBiometrico;

  /// No description provided for @settings_noDisponibleEnEsteDispositivo.
  ///
  /// In es, this message translates to:
  /// **'No disponible en este dispositivo'**
  String get settings_noDisponibleEnEsteDispositivo;

  /// No description provided for @settings_usaTuHuellaOFaceIdParaDesbloquear.
  ///
  /// In es, this message translates to:
  /// **'Usa tu huella o Face ID para desbloquear'**
  String get settings_usaTuHuellaOFaceIdParaDesbloquear;

  /// No description provided for @settings_desbloqueaTuPerfilConHuellaOFaceId.
  ///
  /// In es, this message translates to:
  /// **'Desbloquea tu perfil con huella o Face ID'**
  String get settings_desbloqueaTuPerfilConHuellaOFaceId;

  /// No description provided for @settings_monedaYTasas.
  ///
  /// In es, this message translates to:
  /// **'Moneda y tasas'**
  String get settings_monedaYTasas;

  /// No description provided for @settings_monedaPreferida.
  ///
  /// In es, this message translates to:
  /// **'Moneda preferida'**
  String get settings_monedaPreferida;

  /// No description provided for @settings_bolivarVes.
  ///
  /// In es, this message translates to:
  /// **'Bolívar (VES)'**
  String get settings_bolivarVes;

  /// No description provided for @settings_euroEur.
  ///
  /// In es, this message translates to:
  /// **'Euro (EUR)'**
  String get settings_euroEur;

  /// No description provided for @settings_tasasDelBcv1UsdTasa.
  ///
  /// In es, this message translates to:
  /// **'Tasas del BCV (1 USD = tasa)'**
  String get settings_tasasDelBcv1UsdTasa;

  /// No description provided for @settings_actualizarBcv.
  ///
  /// In es, this message translates to:
  /// **'Actualizar BCV'**
  String get settings_actualizarBcv;

  /// No description provided for @settings_datosYSincronizacion.
  ///
  /// In es, this message translates to:
  /// **'Datos y sincronización'**
  String get settings_datosYSincronizacion;

  /// No description provided for @settings_exportarFinanzas.
  ///
  /// In es, this message translates to:
  /// **'Exportar .finanzas'**
  String get settings_exportarFinanzas;

  /// No description provided for @settings_copiaCifradaDeTodasTusCuentasCategoriasYMovimien.
  ///
  /// In es, this message translates to:
  /// **'Copia cifrada de todas tus cuentas, categorías y movimientos'**
  String get settings_copiaCifradaDeTodasTusCuentasCategoriasYMovimien;

  /// No description provided for @settings_fusionaLosDatosDelArchivoConLosActualesPorUuid.
  ///
  /// In es, this message translates to:
  /// **'Fusiona los datos del archivo con los actuales por UUID'**
  String get settings_fusionaLosDatosDelArchivoConLosActualesPorUuid;

  /// No description provided for @settings_enviarPorLan.
  ///
  /// In es, this message translates to:
  /// **'Enviar por LAN'**
  String get settings_enviarPorLan;

  /// No description provided for @settings_transfiereTusDatosAOtroDispositivoEnLaMismaWifi.
  ///
  /// In es, this message translates to:
  /// **'Transfiere tus datos a otro dispositivo en la misma WiFi'**
  String get settings_transfiereTusDatosAOtroDispositivoEnLaMismaWifi;

  /// No description provided for @settings_recibirPorLan.
  ///
  /// In es, this message translates to:
  /// **'Recibir por LAN'**
  String get settings_recibirPorLan;

  /// No description provided for @settings_muestraUnCodigoQrParaRecibirDatosDeOtroDispositi.
  ///
  /// In es, this message translates to:
  /// **'Muestra un código QR para recibir datos de otro dispositivo'**
  String get settings_muestraUnCodigoQrParaRecibirDatosDeOtroDispositi;

  /// No description provided for @settings_exportarExcelXlsx.
  ///
  /// In es, this message translates to:
  /// **'Exportar Excel (.xlsx)'**
  String get settings_exportarExcelXlsx;

  /// No description provided for @settings_movimientosResumenPorBancoPorCategoriaYMensual.
  ///
  /// In es, this message translates to:
  /// **'Movimientos, resumen por banco, por categoría y mensual'**
  String get settings_movimientosResumenPorBancoPorCategoriaYMensual;

  /// No description provided for @settings_exportarCsv.
  ///
  /// In es, this message translates to:
  /// **'Exportar CSV'**
  String get settings_exportarCsv;

  /// No description provided for @settings_listaDeMovimientosCompatibleConHojasDeCalculo.
  ///
  /// In es, this message translates to:
  /// **'Lista de movimientos compatible con hojas de cálculo'**
  String get settings_listaDeMovimientosCompatibleConHojasDeCalculo;

  /// No description provided for @settings_importarCsv.
  ///
  /// In es, this message translates to:
  /// **'Importar CSV'**
  String get settings_importarCsv;

  /// No description provided for @settings_creaMovimientosDesdeUnCsvEnLaCuentaQueElijas.
  ///
  /// In es, this message translates to:
  /// **'Crea movimientos desde un CSV en la cuenta que elijas'**
  String get settings_creaMovimientosDesdeUnCsvEnLaCuentaQueElijas;

  /// No description provided for @settings_ahorro.
  ///
  /// In es, this message translates to:
  /// **'Ahorro'**
  String get settings_ahorro;

  /// No description provided for @settings_metasDeAhorro.
  ///
  /// In es, this message translates to:
  /// **'Metas de ahorro'**
  String get settings_metasDeAhorro;

  /// No description provided for @settings_ahorraParaTusObjetivosYSigueTuAvance.
  ///
  /// In es, this message translates to:
  /// **'Ahorra para tus objetivos y sigue tu avance'**
  String get settings_ahorraParaTusObjetivosYSigueTuAvance;

  /// No description provided for @settings_deudas.
  ///
  /// In es, this message translates to:
  /// **'Deudas'**
  String get settings_deudas;

  /// No description provided for @settings_deudasYPrestamos.
  ///
  /// In es, this message translates to:
  /// **'Deudas y préstamos'**
  String get settings_deudasYPrestamos;

  /// No description provided for @settings_controlaLoQueTeDebenYLoQueDebes.
  ///
  /// In es, this message translates to:
  /// **'Controla lo que te deben y lo que debes'**
  String get settings_controlaLoQueTeDebenYLoQueDebes;

  /// No description provided for @settings_seleccionaLaCuentaDondeSeCrearanLosMovimientosDe.
  ///
  /// In es, this message translates to:
  /// **'Selecciona la cuenta donde se crearán los movimientos del CSV. '**
  String get settings_seleccionaLaCuentaDondeSeCrearanLosMovimientosDe;

  /// No description provided for @settings_laMonedaDelArchivoSeIgnoraYSeUsaLaDeLaCuenta.
  ///
  /// In es, this message translates to:
  /// **'La moneda del archivo se ignora y se usa la de la cuenta.'**
  String get settings_laMonedaDelArchivoSeIgnoraYSeUsaLaDeLaCuenta;

  /// No description provided for @settings_cuentaDestino.
  ///
  /// In es, this message translates to:
  /// **'Cuenta destino'**
  String get settings_cuentaDestino;

  /// No description provided for @settings_manual.
  ///
  /// In es, this message translates to:
  /// **'Manual'**
  String get settings_manual;

  /// No description provided for @settings_sinTasaConfigurada.
  ///
  /// In es, this message translates to:
  /// **'Sin tasa configurada'**
  String get settings_sinTasaConfigurada;

  /// No description provided for @settings_agregarSubcategoria.
  ///
  /// In es, this message translates to:
  /// **'Agregar subcategoría'**
  String get settings_agregarSubcategoria;

  /// No description provided for @settings_editarCategoria.
  ///
  /// In es, this message translates to:
  /// **'Editar categoría'**
  String get settings_editarCategoria;

  /// No description provided for @settings_eliminarCategoria.
  ///
  /// In es, this message translates to:
  /// **'Eliminar categoría'**
  String get settings_eliminarCategoria;

  /// No description provided for @settings_guardarPresupuesto.
  ///
  /// In es, this message translates to:
  /// **'Guardar presupuesto'**
  String get settings_guardarPresupuesto;

  /// No description provided for @settings_quitarPresupuesto.
  ///
  /// In es, this message translates to:
  /// **'Quitar presupuesto'**
  String get settings_quitarPresupuesto;

  /// No description provided for @settings_nuevaCuenta.
  ///
  /// In es, this message translates to:
  /// **'Nueva cuenta'**
  String get settings_nuevaCuenta;

  /// No description provided for @settings_nombre.
  ///
  /// In es, this message translates to:
  /// **'Nombre'**
  String get settings_nombre;

  /// No description provided for @settings_ejEfectivoBanescoMercantil.
  ///
  /// In es, this message translates to:
  /// **'Ej. Efectivo, Banesco, Mercantil'**
  String get settings_ejEfectivoBanescoMercantil;

  /// No description provided for @settings_ingresaUnNombre.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un nombre.'**
  String get settings_ingresaUnNombre;

  /// No description provided for @settings_moneda.
  ///
  /// In es, this message translates to:
  /// **'Moneda'**
  String get settings_moneda;

  /// No description provided for @settings_vesBs.
  ///
  /// In es, this message translates to:
  /// **'VES (Bs.)'**
  String get settings_vesBs;

  /// No description provided for @settings_eur.
  ///
  /// In es, this message translates to:
  /// **'EUR (€)'**
  String get settings_eur;

  /// No description provided for @settings_saldoInicial.
  ///
  /// In es, this message translates to:
  /// **'Saldo inicial'**
  String get settings_saldoInicial;

  /// No description provided for @settings_cuentaActiva.
  ///
  /// In es, this message translates to:
  /// **'Cuenta activa'**
  String get settings_cuentaActiva;

  /// No description provided for @settings_nuevaSubcategoria.
  ///
  /// In es, this message translates to:
  /// **'Nueva subcategoría'**
  String get settings_nuevaSubcategoria;

  /// No description provided for @settings_nuevaCategoria.
  ///
  /// In es, this message translates to:
  /// **'Nueva categoría'**
  String get settings_nuevaCategoria;

  /// No description provided for @settings_ejRestaurantes.
  ///
  /// In es, this message translates to:
  /// **'Ej. Restaurantes'**
  String get settings_ejRestaurantes;

  /// No description provided for @settings_categoriaPadreOpcional.
  ///
  /// In es, this message translates to:
  /// **'Categoría padre (opcional)'**
  String get settings_categoriaPadreOpcional;

  /// No description provided for @settings_ningunaCategoriaPrincipal.
  ///
  /// In es, this message translates to:
  /// **'Ninguna (categoría principal)'**
  String get settings_ningunaCategoriaPrincipal;

  /// No description provided for @settings_presupuestoMensualOpcional.
  ///
  /// In es, this message translates to:
  /// **'Presupuesto mensual (opcional)'**
  String get settings_presupuestoMensualOpcional;

  /// No description provided for @settings_ej20000.
  ///
  /// In es, this message translates to:
  /// **'Ej. 200.00'**
  String get settings_ej20000;

  /// No description provided for @settings_ingresaUnMontoValidoMayorACero.
  ///
  /// In es, this message translates to:
  /// **'Ingresa un monto válido mayor a cero.'**
  String get settings_ingresaUnMontoValidoMayorACero;

  /// No description provided for @settings_icono.
  ///
  /// In es, this message translates to:
  /// **'Ícono'**
  String get settings_icono;

  /// No description provided for @settings_nuevaPlantilla.
  ///
  /// In es, this message translates to:
  /// **'Nueva plantilla'**
  String get settings_nuevaPlantilla;

  /// No description provided for @settings_nombreDeLaPlantilla.
  ///
  /// In es, this message translates to:
  /// **'Nombre de la plantilla'**
  String get settings_nombreDeLaPlantilla;

  /// No description provided for @settings_ejCafePasaje.
  ///
  /// In es, this message translates to:
  /// **'Ej. Café, Pasaje'**
  String get settings_ejCafePasaje;

  /// No description provided for @settings_montoSugeridoOpcional.
  ///
  /// In es, this message translates to:
  /// **'Monto sugerido (opcional)'**
  String get settings_montoSugeridoOpcional;

  /// No description provided for @settings_ej350.
  ///
  /// In es, this message translates to:
  /// **'Ej. 3.50'**
  String get settings_ej350;

  /// No description provided for @settings_cuentaOpcional.
  ///
  /// In es, this message translates to:
  /// **'Cuenta (opcional)'**
  String get settings_cuentaOpcional;

  /// No description provided for @settings_sinCuentaFija.
  ///
  /// In es, this message translates to:
  /// **'Sin cuenta fija'**
  String get settings_sinCuentaFija;

  /// No description provided for @settings_categoriaOpcional.
  ///
  /// In es, this message translates to:
  /// **'Categoría (opcional)'**
  String get settings_categoriaOpcional;

  /// No description provided for @settings_sinCategoria.
  ///
  /// In es, this message translates to:
  /// **'Sin categoría'**
  String get settings_sinCategoria;

  /// No description provided for @settings_descripcionPrellenadaOpcional.
  ///
  /// In es, this message translates to:
  /// **'Descripción prellenada (opcional)'**
  String get settings_descripcionPrellenadaOpcional;

  /// No description provided for @settings_notaOpcional.
  ///
  /// In es, this message translates to:
  /// **'Nota (opcional)'**
  String get settings_notaOpcional;

  /// No description provided for @settings_gastoHormiga.
  ///
  /// In es, this message translates to:
  /// **'Gasto hormiga'**
  String get settings_gastoHormiga;

  /// No description provided for @settings_importMergeConfirm.
  ///
  /// In es, this message translates to:
  /// **'Esto fusionará los datos del archivo con los actuales. Las entradas más recientes del archivo sobreescribirán las tuyas por UUID. ¿Continuar?'**
  String get settings_importMergeConfirm;

  /// No description provided for @settings_importSummary.
  ///
  /// In es, this message translates to:
  /// **'{inserted} nuevas, {updated} actualizadas, {skipped} saltadas.'**
  String settings_importSummary(
    Object inserted,
    Object updated,
    Object skipped,
  );

  /// No description provided for @settings_importWarnings.
  ///
  /// In es, this message translates to:
  /// **'{summary}\n\nAvisos:\n{errors}'**
  String settings_importWarnings(Object summary, Object errors);

  /// No description provided for @settings_exportedAt.
  ///
  /// In es, this message translates to:
  /// **'Copia exportada en: {path}'**
  String settings_exportedAt(Object path);

  /// No description provided for @settings_backupShareText.
  ///
  /// In es, this message translates to:
  /// **'Copia cifrada de Arca ({fileName})'**
  String settings_backupShareText(Object fileName);

  /// No description provided for @settings_excelShareText.
  ///
  /// In es, this message translates to:
  /// **'Exportación Excel de Arca ({fileName})'**
  String settings_excelShareText(Object fileName);

  /// No description provided for @settings_csvShareText.
  ///
  /// In es, this message translates to:
  /// **'Exportación CSV de Arca ({fileName})'**
  String settings_csvShareText(Object fileName);

  /// No description provided for @settings_reconcileMessage.
  ///
  /// In es, this message translates to:
  /// **'{name}: saldo calculado {amount}'**
  String settings_reconcileMessage(Object name, Object amount);

  /// No description provided for @settings_manualRateTitle.
  ///
  /// In es, this message translates to:
  /// **'Tasa manual {currency}'**
  String settings_manualRateTitle(Object currency);

  /// No description provided for @settings_manualRatePrompt.
  ///
  /// In es, this message translates to:
  /// **'Ingresa cuántos {currency} equivalen a 1 USD.'**
  String settings_manualRatePrompt(Object currency);

  /// No description provided for @settings_manualRateSaved.
  ///
  /// In es, this message translates to:
  /// **'Tasa manual de {currency} guardada.'**
  String settings_manualRateSaved(Object currency);

  /// No description provided for @settings_preferredCurrencyChanged.
  ///
  /// In es, this message translates to:
  /// **'Moneda preferida: {currency}.'**
  String settings_preferredCurrencyChanged(Object currency);

  /// No description provided for @settings_deleteBankTitle.
  ///
  /// In es, this message translates to:
  /// **'Eliminar cuenta \"{name}\"'**
  String settings_deleteBankTitle(Object name);

  /// No description provided for @settings_deleteCategoryTitle.
  ///
  /// In es, this message translates to:
  /// **'Eliminar \"{name}\"'**
  String settings_deleteCategoryTitle(Object name);

  /// No description provided for @settings_deleteTemplateTitle.
  ///
  /// In es, this message translates to:
  /// **'Eliminar plantilla \"{name}\"'**
  String settings_deleteTemplateTitle(Object name);

  /// No description provided for @settings_budgetRemoved.
  ///
  /// In es, this message translates to:
  /// **'Presupuesto eliminado de {name}.'**
  String settings_budgetRemoved(Object name);

  /// No description provided for @settings_budgetUpdated.
  ///
  /// In es, this message translates to:
  /// **'Presupuesto actualizado para {name}.'**
  String settings_budgetUpdated(Object name);

  /// No description provided for @settings_taxIdValue.
  ///
  /// In es, this message translates to:
  /// **'RIF/NIT: {value}'**
  String settings_taxIdValue(Object value);

  /// No description provided for @settings_bankBalance.
  ///
  /// In es, this message translates to:
  /// **'Saldo: {amount}'**
  String settings_bankBalance(Object amount);

  /// No description provided for @settings_conciliada.
  ///
  /// In es, this message translates to:
  /// **'Conciliada: {date}'**
  String settings_conciliada(Object date);

  /// No description provided for @settings_templateUsage.
  ///
  /// In es, this message translates to:
  /// **'{amount} · Usos: {count}'**
  String settings_templateUsage(Object amount, Object count);

  /// No description provided for @settings_currencySubtitle.
  ///
  /// In es, this message translates to:
  /// **'{name} ({code})'**
  String settings_currencySubtitle(Object name, Object code);

  /// No description provided for @settings_currencyOption.
  ///
  /// In es, this message translates to:
  /// **'{code} ({symbol})'**
  String settings_currencyOption(Object code, Object symbol);

  /// No description provided for @settings_rateUpdatedAt.
  ///
  /// In es, this message translates to:
  /// **'Actualizado: {date}'**
  String settings_rateUpdatedAt(Object date);

  /// No description provided for @settings_rateLine.
  ///
  /// In es, this message translates to:
  /// **'1 USD = {rate} {currency}'**
  String settings_rateLine(Object rate, Object currency);

  /// No description provided for @settings_rateLineWithSource.
  ///
  /// In es, this message translates to:
  /// **'1 USD = {rate} {currency} · {source}'**
  String settings_rateLineWithSource(
    Object rate,
    Object currency,
    Object source,
  );

  /// No description provided for @settings_editManualRateTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar tasa manual de {currency}'**
  String settings_editManualRateTitle(Object currency);

  /// No description provided for @settings_categoryBudgetValue.
  ///
  /// In es, this message translates to:
  /// **'Presupuesto: {amount}'**
  String settings_categoryBudgetValue(Object amount);

  /// No description provided for @settings_budgetDialogTitle.
  ///
  /// In es, this message translates to:
  /// **'Presupuesto: {name}'**
  String settings_budgetDialogTitle(Object name);

  /// No description provided for @settings_csvBankPickerMessage.
  ///
  /// In es, this message translates to:
  /// **'Selecciona la cuenta donde se crearán los movimientos del CSV. La moneda del archivo se ignora y se usa la de la cuenta.'**
  String get settings_csvBankPickerMessage;

  /// No description provided for @settings_reconciliar.
  ///
  /// In es, this message translates to:
  /// **'Reconciliar'**
  String get settings_reconciliar;

  /// No description provided for @settings_aceptar.
  ///
  /// In es, this message translates to:
  /// **'Aceptar'**
  String get settings_aceptar;

  /// No description provided for @settings_avisos.
  ///
  /// In es, this message translates to:
  /// **'Avisos:'**
  String get settings_avisos;

  /// No description provided for @settings_inactiva.
  ///
  /// In es, this message translates to:
  /// **'Inactiva'**
  String get settings_inactiva;

  /// No description provided for @settings_seguridad.
  ///
  /// In es, this message translates to:
  /// **'Seguridad'**
  String get settings_seguridad;

  /// No description provided for @settings_programados.
  ///
  /// In es, this message translates to:
  /// **'Programados'**
  String get settings_programados;

  /// No description provided for @settings_copiar.
  ///
  /// In es, this message translates to:
  /// **'Copiar'**
  String get settings_copiar;

  /// No description provided for @settings_definir.
  ///
  /// In es, this message translates to:
  /// **'Definir'**
  String get settings_definir;

  /// No description provided for @settings_color.
  ///
  /// In es, this message translates to:
  /// **'Color'**
  String get settings_color;

  /// No description provided for @settings_usdOption.
  ///
  /// In es, this message translates to:
  /// **'USD (\$)'**
  String get settings_usdOption;

  /// No description provided for @settings_vesOption.
  ///
  /// In es, this message translates to:
  /// **'VES (Bs.)'**
  String get settings_vesOption;

  /// No description provided for @settings_eurOption.
  ///
  /// In es, this message translates to:
  /// **'EUR (€)'**
  String get settings_eurOption;

  /// No description provided for @settings_copOption.
  ///
  /// In es, this message translates to:
  /// **'COP (COL\$)'**
  String get settings_copOption;

  /// No description provided for @shipmentDetail_pickUp.
  ///
  /// In es, this message translates to:
  /// **'Recoger'**
  String get shipmentDetail_pickUp;

  /// No description provided for @shipmentDetail_locked.
  ///
  /// In es, this message translates to:
  /// **'Debes desbloquear un perfil para ver el envío.'**
  String get shipmentDetail_locked;

  /// No description provided for @shipmentDetail_notFound.
  ///
  /// In es, this message translates to:
  /// **'El envío seleccionado no existe.'**
  String get shipmentDetail_notFound;

  /// No description provided for @shipmentDetail_loadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar el envío.'**
  String get shipmentDetail_loadError;

  /// No description provided for @shipmentDetail_changeStatus.
  ///
  /// In es, this message translates to:
  /// **'Cambiar estado a {status} ({action})'**
  String shipmentDetail_changeStatus(Object status, Object action);

  /// No description provided for @shipmentDetail_deleteConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar este envío?'**
  String get shipmentDetail_deleteConfirm;

  /// No description provided for @shipmentDetail_deleteError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo borrar el envío.'**
  String get shipmentDetail_deleteError;

  /// No description provided for @shipmentDetail_title.
  ///
  /// In es, this message translates to:
  /// **'Detalle de envío'**
  String get shipmentDetail_title;

  /// No description provided for @shipmentDetail_recipient.
  ///
  /// In es, this message translates to:
  /// **'Destinatario'**
  String get shipmentDetail_recipient;

  /// No description provided for @shipmentDetail_dates.
  ///
  /// In es, this message translates to:
  /// **'Fechas'**
  String get shipmentDetail_dates;

  /// No description provided for @shipmentDetail_created.
  ///
  /// In es, this message translates to:
  /// **'Creado'**
  String get shipmentDetail_created;

  /// No description provided for @shipmentDetail_shipped.
  ///
  /// In es, this message translates to:
  /// **'Enviado'**
  String get shipmentDetail_shipped;

  /// No description provided for @shipmentDetail_estimated.
  ///
  /// In es, this message translates to:
  /// **'Estimado'**
  String get shipmentDetail_estimated;

  /// No description provided for @shipmentDetail_cost.
  ///
  /// In es, this message translates to:
  /// **'Costo'**
  String get shipmentDetail_cost;

  /// No description provided for @shipmentDetail_markPending.
  ///
  /// In es, this message translates to:
  /// **'Marcar pendiente'**
  String get shipmentDetail_markPending;

  /// No description provided for @shipmentDetail_markPaid.
  ///
  /// In es, this message translates to:
  /// **'Marcar pagado'**
  String get shipmentDetail_markPaid;

  /// No description provided for @shipmentDetail_viewSale.
  ///
  /// In es, this message translates to:
  /// **'Ver venta'**
  String get shipmentDetail_viewSale;

  /// No description provided for @shipmentDetail_history.
  ///
  /// In es, this message translates to:
  /// **'Historial'**
  String get shipmentDetail_history;

  /// No description provided for @shipmentDetail_noTracking.
  ///
  /// In es, this message translates to:
  /// **'Sin número de seguimiento'**
  String get shipmentDetail_noTracking;

  /// No description provided for @shipmentDetail_tracking.
  ///
  /// In es, this message translates to:
  /// **'Tracking: {number}'**
  String shipmentDetail_tracking(Object number);

  /// No description provided for @shipmentDetail_addNoteTitle.
  ///
  /// In es, this message translates to:
  /// **'Agregar nota (opcional)'**
  String get shipmentDetail_addNoteTitle;

  /// No description provided for @stock_selectProduct.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un producto.'**
  String get stock_selectProduct;

  /// No description provided for @stock_adjustNotZero.
  ///
  /// In es, this message translates to:
  /// **'El ajuste no puede ser cero.'**
  String get stock_adjustNotZero;

  /// No description provided for @stock_qtyPositiveError.
  ///
  /// In es, this message translates to:
  /// **'La cantidad debe ser mayor que cero.'**
  String get stock_qtyPositiveError;

  /// No description provided for @stock_invalidUnitCost.
  ///
  /// In es, this message translates to:
  /// **'El costo unitario no es válido.'**
  String get stock_invalidUnitCost;

  /// No description provided for @stock_movementRegistered.
  ///
  /// In es, this message translates to:
  /// **'Movimiento de inventario registrado.'**
  String get stock_movementRegistered;

  /// No description provided for @stock_movementSaveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo registrar el movimiento.'**
  String get stock_movementSaveError;

  /// No description provided for @stock_adjustQtyLabel.
  ///
  /// In es, this message translates to:
  /// **'Cantidad del ajuste (- o +)'**
  String get stock_adjustQtyLabel;

  /// No description provided for @stock_title.
  ///
  /// In es, this message translates to:
  /// **'Movimiento de stock'**
  String get stock_title;

  /// No description provided for @stock_adjust.
  ///
  /// In es, this message translates to:
  /// **'Ajuste'**
  String get stock_adjust;

  /// No description provided for @stock_enterNonZeroQty.
  ///
  /// In es, this message translates to:
  /// **'Ingresa una cantidad distinta de cero.'**
  String get stock_enterNonZeroQty;

  /// No description provided for @stock_enterPositiveQty.
  ///
  /// In es, this message translates to:
  /// **'Ingresa una cantidad mayor que cero.'**
  String get stock_enterPositiveQty;

  /// No description provided for @sales_deleteAction.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get sales_deleteAction;

  /// No description provided for @settings_reconciliacionSinAjuste.
  ///
  /// In es, this message translates to:
  /// **'Cuenta reconciliada sin ajustes.'**
  String get settings_reconciliacionSinAjuste;

  /// No description provided for @settings_reconciliacionConAjuste.
  ///
  /// In es, this message translates to:
  /// **'Cuenta reconciliada. Ajuste registrado: {amount}'**
  String settings_reconciliacionConAjuste(Object amount);

  /// No description provided for @settings_csvSinFilas.
  ///
  /// In es, this message translates to:
  /// **'El CSV no contiene filas para importar.'**
  String get settings_csvSinFilas;

  /// No description provided for @settings_importarCsvConfirmacion.
  ///
  /// In es, this message translates to:
  /// **'Se importarán {count} filas al banco {bank}. Cada importación crea movimientos nuevos (no idempotente). ¿Continuar?'**
  String settings_importarCsvConfirmacion(Object count, Object bank);

  /// No description provided for @home_sinTasa.
  ///
  /// In es, this message translates to:
  /// **'Sin tasa'**
  String get home_sinTasa;

  /// No description provided for @home_sinTasaTooltip.
  ///
  /// In es, this message translates to:
  /// **'No hay tasa de cambio configurada para esta moneda.'**
  String get home_sinTasaTooltip;

  /// No description provided for @common_add.
  ///
  /// In es, this message translates to:
  /// **'Agregar'**
  String get common_add;

  /// No description provided for @common_edit.
  ///
  /// In es, this message translates to:
  /// **'Editar'**
  String get common_edit;

  /// No description provided for @common_delete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get common_delete;

  /// No description provided for @common_close.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get common_close;

  /// No description provided for @common_back.
  ///
  /// In es, this message translates to:
  /// **'Volver'**
  String get common_back;

  /// No description provided for @common_more.
  ///
  /// In es, this message translates to:
  /// **'Más opciones'**
  String get common_more;

  /// No description provided for @common_share.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get common_share;

  /// No description provided for @common_copy.
  ///
  /// In es, this message translates to:
  /// **'Copiar'**
  String get common_copy;

  /// No description provided for @common_refresh.
  ///
  /// In es, this message translates to:
  /// **'Actualizar'**
  String get common_refresh;

  /// No description provided for @common_search.
  ///
  /// In es, this message translates to:
  /// **'Buscar'**
  String get common_search;

  /// No description provided for @common_clear.
  ///
  /// In es, this message translates to:
  /// **'Limpiar'**
  String get common_clear;

  /// No description provided for @common_save.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get common_save;

  /// No description provided for @common_cancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get common_cancel;

  /// No description provided for @a11y_edit_transaction.
  ///
  /// In es, this message translates to:
  /// **'Editar movimiento'**
  String get a11y_edit_transaction;

  /// No description provided for @a11y_delete_transaction.
  ///
  /// In es, this message translates to:
  /// **'Eliminar movimiento'**
  String get a11y_delete_transaction;

  /// No description provided for @a11y_duplicate_transaction.
  ///
  /// In es, this message translates to:
  /// **'Duplicar movimiento'**
  String get a11y_duplicate_transaction;

  /// No description provided for @a11y_open_bank_detail.
  ///
  /// In es, this message translates to:
  /// **'Abrir detalle de la cuenta'**
  String get a11y_open_bank_detail;

  /// No description provided for @a11y_chart_label.
  ///
  /// In es, this message translates to:
  /// **'Gráfico: {title}. {summary}'**
  String a11y_chart_label(String title, String summary);

  /// No description provided for @a11y_view_data.
  ///
  /// In es, this message translates to:
  /// **'Ver datos'**
  String get a11y_view_data;

  /// No description provided for @a11y_data_table.
  ///
  /// In es, this message translates to:
  /// **'Datos del gráfico'**
  String get a11y_data_table;

  /// No description provided for @a11y_menu.
  ///
  /// In es, this message translates to:
  /// **'Menú'**
  String get a11y_menu;

  /// No description provided for @a11y_close_dialog.
  ///
  /// In es, this message translates to:
  /// **'Cerrar diálogo'**
  String get a11y_close_dialog;

  /// No description provided for @a11y_scroll_to_top.
  ///
  /// In es, this message translates to:
  /// **'Ir arriba'**
  String get a11y_scroll_to_top;

  /// No description provided for @a11y_show_pin.
  ///
  /// In es, this message translates to:
  /// **'Mostrar PIN'**
  String get a11y_show_pin;

  /// No description provided for @a11y_hide_pin.
  ///
  /// In es, this message translates to:
  /// **'Ocultar PIN'**
  String get a11y_hide_pin;

  /// No description provided for @a11y_color_option.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar color'**
  String get a11y_color_option;

  /// No description provided for @a11y_open_debt.
  ///
  /// In es, this message translates to:
  /// **'Abrir deuda con {name}'**
  String a11y_open_debt(String name);

  /// No description provided for @a11y_open_savings_goal.
  ///
  /// In es, this message translates to:
  /// **'Abrir meta de ahorro {name}'**
  String a11y_open_savings_goal(String name);

  /// No description provided for @a11y_select_date.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar fecha'**
  String get a11y_select_date;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

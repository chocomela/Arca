import 'package:flutter/widgets.dart';

import 'generated/app_localizations.dart';
import 'generated/app_localizations_es.dart';

export 'generated/app_localizations.dart';

/// Acceso directo a las traducciones desde cualquier [BuildContext].
extension AppLocalizationsContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Acceso global a las traducciones para capas sin [BuildContext]
/// (controladores, repositorio, servicios). Si la app aún no se ha montado
/// (por ejemplo, en pruebas de repositorio) se usa español como respaldo.
abstract final class L10n {
  static AppLocalizations? _current;

  static AppLocalizations get current => _current ?? AppLocalizationsEs();

  static void update(AppLocalizations? value) {
    _current = value;
  }
}

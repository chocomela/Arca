import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Fuerza el locale español en una prueba de widgets que monta la app real.
///
/// La app usa el locale del dispositivo con inglés como respaldo; las pruebas
/// existentes verifican los textos en español.
void useSpanishLocale(WidgetTester tester) {
  const locale = Locale('es', 'VE');
  tester.platformDispatcher.localeTestValue = locale;
  tester.platformDispatcher.localesTestValue = const [locale];
  addTearDown(() {
    tester.platformDispatcher.clearLocaleTestValue();
    tester.platformDispatcher.clearLocalesTestValue();
  });
}

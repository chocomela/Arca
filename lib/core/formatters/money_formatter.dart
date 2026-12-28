import 'package:intl/intl.dart';

/// Utilidades de formateo y parseo monetario para la configuración regional es_VE.
abstract final class MoneyFormatter {
  static const String locale = 'es_VE';

  static final Map<String, NumberFormat> _currencyFormatters = {};

  static String symbolFor(String currency) {
    switch (currency.toUpperCase()) {
      case 'USD':
        return r'$';
      case 'EUR':
        return '€';
      case 'VES':
      case 'BS':
      case 'VED':
        return 'Bs';
      case 'COP':
        return r'COL$ ';
      default:
        return '${currency.toUpperCase()} ';
    }
  }

  static NumberFormat _formatterFor(String currency) {
    final normalized = currency.toUpperCase();
    return _currencyFormatters.putIfAbsent(
      normalized,
      () => NumberFormat.currency(
        locale: locale,
        name: normalized,
        symbol: symbolFor(normalized),
        decimalDigits: 2,
      ),
    );
  }

  /// Formatea un importe entero en centavos usando la configuración es_VE.
  /// Ejemplo: `formatCents(123450, currency: 'USD')` -> `$1.234,50` (según patrón es_VE).
  static String formatCents(int cents, {String currency = 'USD'}) {
    return _formatterFor(currency).format(cents / 100.0);
  }

  /// Formatea un importe mostrando el signo `+` cuando es positivo.
  static String formatSignedCents(int cents, {String currency = 'USD'}) {
    final formatted = formatCents(cents.abs(), currency: currency);
    if (cents > 0) return '+$formatted';
    if (cents < 0) return '-$formatted';
    return formatted;
  }

  /// Convierte un texto monetario (p. ej. `1.234,50` o `1234.50`) a centavos.
  /// Devuelve `null` si el texto no representa un importe válido.
  static int? parseToCents(String rawInput) {
    final cleaned = rawInput.trim().replaceAll(RegExp(r'[^\d,.\-]'), '');
    if (cleaned.isEmpty || cleaned == '-') return null;

    final negative = cleaned.startsWith('-');
    final unsigned = negative ? cleaned.substring(1) : cleaned;
    if (unsigned.isEmpty || unsigned.contains('-')) return null;

    final lastComma = unsigned.lastIndexOf(',');
    final lastDot = unsigned.lastIndexOf('.');
    final String normalized;

    if (lastComma != -1 && lastDot != -1) {
      if (lastComma > lastDot) {
        normalized = unsigned.replaceAll('.', '').replaceFirst(',', '.');
      } else {
        normalized = unsigned.replaceAll(',', '');
      }
    } else if (lastComma != -1) {
      final decimals = unsigned.length - lastComma - 1;
      if (decimals <= 2) {
        normalized = unsigned.replaceFirst(',', '.');
      } else {
        normalized = unsigned.replaceAll(',', '');
      }
    } else if (lastDot != -1) {
      final decimals = unsigned.length - lastDot - 1;
      if (decimals <= 2) {
        normalized = unsigned;
      } else {
        normalized = unsigned.replaceAll('.', '');
      }
    } else {
      normalized = unsigned;
    }

    final parsed = double.tryParse(normalized);
    if (parsed == null || !parsed.isFinite) return null;
    final cents = (parsed * 100).round();
    return negative ? -cents : cents;
  }
}

/// Alias de nivel superior solicitado para formatear centavos rápidamente.
String formatCents(int cents, {String currency = 'USD'}) {
  return MoneyFormatter.formatCents(cents, currency: currency);
}

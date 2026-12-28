import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

const List<String> _fallbackMonthAbbreviations = [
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

/// Devuelve la abreviatura del mes en español (es_VE) para una clave `YYYY-MM`.
String monthLabelFromKey(String monthKey) {
  final parts = monthKey.split('-');
  if (parts.length != 2) return monthKey;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (year == null || month == null || month < 1 || month > 12) {
    return monthKey;
  }
  try {
    final raw = DateFormat('MMM', 'es_VE').format(DateTime(year, month, 1));
    return raw.replaceAll('.', '').trim().toLowerCase();
  } catch (_) {
    return _fallbackMonthAbbreviations[month - 1];
  }
}

/// Formatea un valor en centavos de forma compacta para ejes: `$1.2k`.
String compactMoney(double cents) {
  final value = cents / 100.0;
  final sign = value < 0 ? '-' : '';
  final abs = value.abs();
  if (abs >= 1000000) {
    return '$sign\$${_compactNumber(abs / 1000000)}M';
  }
  if (abs >= 1000) {
    return '$sign\$${_compactNumber(abs / 1000)}k';
  }
  if (abs < 10 && abs > 0) {
    var text = abs.toStringAsFixed(1);
    if (text.endsWith('.0')) text = text.substring(0, text.length - 2);
    return '$sign\$$text';
  }
  return '$sign\$${abs.toStringAsFixed(0)}';
}

String _compactNumber(double value) {
  final decimals = value >= 100 ? 0 : 1;
  var text = value.toStringAsFixed(decimals);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'\.?0+$'), '');
  }
  return text;
}

/// Marcador de posición usado por las gráficas cuando no hay datos.
class ChartPlaceholder extends StatelessWidget {
  final String message;
  final double height;

  const ChartPlaceholder({super.key, required this.message, this.height = 180});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: height,
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Punto de color + etiqueta para legencias de gráficas.
class ChartLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const ChartLegendDot({super.key, required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

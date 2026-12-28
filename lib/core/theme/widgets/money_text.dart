import 'package:flutter/material.dart';

import '../../formatters/money_formatter.dart';
import '../app_colors.dart';

/// Muestra un monto formateado con cifras tabulares (`FontFeature.tabularFigures`).
/// Si [direction] es `'income'` o `'expense'`, aplica color `success` o `error`.
class MoneyText extends StatelessWidget {
  final int cents;
  final String currency;
  final TextStyle? style;
  final String? direction;
  final bool signed;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  const MoneyText(
    this.cents, {
    super.key,
    this.currency = 'VES',
    this.style,
    this.direction,
    this.signed = false,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final baseStyle = style ?? Theme.of(context).textTheme.bodyMedium!;

    Color? color = baseStyle.color;
    if (direction == 'income') {
      color = AppColors.success(brightness);
    } else if (direction == 'expense') {
      color = scheme.error;
    }

    final text = signed
        ? MoneyFormatter.formatSignedCents(cents, currency: currency)
        : MoneyFormatter.formatCents(cents, currency: currency);

    return Text(
      text,
      maxLines: maxLines,
      overflow: overflow,
      textAlign: textAlign,
      style: baseStyle.copyWith(
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

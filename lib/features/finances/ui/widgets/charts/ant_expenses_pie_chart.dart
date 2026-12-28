import 'package:flutter/material.dart';

import '../../../../../l10n/l10n.dart';
import '../../../state/charts_controller.dart';
import 'category_pie_chart.dart';

/// Pie de gastos hormiga que reutiliza [CategoryPieChart] con tonos morados.
class AntExpensesPieChart extends StatelessWidget {
  static const List<String> _purplePalette = [
    '#6D28D9',
    '#7C3AED',
    '#8B5CF6',
    '#A78BFA',
    '#9333EA',
    '#C084FC',
  ];

  final List<CategoryExpenseTotal> data;
  final Map<int, String?> categoryColorsById;

  const AntExpensesPieChart({
    super.key,
    required this.data,
    this.categoryColorsById = const {},
  });

  @override
  Widget build(BuildContext context) {
    return CategoryPieChart(
      data: data,
      categoryColorsById: categoryColorsById,
      paletteOverride: _purplePalette,
      emptyMessage: context.l10n.charts_noAntExpensesThisMonth,
    );
  }
}

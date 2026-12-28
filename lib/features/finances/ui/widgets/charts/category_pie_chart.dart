import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../../core/formatters/money_formatter.dart';
import '../../../../../l10n/l10n.dart';
import '../../../state/charts_controller.dart';
import '../category_visuals.dart';
import 'chart_utils.dart';

class _PieEntry {
  final String label;
  final int cents;
  final Color color;

  const _PieEntry({
    required this.label,
    required this.cents,
    required this.color,
  });
}

/// Gráfica de pastel de gastos por categoría con leyenda y tooltip al tocar.
class CategoryPieChart extends StatefulWidget {
  final List<CategoryExpenseTotal> data;
  final Map<int, String?> categoryColorsById;
  final List<String>? paletteOverride;
  final String? emptyMessage;

  const CategoryPieChart({
    super.key,
    required this.data,
    this.categoryColorsById = const {},
    this.paletteOverride,
    this.emptyMessage,
  });

  @override
  State<CategoryPieChart> createState() => _CategoryPieChartState();
}

class _CategoryPieChartState extends State<CategoryPieChart> {
  static const Color _othersColor = Color(0xFF64748B);
  static const Color _purpleOthersColor = Color(0xFF4C1D95);
  int _touchedIndex = -1;

  @override
  void didUpdateWidget(covariant CategoryPieChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _touchedIndex = -1;
    }
  }

  Color _colorFor(CategoryExpenseTotal item, int index) {
    final override = widget.paletteOverride;
    if (override != null && override.isNotEmpty) {
      return CategoryVisuals.colorFromHex(override[index % override.length]) ??
          const Color(0xFF7C3AED);
    }
    final hex = item.categoryId != null
        ? widget.categoryColorsById[item.categoryId]
        : null;
    final fromCategory = CategoryVisuals.colorFromHex(hex);
    if (fromCategory != null) return fromCategory;
    final palette = CategoryVisuals.colorPalette;
    return CategoryVisuals.colorFromHex(palette[index % palette.length]) ??
        const Color(0xFF2563EB);
  }

  List<_PieEntry> _buildEntries() {
    final sorted = widget.data.where((item) => item.totalCents > 0).toList()
      ..sort((a, b) => b.totalCents.compareTo(a.totalCents));
    if (sorted.isEmpty) return const [];

    final entries = <_PieEntry>[];
    final visible = sorted.take(6).toList(growable: false);
    for (var i = 0; i < visible.length; i++) {
      final item = visible[i];
      entries.add(
        _PieEntry(
          label: item.categoryName,
          cents: item.totalCents,
          color: _colorFor(item, i),
        ),
      );
    }

    final rest = sorted.skip(6).toList(growable: false);
    if (rest.isNotEmpty) {
      final restCents = rest.fold<int>(0, (sum, item) => sum + item.totalCents);
      entries.add(
        _PieEntry(
          label: context.l10n.charts_others,
          cents: restCents,
          color: widget.paletteOverride != null
              ? _purpleOthersColor
              : _othersColor,
        ),
      );
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final entries = _buildEntries();
    if (entries.isEmpty) {
      return ChartPlaceholder(
        message: widget.emptyMessage ?? l10n.charts_noExpensesThisMonth,
        height: 160,
      );
    }

    final totalCents = entries.fold<int>(0, (sum, entry) => sum + entry.cents);
    final touched = _touchedIndex >= 0 && _touchedIndex < entries.length
        ? entries[_touchedIndex]
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 44,
                  startDegreeOffset: -90,
                  sections: [
                    for (var i = 0; i < entries.length; i++)
                      PieChartSectionData(
                        value: entries[i].cents.toDouble(),
                        color: entries[i].color,
                        radius: _touchedIndex == i ? 48 : 40,
                        showTitle: entries[i].cents / totalCents >= 0.07,
                        title:
                            '${(entries[i].cents / totalCents * 100).round()}%',
                        titleStyle: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      final index =
                          !event.isInterestedForInteractions ||
                              response == null ||
                              response.touchedSection == null
                          ? -1
                          : response.touchedSection!.touchedSectionIndex;
                      final normalized = index >= 0 && index < entries.length
                          ? index
                          : -1;
                      if (normalized != _touchedIndex) {
                        setState(() => _touchedIndex = normalized);
                      }
                    },
                  ),
                ),
              ),
              IgnorePointer(
                child: SizedBox(
                  width: 84,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        touched?.label ?? l10n.commonTotal,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          MoneyFormatter.formatCents(
                            touched?.cents ?? totalCents,
                          ),
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final entry in entries)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: entry.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(entry.label, style: theme.textTheme.bodySmall),
                  const SizedBox(width: 4),
                  Text(
                    MoneyFormatter.formatCents(entry.cents),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../app_theme.dart';

/// Barra horizontal de filtros con `FilterChip` alineados al tema.
class FilterChipBar<T> extends StatelessWidget {
  final List<({T value, String label})> items;
  final T selected;
  final ValueChanged<T> onSelected;
  final EdgeInsetsGeometry padding;

  const FilterChipBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            FilterChip(
              label: Text(items[i].label),
              selected: items[i].value == selected,
              selectedColor: scheme.primaryContainer,
              checkmarkColor: scheme.onPrimaryContainer,
              labelStyle: TextStyle(
                color: items[i].value == selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurface,
                fontWeight: items[i].value == selected
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
              onSelected: (_) => onSelected(items[i].value),
            ),
          ],
        ],
      ),
    );
  }
}

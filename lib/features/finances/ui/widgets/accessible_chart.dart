import 'package:flutter/material.dart';

import '../../../../l10n/l10n.dart';

/// Envuelve un gráfico con una etiqueta semántica y un fallback accesible
/// de tabla de datos ("Ver datos").
class AccessibleChart extends StatelessWidget {
  final String semanticsLabel;
  final String title;
  final Widget chart;
  final List<({String label, String value})> data;

  const AccessibleChart({
    super.key,
    required this.semanticsLabel,
    required this.title,
    required this.chart,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          label: l10n.a11y_chart_label(title, semanticsLabel),
          child: ExcludeSemantics(child: chart),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => _showDataDialog(context),
            icon: const Icon(
              Icons.table_chart_outlined,
              size: 18,
              semanticLabel: '',
            ),
            label: Text(l10n.a11y_view_data),
          ),
        ),
      ],
    );
  }

  Future<void> _showDataDialog(BuildContext context) {
    final l10n = context.l10n;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: Semantics(
            container: true,
            label: l10n.a11y_data_table,
            child: data.isEmpty
                ? Text(l10n.commonNoResults)
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: data.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final row = data[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(child: Text(row.label)),
                            const SizedBox(width: 12),
                            Text(
                              row.value,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.a11y_close_dialog),
          ),
        ],
      ),
    );
  }
}

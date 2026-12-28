import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/alerts_controller.dart';

/// Banner horizontal de alertas inteligentes del perfil activo en Inicio.
/// Se oculta cuando el perfil desactivó las alertas o no hay alertas nuevas.
class AlertBanner extends ConsumerWidget {
  const AlertBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeProfile = ref.watch(
      profileControllerProvider.select((s) => s.activeProfile),
    );
    if (activeProfile == null || !activeProfile.smartAlertsEnabled) {
      return const SizedBox.shrink();
    }

    final alerts =
        ref.watch(alertsProvider).valueOrNull ?? const <SmartAlert>[];
    if (alerts.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < alerts.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _AlertCard(alert: alerts[i]),
          ],
        ],
      ),
    );
  }
}

class _AlertCard extends ConsumerWidget {
  final SmartAlert alert;

  const _AlertCard({required this.alert});

  IconData get _icon {
    switch (alert.type) {
      case 'spend_increase':
        return Icons.trending_up_rounded;
      case 'budget_exceeded':
        return Icons.warning_amber_rounded;
      case 'ant_budget_exceeded':
        return Icons.savings_outlined;
      default:
        return Icons.info_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      key: ValueKey('smart_alert_${alert.alertKey}'),
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            Icon(_icon, color: scheme.onSecondaryContainer, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                alert.message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: context.l10n.txDismissAlert,
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                try {
                  await ref.read(alertsProvider.notifier).dismiss(alert);
                } on ProfileException catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(e.userMessage)));
                }
              },
              icon: Icon(
                Icons.close,
                size: 20,
                color: scheme.onSecondaryContainer,
                semanticLabel: '',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

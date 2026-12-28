import 'package:flutter/material.dart';

import '../app_theme.dart';

/// Card plana estándar del design system de Arca (elevation 0, border 1px, radius 16).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final BorderSide? borderSide;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.onLongPress,
    this.color,
    this.borderSide,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      side: borderSide ?? BorderSide(color: scheme.outlineVariant),
    );

    final content = Padding(padding: padding, child: child);

    return Material(
      color: color ?? scheme.surfaceContainer,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: (onTap != null || onLongPress != null)
          ? InkWell(onTap: onTap, onLongPress: onLongPress, child: content)
          : content,
    );
  }
}

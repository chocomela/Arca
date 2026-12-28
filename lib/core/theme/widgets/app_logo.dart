import 'package:flutter/material.dart';

/// Logo oficial de Arca (`assets/icon/logo.png`).
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 80});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icon/logo.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'Arca',
    );
  }
}

import 'package:flutter/material.dart';

/// Tokens de color del design system de Arca (Light & Dark).
///
/// Paleta basada en teal (`#0F766E`) + dorado (`#D4A017`) sobre superficie
/// pergamino (`#FDFBF7`) en modo claro y neutro oscuro (`#121414`) en oscuro.
abstract final class AppColors {
  // ---- Light ----
  static const Color lightPrimary = Color(0xFF0F766E);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFFB2DFDB);
  static const Color lightOnPrimaryContainer = Color(0xFF00201C);

  static const Color lightSecondary = Color(0xFFD4A017);
  static const Color lightOnSecondary = Color(0xFF1F1500);
  static const Color lightSecondaryContainer = Color(0xFFF2D48F);
  static const Color lightOnSecondaryContainer = Color(0xFF2A1F00);

  static const Color lightTertiary = Color(0xFF1E3A5F);
  static const Color lightOnTertiary = Color(0xFFFFFFFF);
  static const Color lightTertiaryContainer = Color(0xFFD6E3F5);
  static const Color lightOnTertiaryContainer = Color(0xFF0B1F38);

  static const Color lightSurface = Color(0xFFFDFBF7);
  static const Color lightOnSurface = Color(0xFF1A1C1C);
  static const Color lightOnSurfaceVariant = Color(0xFF424A47);
  static const Color lightSurfaceContainer = Color(0xFFF5F1E8);
  static const Color lightSurfaceContainerHigh = Color(0xFFEDE8DC);

  static const Color lightOutline = Color(0xFF6F7975);
  static const Color lightOutlineVariant = Color(0xFFC0C9C5);

  static const Color lightError = Color(0xFFB3261E);
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightErrorContainer = Color(0xFFF9DEDC);
  static const Color lightOnErrorContainer = Color(0xFF410E0B);

  static const Color lightSuccess = Color(0xFF2E7D32);
  static const Color lightWarning = Color(0xFFB45309);

  // ---- Dark ----
  static const Color darkPrimary = Color(0xFF4DB6AC);
  static const Color darkOnPrimary = Color(0xFF003731);
  static const Color darkPrimaryContainer = Color(0xFF00504A);
  static const Color darkOnPrimaryContainer = Color(0xFFB2DFDB);

  static const Color darkSecondary = Color(0xFFEBC570);
  static const Color darkOnSecondary = Color(0xFF3F2E00);
  static const Color darkSecondaryContainer = Color(0xFF5C4400);
  static const Color darkOnSecondaryContainer = Color(0xFFF2D48F);

  static const Color darkTertiary = Color(0xFF9EC0EA);
  static const Color darkOnTertiary = Color(0xFF0E2A4A);
  static const Color darkTertiaryContainer = Color(0xFF1E3A5F);
  static const Color darkOnTertiaryContainer = Color(0xFFD6E3F5);

  static const Color darkSurface = Color(0xFF121414);
  static const Color darkOnSurface = Color(0xFFE1E3E2);
  static const Color darkOnSurfaceVariant = Color(0xFFB4BCBA);
  static const Color darkSurfaceContainer = Color(0xFF1E2020);
  static const Color darkSurfaceContainerHigh = Color(0xFF2A2D2D);

  static const Color darkOutline = Color(0xFF8A938F);
  static const Color darkOutlineVariant = Color(0xFF3F4745);

  static const Color darkError = Color(0xFFF2B8B5);
  static const Color darkOnError = Color(0xFF601410);
  static const Color darkErrorContainer = Color(0xFF8C1D18);
  static const Color darkOnErrorContainer = Color(0xFFF9DEDC);

  static const Color darkSuccess = Color(0xFF81C784);
  static const Color darkWarning = Color(0xFFFBBF24);

  static Color success(Brightness brightness) =>
      brightness == Brightness.dark ? darkSuccess : lightSuccess;

  static Color warning(Brightness brightness) =>
      brightness == Brightness.dark ? darkWarning : lightWarning;
}

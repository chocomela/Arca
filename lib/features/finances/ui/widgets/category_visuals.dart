import 'package:flutter/material.dart';

/// Utilidades compartidas para representar íconos y colores de categorías.
abstract final class CategoryVisuals {
  static const Map<String, IconData> icons = {
    'restaurant': Icons.restaurant_outlined,
    'directions_bus': Icons.directions_bus_outlined,
    'sports_esports': Icons.sports_esports_outlined,
    'receipt_long': Icons.receipt_long_outlined,
    'medical_services': Icons.medical_services_outlined,
    'coffee': Icons.coffee_outlined,
    'category': Icons.category_outlined,
    'payments': Icons.payments_outlined,
    'add_card': Icons.add_card_outlined,
    'shopping_bag': Icons.shopping_bag_outlined,
    'home': Icons.home_outlined,
    'school': Icons.school_outlined,
    'flight': Icons.flight_outlined,
    'pets': Icons.pets_outlined,
    'fitness': Icons.fitness_center_outlined,
  };

  static const List<String> colorPalette = [
    '#0F766E',
    '#0284C7',
    '#2563EB',
    '#7C3AED',
    '#D97706',
    '#EA580C',
    '#DC2626',
    '#059669',
    '#475569',
  ];

  static IconData iconFor(String? iconName, {String? direction}) {
    if (iconName != null && icons.containsKey(iconName)) {
      return icons[iconName]!;
    }
    return direction == 'income'
        ? Icons.arrow_downward_rounded
        : Icons.category_outlined;
  }

  static Color? colorFromHex(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      final value = int.tryParse('FF$clean', radix: 16);
      return value == null ? null : Color(value);
    }
    if (clean.length == 8) {
      final value = int.tryParse(clean, radix: 16);
      return value == null ? null : Color(value);
    }
    return null;
  }
}

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Shared color helpers for reader categories and session hex codes.
class CategoryColors {
  CategoryColors._();

  static const Map<String, Color> _categoryColorMap = {
    'A': Colors.green,
    'B': Colors.blue,
    'C': Colors.orange,
    'D': Colors.red,
  };

  /// Returns the semantic badge color for a reader category ID (`A`–`D`).
  static Color forId(String categoryId) {
    return _categoryColorMap[categoryId] ?? Colors.grey;
  }

  /// Parses a hex color string (e.g. `#FF6B6B`) with a safe fallback.
  static Color parseHex(String colorCode, {Color fallback = Colors.deepPurple}) {
    final normalized = colorCode.trim().replaceFirst('#', '');
    final hex = normalized.length == 6 ? 'FF$normalized' : normalized;
    final parsed = int.tryParse(hex, radix: 16);
    return parsed != null ? Color(parsed) : fallback;
  }
}

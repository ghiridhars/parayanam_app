// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/theme/category_colors.dart';
import '../models/reader_category.dart';

/// Shared capacity category [ChoiceChip] selector used across reader assignment,
/// quick-assign/edit dialogs, Mahatmyam bulk assign, and waitlist entry.
class CategoryChipSelector extends StatelessWidget {
  final List<ReaderCategory> categories;
  final String? selectedCategoryId;
  final ValueChanged<ReaderCategory> onSelected;
  final String keyPrefix;
  final String Function(ReaderCategory category)? labelBuilder;
  final Color Function(String categoryId)? categoryColor;
  final double fontSize;
  final EdgeInsetsGeometry? labelPadding;
  final MaterialTapTargetSize? materialTapTargetSize;
  final List<Widget> leadingChildren;
  final List<Widget> trailingChildren;

  const CategoryChipSelector({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelected,
    required this.keyPrefix,
    this.labelBuilder,
    this.categoryColor,
    this.fontSize = 15,
    this.labelPadding,
    this.materialTapTargetSize,
    this.leadingChildren = const [],
    this.trailingChildren = const [],
  });

  @override
  Widget build(BuildContext context) {
    final colorFor = categoryColor ?? CategoryColors.forId;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ...leadingChildren,
        ...categories.map((cat) {
          final selected = selectedCategoryId == cat.id;
          final color = colorFor(cat.id);
          final labelText = labelBuilder != null
              ? labelBuilder!(cat)
              : '${cat.id} (${cat.rangeLabel})';
          return ChoiceChip(
            key: Key('$keyPrefix${cat.id}'),
            selected: selected,
            selectedColor: color,
            backgroundColor: color.withValues(alpha: 0.12),
            materialTapTargetSize: materialTapTargetSize,
            labelPadding: labelPadding,
            label: Text(
              labelText,
              softWrap: true,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : Colors.black87,
              ),
            ),
            onSelected: (_) => onSelected(cat),
          );
        }),
        ...trailingChildren,
      ],
    );
  }
}

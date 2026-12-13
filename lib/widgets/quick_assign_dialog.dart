// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/theme/category_colors.dart';
import '../core/utils/validators.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/reader_category.dart';

typedef QuickAssignResult = ({String name, ReaderCategory category});

/// Dialog shown when tapping an open Adhyayam row: asks for the reader name
/// and lets the admin confirm or change the pre-derived category.
Future<QuickAssignResult?> showQuickAssignDialog(
  BuildContext context, {
  required AdhyayamEntry entry,
  required List<ReaderCategory> categories,
  required ReaderCategory? derivedCategory,
  Color Function(String categoryId)? categoryColor,
}) {
  if (categories.isEmpty) {
    return Future<QuickAssignResult?>.value(null);
  }
  return showDialog<QuickAssignResult>(
    context: context,
    builder: (dialogContext) => _QuickAssignDialog(
      entry: entry,
      categories: categories,
      derivedCategory: derivedCategory,
      categoryColor: categoryColor ?? CategoryColors.forId,
    ),
  );
}

class _QuickAssignDialog extends StatefulWidget {
  final AdhyayamEntry entry;
  final List<ReaderCategory> categories;
  final ReaderCategory? derivedCategory;
  final Color Function(String categoryId) categoryColor;

  const _QuickAssignDialog({
    required this.entry,
    required this.categories,
    required this.derivedCategory,
    required this.categoryColor,
  });

  @override
  State<_QuickAssignDialog> createState() => _QuickAssignDialogState();
}

class _QuickAssignDialogState extends State<_QuickAssignDialog> {
  final TextEditingController _nameController = TextEditingController();
  late String _selectedCategoryId;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final derivedId = widget.derivedCategory?.id;
    final hasDerived =
        derivedId != null && widget.categories.any((c) => c.id == derivedId);
    _selectedCategoryId =
        hasDerived ? derivedId : widget.categories.first.id;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _confirm() {
    final name = _nameController.text.trim();
    final error = Validators.readerName(name);
    if (error != null) {
      setState(() => _errorText = error);
      return;
    }
    final category = widget.categories.firstWhere(
      (c) => c.id == _selectedCategoryId,
      orElse: () => widget.categories.first,
    );
    Navigator.of(context).pop((name: name, category: category));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.entry.fullTitle,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.entry.slokaCount} slokas',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('quick_assign_name_field'),
              controller: _nameController,
              autofocus: true,
              style: const TextStyle(fontSize: 18),
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Reader Name',
                labelStyle: const TextStyle(fontSize: 16),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.person),
                errorText: _errorText,
                errorStyle: const TextStyle(fontSize: 14),
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
              onSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Reader capacity',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.categories.map((cat) {
                final selected = _selectedCategoryId == cat.id;
                final color = widget.categoryColor(cat.id);
                return ChoiceChip(
                  key: Key('quick_category_chip_${cat.id}'),
                  selected: selected,
                  selectedColor: color,
                  backgroundColor: color.withValues(alpha: 0.12),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  label: Text(
                    '${cat.id} (${cat.rangeLabel})',
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : Colors.black87,
                    ),
                  ),
                  onSelected: (_) =>
                      setState(() => _selectedCategoryId = cat.id),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(fontSize: 16)),
        ),
        ElevatedButton(
          key: const Key('quick_assign_confirm_button'),
          onPressed: _confirm,
          style: ElevatedButton.styleFrom(minimumSize: const Size(96, 48)),
          child: const Text('Assign', style: TextStyle(fontSize: 18)),
        ),
      ],
    );
  }
}

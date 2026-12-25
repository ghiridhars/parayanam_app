// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/theme/category_colors.dart';
import '../core/utils/validators.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/reader.dart';
import '../models/reader_category.dart';
import '../models/saved_reader.dart';
import '../models/waitlist_entry.dart';
import 'category_chip_selector.dart';
import 'reader_name_autocomplete_field.dart';

typedef QuickAssignResult = ({String name, ReaderCategory category});

typedef EditAssignedReaderResult = ({
  String name,
  ReaderCategory category,
  bool isSponsorAssignment,
  String? swappedWaitlistEntryId,
});

/// Dialog shown when editing an already-assigned Adhyayam row: lets the admin
/// rename the reader, adjust capacity/Sponsor tag, or swap directly with a
/// waitlisted reader without deleting first.
Future<EditAssignedReaderResult?> showEditAssignedReaderDialog(
  BuildContext context, {
  required AdhyayamEntry entry,
  required Reader currentReader,
  required List<ReaderCategory> categories,
  List<WaitlistEntry> dayWaitlist = const [],
  List<SavedReader> savedReaders = const [],
  VoidCallback? onCarryForward,
  Color Function(String categoryId)? categoryColor,
}) {
  if (categories.isEmpty) {
    return Future<EditAssignedReaderResult?>.value(null);
  }
  return showDialog<EditAssignedReaderResult>(
    context: context,
    builder: (dialogContext) => _EditAssignedReaderDialog(
      entry: entry,
      currentReader: currentReader,
      categories: categories,
      dayWaitlist: dayWaitlist,
      savedReaders: savedReaders,
      onCarryForward: onCarryForward,
      categoryColor: categoryColor ?? CategoryColors.forId,
    ),
  );
}

/// Dialog shown when tapping an open Adhyayam row: asks for the reader name
/// and lets the admin confirm or change the pre-derived category.
Future<QuickAssignResult?> showQuickAssignDialog(
  BuildContext context, {
  required AdhyayamEntry entry,
  required List<ReaderCategory> categories,
  required ReaderCategory? derivedCategory,
  List<SavedReader> savedReaders = const [],
  VoidCallback? onCarryForward,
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
      savedReaders: savedReaders,
      onCarryForward: onCarryForward,
      categoryColor: categoryColor ?? CategoryColors.forId,
    ),
  );
}

class _QuickAssignDialog extends StatefulWidget {
  final AdhyayamEntry entry;
  final List<ReaderCategory> categories;
  final ReaderCategory? derivedCategory;
  final List<SavedReader> savedReaders;
  final VoidCallback? onCarryForward;
  final Color Function(String categoryId) categoryColor;

  const _QuickAssignDialog({
    required this.entry,
    required this.categories,
    required this.derivedCategory,
    required this.savedReaders,
    required this.onCarryForward,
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
            '${widget.entry.slokaCount} slokas${widget.entry.hasTargetTime ? ' • Target ${widget.entry.targetTimeLabel}' : ''}',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReaderNameAutocompleteField(
                fieldKey: const Key('quick_assign_name_field'),
              controller: _nameController,
              savedReaders: widget.savedReaders,
              autofocus: true,
              errorText: _errorText,
              categoryColor: widget.categoryColor,
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
              onSavedReaderSelected: (saved) {
                setState(() {
                  if (widget.categories.any((c) => c.id == saved.categoryId)) {
                    _selectedCategoryId = saved.categoryId;
                  }
                  _errorText = null;
                });
              },
              onSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Reader capacity',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            CategoryChipSelector(
              categories: widget.categories,
              selectedCategoryId: _selectedCategoryId,
              keyPrefix: 'quick_category_chip_',
              categoryColor: widget.categoryColor,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (cat) =>
                  setState(() => _selectedCategoryId = cat.id),
            ),
            ],
          ),
        ),
      ),
      actionsOverflowButtonSpacing: 8,
      actions: [
        if (widget.onCarryForward != null)
          TextButton.icon(
            key: const Key('dialog_carry_forward_button'),
            onPressed: () {
              Navigator.of(context).pop();
              widget.onCarryForward!();
            },
            icon: const Icon(Icons.redo_rounded),
            label: const Text('Carry Forward'),
          ),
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

class _EditAssignedReaderDialog extends StatefulWidget {
  final AdhyayamEntry entry;
  final Reader currentReader;
  final List<ReaderCategory> categories;
  final List<WaitlistEntry> dayWaitlist;
  final List<SavedReader> savedReaders;
  final VoidCallback? onCarryForward;
  final Color Function(String categoryId) categoryColor;

  const _EditAssignedReaderDialog({
    required this.entry,
    required this.currentReader,
    required this.categories,
    required this.dayWaitlist,
    required this.savedReaders,
    required this.onCarryForward,
    required this.categoryColor,
  });

  @override
  State<_EditAssignedReaderDialog> createState() =>
      _EditAssignedReaderDialogState();
}

class _EditAssignedReaderDialogState extends State<_EditAssignedReaderDialog> {
  late final TextEditingController _nameController;
  late String _selectedCategoryId;
  late bool _isSponsor;
  String? _swappedWaitlistEntryId;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentReader.name);
    final currentCatId = widget.currentReader.categoryId;
    final hasCurrent = widget.categories.any((c) => c.id == currentCatId);
    _selectedCategoryId =
        hasCurrent ? currentCatId : widget.categories.first.id;
    _isSponsor = widget.currentReader.isSponsorAssignment;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _selectWaitlistSwap(WaitlistEntry entry) {
    setState(() {
      _nameController.text = entry.name;
      if (entry.preferredCategoryId != null &&
          widget.categories.any((c) => c.id == entry.preferredCategoryId)) {
        _selectedCategoryId = entry.preferredCategoryId!;
      }
      _isSponsor = false;
      _swappedWaitlistEntryId = entry.id;
      _errorText = null;
    });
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
    Navigator.of(context).pop((
      name: name,
      category: category,
      isSponsorAssignment: _isSponsor,
      swappedWaitlistEntryId: _swappedWaitlistEntryId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final showSponsorToggle =
        widget.entry.isImportant || widget.currentReader.isSponsorAssignment;

    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Edit Assigned Reader',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.entry.fullTitle} • ${widget.entry.slokaCount} slokas${widget.entry.hasTargetTime ? ' • Target ${widget.entry.targetTimeLabel}' : ''}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReaderNameAutocompleteField(
                fieldKey: const Key('edit_reader_name_field'),
              controller: _nameController,
              savedReaders: widget.savedReaders,
              autofocus: true,
              errorText: _errorText,
              categoryColor: widget.categoryColor,
              onChanged: (_) {
                if (_errorText != null || _swappedWaitlistEntryId != null) {
                  setState(() {
                    _errorText = null;
                    _swappedWaitlistEntryId = null;
                  });
                }
              },
              onSavedReaderSelected: (saved) {
                setState(() {
                  if (widget.categories.any((c) => c.id == saved.categoryId)) {
                    _selectedCategoryId = saved.categoryId;
                  }
                  _swappedWaitlistEntryId = null;
                  _errorText = null;
                });
              },
              onSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Reader capacity',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            CategoryChipSelector(
              categories: widget.categories,
              selectedCategoryId: _selectedCategoryId,
              keyPrefix: 'quick_category_chip_',
              categoryColor: widget.categoryColor,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (cat) =>
                  setState(() => _selectedCategoryId = cat.id),
            ),
            if (showSponsorToggle) ...[
              const SizedBox(height: 12),
              SwitchListTile(
                key: const Key('edit_sponsor_switch'),
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Sponsor assignment',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Highlights this slot with the Sponsor badge',
                  style: TextStyle(fontSize: 13),
                ),
                value: _isSponsor,
                onChanged: (value) => setState(() => _isSponsor = value),
              ),
            ],
            if (widget.dayWaitlist.isNotEmpty) ...[
              const Divider(height: 24),
              const Text(
                'Or Swap from Waitlist',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Tap a waitlisted reader to replace this slot in one step:',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.dayWaitlist.map((w) {
                  final isSelectedSwap = _swappedWaitlistEntryId == w.id;
                  return ActionChip(
                    key: Key('swap_waitlist_chip_${w.id}'),
                    avatar: Icon(
                      isSelectedSwap
                          ? Icons.check_circle
                          : Icons.swap_horiz_rounded,
                      size: 18,
                      color: isSelectedSwap
                          ? Colors.deepPurple.shade800
                          : Colors.deepPurple,
                    ),
                    backgroundColor: isSelectedSwap
                        ? Colors.deepPurple.shade100
                        : Colors.deepPurple.shade50,
                    side: BorderSide(
                      color: isSelectedSwap
                          ? Colors.deepPurple
                          : Colors.deepPurple.shade200,
                      width: isSelectedSwap ? 1.5 : 1,
                    ),
                    label: Text(
                      w.preferredCategoryId != null
                          ? '${w.name} (${w.preferredCategoryId})'
                          : w.name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.deepPurple.shade900,
                      ),
                    ),
                    onPressed: () => _selectWaitlistSwap(w),
                  );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
      actionsOverflowButtonSpacing: 8,
      actions: [
        if (widget.onCarryForward != null)
          TextButton.icon(
            key: const Key('dialog_carry_forward_button'),
            onPressed: () {
              Navigator.of(context).pop();
              widget.onCarryForward!();
            },
            icon: const Icon(Icons.redo_rounded),
            label: const Text('Carry Forward'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(fontSize: 16)),
        ),
        ElevatedButton(
          key: const Key('edit_reader_save_button'),
          onPressed: _confirm,
          style: ElevatedButton.styleFrom(minimumSize: const Size(96, 48)),
          child: Text(
            _swappedWaitlistEntryId != null ? 'Swap & Save' : 'Save',
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    );
  }
}

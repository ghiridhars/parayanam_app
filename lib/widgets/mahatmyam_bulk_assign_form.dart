// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/utils/validators.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/reader_category.dart';
import '../models/saved_reader.dart';
import 'category_chip_selector.dart';
import 'reader_name_autocomplete_field.dart';

/// Bulk multi-Adhyayam assignment form used on Mahatmyam Eve (`Day 0`), where
/// fewer readers attend and one reader may be assigned multiple Adhyayams.
class MahatmyamBulkAssignForm extends StatefulWidget {
  final List<ReaderCategory> categories;
  final List<AdhyayamEntry> unassigned;
  final Set<String> initialSelectedIds;
  final List<SavedReader> savedReaders;
  final Future<String?> Function(
    String name,
    ReaderCategory category,
    List<AdhyayamEntry> entries,
  ) onSubmit;

  const MahatmyamBulkAssignForm({
    super.key,
    required this.categories,
    required this.unassigned,
    required this.onSubmit,
    this.initialSelectedIds = const {},
    this.savedReaders = const [],
  });

  @override
  State<MahatmyamBulkAssignForm> createState() =>
      _MahatmyamBulkAssignFormState();
}

class _MahatmyamBulkAssignFormState extends State<MahatmyamBulkAssignForm> {
  final TextEditingController _nameController = TextEditingController();
  late String _selectedCategoryId;
  late Set<String> _selectedIds;
  String? _errorText;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId =
        widget.categories.isNotEmpty ? widget.categories.first.id : 'A';
    final validIds = widget.unassigned.map((e) => e.id).toSet();
    _selectedIds = widget.initialSelectedIds.intersection(validIds).toSet();
    if (_selectedIds.isEmpty && widget.unassigned.isNotEmpty) {
      _selectedIds.add(widget.unassigned.first.id);
    }
  }

  @override
  void didUpdateWidget(covariant MahatmyamBulkAssignForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final validIds = widget.unassigned.map((e) => e.id).toSet();
    final initialChanged =
        widget.initialSelectedIds.length !=
            oldWidget.initialSelectedIds.length ||
        !widget.initialSelectedIds.containsAll(oldWidget.initialSelectedIds);
    if (initialChanged) {
      _selectedIds = widget.initialSelectedIds.intersection(validIds).toSet();
    } else {
      _selectedIds.removeWhere((id) => !validIds.contains(id));
    }
    if (!widget.categories.any((c) => c.id == _selectedCategoryId) &&
        widget.categories.isNotEmpty) {
      _selectedCategoryId = widget.categories.first.id;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  List<AdhyayamEntry> get _selectedEntries => widget.unassigned
      .where((e) => _selectedIds.contains(e.id))
      .toList(growable: false);

  int get _selectedSlokas =>
      _selectedEntries.fold(0, (sum, e) => sum + e.slokaCount);

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    String? error = Validators.readerName(name);
    if (error == null && _selectedEntries.isEmpty) {
      error = 'Select at least one Mahatmyam Adhyayam';
    }
    if (error == null && widget.categories.isEmpty) {
      error = 'No reader categories configured';
    }
    if (error != null) {
      setState(() => _errorText = error);
      return;
    }

    final category = widget.categories.firstWhere(
      (c) => c.id == _selectedCategoryId,
      orElse: () => widget.categories.first,
    );

    setState(() {
      _errorText = null;
      _isSubmitting = true;
    });
    final submitError = await widget.onSubmit(name, category, _selectedEntries);
    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      if (submitError == null) {
        _nameController.clear();
        _selectedIds.clear();
        _errorText = null;
      } else {
        _errorText = submitError;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.unassigned.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green.shade300),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green.shade700, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'All Mahatmyam Adhyayams have been assigned!',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade900,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ReaderNameAutocompleteField(
          fieldKey: const Key('bulk_assign_name_field'),
          controller: _nameController,
          savedReaders: widget.savedReaders,
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
          onSavedReaderSelected: (saved) {
            setState(() {
              if (widget.categories.any((c) => c.id == saved.categoryId)) {
                _selectedCategoryId = saved.categoryId;
              }
              _errorText = null;
            });
          },
        ),
        const SizedBox(height: 14),
        const Text(
          'Reader Category',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        CategoryChipSelector(
          categories: widget.categories,
          selectedCategoryId: _selectedCategoryId,
          keyPrefix: 'bulk_cat_chip_',
          fontSize: 14,
          onSelected: (cat) => setState(() => _selectedCategoryId = cat.id),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Select Adhyayams (${_selectedEntries.length}/${widget.unassigned.length})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton(
              key: const Key('bulk_select_all_button'),
              onPressed: () {
                setState(() {
                  if (_selectedIds.length == widget.unassigned.length) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds = widget.unassigned.map((e) => e.id).toSet();
                  }
                  _errorText = null;
                });
              },
              child: Text(
                _selectedIds.length == widget.unassigned.length
                    ? 'Clear All'
                    : 'Select All',
              ),
            ),
          ],
        ),
        ...widget.unassigned.map((entry) {
          final checked = _selectedIds.contains(entry.id);
          return CheckboxListTile(
            key: ValueKey('bulk_form_check_${entry.id}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: checked,
            title: Text(
              entry.fullTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            subtitle: Text('${entry.slokaCount} slokas'),
            onChanged: (val) {
              setState(() {
                if (val == true) {
                  _selectedIds.add(entry.id);
                } else {
                  _selectedIds.remove(entry.id);
                }
                _errorText = null;
              });
            },
          );
        }),
        if (_selectedEntries.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.deepPurple.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Selected: ${_selectedEntries.length} Adhyayam${_selectedEntries.length == 1 ? '' : 's'} • $_selectedSlokas slokas total',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.deepPurple.shade900,
              ),
            ),
          ),
        ],
        if (_errorText != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorText!,
            key: const Key('bulk_assign_error'),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Colors.red.shade800,
            ),
          ),
        ],
        const SizedBox(height: 14),
        ElevatedButton.icon(
          key: const Key('bulk_assign_submit_button'),
          onPressed: _isSubmitting ? null : _submit,
          icon: const Icon(Icons.playlist_add_check),
          label: Text(
            'Assign ${_selectedEntries.length} Adhyayam${_selectedEntries.length == 1 ? '' : 's'}',
            style: const TextStyle(fontSize: 18),
          ),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

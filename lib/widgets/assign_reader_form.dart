// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/theme/category_colors.dart';
import '../core/utils/validators.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/reader_category.dart';
import '../models/saved_reader.dart';
import 'category_chip_selector.dart';
import 'reader_name_autocomplete_field.dart';

/// Self-contained "Add Reader" form for canonical Saptaham days.
///
/// Flow: reader name -> category chip (or Waitlist) -> auto-suggested Adhyayam
/// (with optional manual override) -> assign / queue to waitlist.
class AssignReaderForm extends StatefulWidget {
  static const String waitlistCategoryId = 'WAITLIST';

  final List<ReaderCategory> categories;
  final List<AdhyayamEntry> unassigned;
  final int currentDay;
  final int totalDays;
  final Color Function(String categoryId)? categoryColor;

  /// Saves the assignment and returns `null` on success or an error message on failure.
  final Future<String?> Function(
    String name,
    ReaderCategory category,
    AdhyayamEntry entry,
  ) onSubmit;

  /// Optional callback enabling the "Waitlist" category chip directly inside
  /// this form. Returns `null` on success or an error message on failure.
  final Future<String?> Function(
    String name,
    String? preferredCategoryId,
  )? onSubmitWaitlist;

  /// When true (and [onSubmitWaitlist] is provided), pre-selects the Waitlist
  /// category chip when the form opens.
  final bool initialWaitlistMode;

  /// Session-scoped saved readers for type-ahead autocomplete.
  final List<SavedReader> savedReaders;

  /// Notifies the parent about the currently suggested/selected Adhyayam id
  /// so it can highlight the matching row.
  final ValueChanged<String?>? onSelectedAdhyayamChanged;
  final VoidCallback? onGoToNextDay;

  const AssignReaderForm({
    super.key,
    required this.categories,
    required this.unassigned,
    required this.currentDay,
    required this.totalDays,
    required this.onSubmit,
    this.onSubmitWaitlist,
    this.initialWaitlistMode = false,
    this.savedReaders = const [],
    this.categoryColor,
    this.onSelectedAdhyayamChanged,
    this.onGoToNextDay,
  });

  @override
  State<AssignReaderForm> createState() => _AssignReaderFormState();
}

class _AssignReaderFormState extends State<AssignReaderForm> {
  final TextEditingController _nameController = TextEditingController();
  String? _selectedCategoryId;
  String? _selectedAdhyayamId;
  String? _waitlistPreferredCategoryId;
  bool _isManualOverride = false;
  AdhyayamSuggestion? _suggestion;
  String? _errorText;
  bool _isSubmitting = false;

  bool get _hasWaitlistSupport => widget.onSubmitWaitlist != null;

  bool get _isWaitlistSelected =>
      _hasWaitlistSupport &&
      _selectedCategoryId == AssignReaderForm.waitlistCategoryId;

  ReaderCategory? get _selectedCategory {
    if (_isWaitlistSelected) return null;
    for (final c in widget.categories) {
      if (c.id == _selectedCategoryId) return c;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    if (_hasWaitlistSupport &&
        (widget.initialWaitlistMode || widget.unassigned.isEmpty)) {
      _selectedCategoryId = AssignReaderForm.waitlistCategoryId;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AssignReaderForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previousId = _selectedAdhyayamId;

    if (widget.unassigned.isEmpty && _hasWaitlistSupport) {
      _selectedCategoryId = AssignReaderForm.waitlistCategoryId;
      _selectedAdhyayamId = null;
      _isManualOverride = false;
      _suggestion = null;
    } else if (_isWaitlistSelected) {
      _selectedAdhyayamId = null;
      _isManualOverride = false;
      _suggestion = null;
    } else {
      final category = _selectedCategory;
      if (category == null) {
        _selectedCategoryId = null;
        _selectedAdhyayamId = null;
        _isManualOverride = false;
        _suggestion = null;
      } else {
        final stillValid =
            widget.unassigned.any((a) => a.id == _selectedAdhyayamId);
        if (!stillValid && _selectedAdhyayamId != null) {
          _selectedAdhyayamId = null;
          _isManualOverride = false;
        }

        _suggestion = BhagavatamSchedule.suggestAdhyayam(
          unassigned: widget.unassigned,
          category: category,
        );
        if (!_isManualOverride) {
          _selectedAdhyayamId = _suggestion?.adhyayam.id;
        } else if (_selectedAdhyayamId == _suggestion?.adhyayam.id) {
          _isManualOverride = false;
        }
      }
    }

    if (_selectedAdhyayamId != previousId) {
      _notifyParentLater();
    }
  }

  void _notifyParentLater() {
    if (widget.onSelectedAdhyayamChanged == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onSelectedAdhyayamChanged?.call(_selectedAdhyayamId);
    });
  }

  int _remainingFor(ReaderCategory category) => widget.unassigned
      .where((a) => category.matchesSlokaCount(a.slokaCount))
      .length;

  void _selectCategory(ReaderCategory category) {
    final suggestion = BhagavatamSchedule.suggestAdhyayam(
      unassigned: widget.unassigned,
      category: category,
    );
    setState(() {
      _selectedCategoryId = category.id;
      _suggestion = suggestion;
      _selectedAdhyayamId = suggestion?.adhyayam.id;
      _isManualOverride = false;
      _errorText = null;
    });
    widget.onSelectedAdhyayamChanged?.call(_selectedAdhyayamId);
  }

  void _selectWaitlist() {
    setState(() {
      _selectedCategoryId = AssignReaderForm.waitlistCategoryId;
      _suggestion = null;
      _selectedAdhyayamId = null;
      _isManualOverride = false;
      _errorText = null;
    });
    widget.onSelectedAdhyayamChanged?.call(null);
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (_isWaitlistSelected) {
      final error = Validators.readerName(name);
      if (error != null) {
        setState(() => _errorText = error);
        return;
      }
      setState(() {
        _errorText = null;
        _isSubmitting = true;
      });
      final submitError =
          await widget.onSubmitWaitlist!(name, _waitlistPreferredCategoryId);
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        if (submitError == null) {
          _nameController.clear();
          _waitlistPreferredCategoryId = null;
          _errorText = null;
          if (widget.unassigned.isNotEmpty && !widget.initialWaitlistMode) {
            _selectedCategoryId = null;
          }
        } else {
          _errorText = submitError;
        }
      });
      return;
    }

    String? error = Validators.readerName(name);
    if (error == null && _selectedCategory == null) {
      error = 'Please select a category';
    } else if (error == null && _selectedAdhyayamId == null) {
      error = 'Please select an Adhyayam to assign';
    }

    if (error != null) {
      setState(() => _errorText = error);
      return;
    }

    final entry = widget.unassigned
        .where((a) => a.id == _selectedAdhyayamId)
        .firstOrNull;
    if (entry == null) {
      setState(() => _errorText = 'Selected Adhyayam is no longer available');
      return;
    }

    setState(() {
      _errorText = null;
      _isSubmitting = true;
    });
    final submitError = await widget.onSubmit(name, _selectedCategory!, entry);
    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      if (submitError == null) {
        _nameController.clear();
        _selectedCategoryId = null;
        _selectedAdhyayamId = null;
        _suggestion = null;
        _isManualOverride = false;
        _errorText = null;
      } else {
        _errorText = submitError;
      }
    });
    if (submitError == null) {
      widget.onSelectedAdhyayamChanged?.call(null);
    }
  }

  Widget _buildAllAssignedBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green.shade700, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'All Adhyayams for ${BhagavatamSchedule.dayLabel(widget.currentDay)} have been assigned!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade900,
                  ),
                ),
              ),
            ],
          ),
          if (widget.currentDay < widget.totalDays &&
              widget.onGoToNextDay != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: widget.onGoToNextDay,
              icon: const Icon(Icons.arrow_forward),
              label: Text(
                'Go to Day ${widget.currentDay + 1}',
                style: const TextStyle(fontSize: 18),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorFor = widget.categoryColor ?? CategoryColors.forId;
    final allAssigned = widget.unassigned.isEmpty;

    if (allAssigned && !_hasWaitlistSupport) {
      return _buildAllAssignedBanner();
    }

    final effectiveAdhyayamId =
        widget.unassigned.any((a) => a.id == _selectedAdhyayamId)
            ? _selectedAdhyayamId
            : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (allAssigned) ...[
          _buildAllAssignedBanner(),
          const SizedBox(height: 16),
        ],
        ReaderNameAutocompleteField(
          fieldKey: const Key('assign_reader_name_field'),
          controller: _nameController,
          savedReaders: widget.savedReaders,
          categoryColor: colorFor,
          onChanged: (_) {
            if (_errorText != null) {
              setState(() => _errorText = null);
            }
          },
          onSavedReaderSelected: (saved) {
            final matchedCat = widget.categories
                .where((c) => c.id == saved.categoryId)
                .firstOrNull;
            if (_isWaitlistSelected) {
              setState(() {
                _waitlistPreferredCategoryId = matchedCat?.id;
                _errorText = null;
              });
            } else if (matchedCat != null && !allAssigned) {
              _selectCategory(matchedCat);
            } else if (_errorText != null) {
              setState(() => _errorText = null);
            }
          },
        ),
        const SizedBox(height: 16),
        Text(
          allAssigned ? 'Queue overflow reader' : 'Reader capacity',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        CategoryChipSelector(
          categories: allAssigned ? const [] : widget.categories,
          selectedCategoryId: _selectedCategoryId,
          keyPrefix: 'category_chip_',
          categoryColor: colorFor,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          labelBuilder: (cat) =>
              '${cat.id} (${cat.rangeLabel}) • ${_remainingFor(cat)} left',
          onSelected: _selectCategory,
          trailingChildren: [
            if (_hasWaitlistSupport)
              ChoiceChip(
                key: const Key('category_chip_WAITLIST'),
                selected: _isWaitlistSelected,
                selectedColor: Colors.deepPurple,
                backgroundColor: Colors.deepPurple.withValues(alpha: 0.12),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                labelPadding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                avatar: Icon(
                  Icons.hourglass_top,
                  size: 18,
                  color: _isWaitlistSelected ? Colors.white : Colors.deepPurple,
                ),
                label: Text(
                  'Waitlist',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _isWaitlistSelected ? Colors.white : Colors.black87,
                  ),
                ),
                onSelected: (_) => _selectWaitlist(),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_isWaitlistSelected) ...[
          Container(
            key: const Key('assign_waitlist_info_box'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.deepPurple.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.deepPurple.shade200),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.hourglass_top,
                  size: 20,
                  color: Colors.deepPurple.shade700,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Adds reader to this day\'s Waitlist queue so they can be promoted in 1 tap if someone backs out.',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.deepPurple.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (widget.categories.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Preferred capacity (optional)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('assign_waitlist_pref_any'),
                  label: const Text('Any'),
                  selected: _waitlistPreferredCategoryId == null,
                  onSelected: (_) =>
                      setState(() => _waitlistPreferredCategoryId = null),
                ),
                ...widget.categories.map((cat) {
                  return ChoiceChip(
                    key: Key('assign_waitlist_pref_${cat.id}'),
                    label: Text('${cat.id} (${cat.rangeLabel})'),
                    selected: _waitlistPreferredCategoryId == cat.id,
                    onSelected: (_) =>
                        setState(() => _waitlistPreferredCategoryId = cat.id),
                  );
                }),
              ],
            ),
          ],
        ] else ...[
          InputDecorator(
            decoration: InputDecoration(
              labelText: _isManualOverride
                  ? 'Adhyayam (manual override)'
                  : 'Adhyayam (auto-suggested)',
              labelStyle: const TextStyle(fontSize: 16),
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.menu_book),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const Key('adhyayam_dropdown'),
                value: effectiveAdhyayamId,
                isExpanded: true,
                itemHeight: null,
                hint: const Text(
                  'Pick a capacity to auto-suggest',
                  style: TextStyle(fontSize: 16),
                ),
                selectedItemBuilder: (context) => widget.unassigned
                    .map(
                      (e) => Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${e.fullTitle} — ${e.slokaCount} slokas',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                items: widget.unassigned.map((e) {
                  final natural = BhagavatamSchedule.matchCategoryForSlokas(
                    e.slokaCount,
                    widget.categories,
                  );
                  return DropdownMenuItem<String>(
                    value: e.id,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            e.fullTitle,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${e.slokaCount} slokas${natural != null ? ' (${natural.id})' : ''}${e.hasTargetTime ? ' • Target ${e.targetTimeLabel}' : ''}',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _selectedAdhyayamId = value;
                    _isManualOverride = _suggestion?.adhyayam.id != value;
                    _errorText = null;
                  });
                  widget.onSelectedAdhyayamChanged?.call(value);
                },
              ),
            ),
          ),
          if (_suggestion != null && !_isManualOverride) ...[
            const SizedBox(height: 8),
            if (_suggestion!.isExactCategoryMatch)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_awesome,
                      size: 20, color: Colors.green.shade700),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Auto-suggested first available match',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.green.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline,
                        size: 22, color: Colors.amber.shade900),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _suggestion!.fallbackNotice ??
                            'Suggesting closest available Adhyayam on this day.',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.amber.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (_isManualOverride && _suggestion != null) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedAdhyayamId = _suggestion!.adhyayam.id;
                    _isManualOverride = false;
                  });
                  widget.onSelectedAdhyayamChanged?.call(_selectedAdhyayamId);
                },
                icon: const Icon(Icons.restore),
                label: Text(
                  'Reset to Auto-Suggested (${_suggestion!.adhyayam.compactTitle})',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ],
        ],
        if (_errorText != null) ...[
          const SizedBox(height: 10),
          Text(
            _errorText!,
            key: const Key('assign_reader_error'),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.red.shade800,
            ),
          ),
        ],
        const SizedBox(height: 16),
        ElevatedButton.icon(
          key: const Key('assign_reader_button'),
          onPressed: _isSubmitting ? null : _submit,
          icon: Icon(
            _isWaitlistSelected ? Icons.person_add_alt_1 : Icons.add,
          ),
          label: Text(
            _isWaitlistSelected ? 'Add to Waitlist' : 'Assign Reader',
            style: const TextStyle(fontSize: 18),
          ),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            backgroundColor: _isWaitlistSelected
                ? Colors.deepPurple
                : Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

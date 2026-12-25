// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/reader.dart';

enum CarryForwardMode { whole, partial }

typedef CarryForwardDialogResult = ({
  List<AdhyayamEntry> wholeEntries,
  AdhyayamEntry? partialEntry,
  int? lastCompletedSloka,
});

/// Dialog letting the coordinator carry forward unfinished whole Adhyayams
/// and/or split an interrupted Adhyayam at the last completed sloka from
/// [fromDay] to [toDay].
Future<CarryForwardDialogResult?> showCarryForwardDialog(
  BuildContext context, {
  required int fromDay,
  required int toDay,
  required List<AdhyayamEntry> activeEntries,
  required Map<String, Reader> assignedByAdhyayamId,
  Set<String> initialSelectedIds = const {},
  String? initialPartialEntryId,
  CarryForwardMode initialMode = CarryForwardMode.whole,
}) {
  if (activeEntries.isEmpty) {
    return Future<CarryForwardDialogResult?>.value(null);
  }
  return showDialog<CarryForwardDialogResult>(
    context: context,
    builder: (dialogContext) => _CarryForwardDialog(
      fromDay: fromDay,
      toDay: toDay,
      activeEntries: activeEntries,
      assignedByAdhyayamId: assignedByAdhyayamId,
      initialSelectedIds: initialSelectedIds,
      initialPartialEntryId: initialPartialEntryId,
      initialMode: initialMode,
    ),
  );
}

class _CarryForwardDialog extends StatefulWidget {
  final int fromDay;
  final int toDay;
  final List<AdhyayamEntry> activeEntries;
  final Map<String, Reader> assignedByAdhyayamId;
  final Set<String> initialSelectedIds;
  final String? initialPartialEntryId;
  final CarryForwardMode initialMode;

  const _CarryForwardDialog({
    required this.fromDay,
    required this.toDay,
    required this.activeEntries,
    required this.assignedByAdhyayamId,
    required this.initialSelectedIds,
    required this.initialPartialEntryId,
    required this.initialMode,
  });

  @override
  State<_CarryForwardDialog> createState() => _CarryForwardDialogState();
}

class _CarryForwardDialogState extends State<_CarryForwardDialog> {
  final TextEditingController _slokaController = TextEditingController();
  late CarryForwardMode _mode;
  late Set<String> _selectedIds;
  String? _partialEntryId;
  bool _alsoCarryRemaining = true;
  String? _errorText;

  List<AdhyayamEntry> get _splittableEntries =>
      widget.activeEntries.where((e) => e.slokaCount >= 2).toList();

  AdhyayamEntry? get _selectedPartialEntry => _splittableEntries
      .where((e) => e.id == _partialEntryId)
      .firstOrNull;

  List<AdhyayamEntry> _entriesAfter(AdhyayamEntry entry) {
    final idx = widget.activeEntries.indexWhere((e) => e.id == entry.id);
    if (idx == -1 || idx >= widget.activeEntries.length - 1) return const [];
    return widget.activeEntries.sublist(idx + 1);
  }

  @override
  void initState() {
    super.initState();
    final validIds = widget.activeEntries.map((e) => e.id).toSet();
    _selectedIds = widget.initialSelectedIds.intersection(validIds).toSet();
    final splittable = _splittableEntries;
    if (splittable.isNotEmpty) {
      final hasInitial = widget.initialPartialEntryId != null &&
          splittable.any((e) => e.id == widget.initialPartialEntryId);
      _partialEntryId =
          hasInitial ? widget.initialPartialEntryId : splittable.last.id;
    }
    _mode = (widget.initialMode == CarryForwardMode.partial &&
            splittable.isNotEmpty)
        ? CarryForwardMode.partial
        : CarryForwardMode.whole;
  }

  @override
  void dispose() {
    _slokaController.dispose();
    super.dispose();
  }

  void _selectOpenOnly() {
    setState(() {
      _selectedIds = widget.activeEntries
          .where((e) => !widget.assignedByAdhyayamId.containsKey(e.id))
          .map((e) => e.id)
          .toSet();
      _errorText = null;
    });
  }

  void _selectFromHere(int startIndex) {
    setState(() {
      for (int i = startIndex; i < widget.activeEntries.length; i++) {
        _selectedIds.add(widget.activeEntries[i].id);
      }
      _errorText = null;
    });
  }

  void _confirm() {
    if (_mode == CarryForwardMode.whole) {
      final chosen = widget.activeEntries
          .where((e) => _selectedIds.contains(e.id))
          .toList(growable: false);
      if (chosen.isEmpty) {
        setState(
          () => _errorText = 'Select at least one Adhyayam to carry forward.',
        );
        return;
      }
      Navigator.of(context).pop((
        wholeEntries: chosen,
        partialEntry: null,
        lastCompletedSloka: null,
      ));
      return;
    }

    final partial = _selectedPartialEntry;
    if (partial == null) {
      setState(() => _errorText = 'Select an Adhyayam to split.');
      return;
    }
    final parsed = int.tryParse(_slokaController.text.trim());
    if (parsed == null ||
        parsed < partial.startSloka ||
        parsed >= partial.endSloka) {
      setState(
        () => _errorText =
            'Enter a completed sloka between ${partial.startSloka} and ${partial.endSloka - 1}.',
      );
      return;
    }

    final trailing =
        _alsoCarryRemaining ? _entriesAfter(partial) : const <AdhyayamEntry>[];
    Navigator.of(context).pop((
      wholeEntries: trailing,
      partialEntry: partial,
      lastCompletedSloka: parsed,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final fromLabel = BhagavatamSchedule.dayLabel(widget.fromDay);
    final toLabel = BhagavatamSchedule.dayLabel(widget.toDay);
    final splittable = _splittableEntries;

    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Carry Forward to $toLabel',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            'Move unfinished reading from $fromLabel so it can be assigned on $toLabel.',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<CarryForwardMode>(
                showSelectedIcon: false,
                segments: [
                  const ButtonSegment<CarryForwardMode>(
                    value: CarryForwardMode.whole,
                    label: Text(
                      'Whole Adhyayams',
                      key: Key('cf_mode_whole'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ButtonSegment<CarryForwardMode>(
                    value: CarryForwardMode.partial,
                    enabled: splittable.isNotEmpty,
                    label: const Text(
                      'Partial Slokas',
                      key: Key('cf_mode_partial'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (sel) {
                  setState(() {
                    _mode = sel.first;
                    _errorText = null;
                  });
                },
              ),
              const SizedBox(height: 12),
              if (_mode == CarryForwardMode.whole)
                _buildWholeBody(toLabel)
              else
                _buildPartialBody(fromLabel, toLabel, splittable),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  key: const Key('carry_forward_error'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade800,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(fontSize: 16)),
        ),
        ElevatedButton.icon(
          key: const Key('confirm_carry_forward_button'),
          onPressed: _confirm,
          icon: const Icon(Icons.redo_rounded),
          label: Text('Move to $toLabel'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(120, 46),
            backgroundColor: Colors.deepOrange.shade700,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildWholeBody(String toLabel) {
    final hasAssignedSelected = _selectedIds
        .any((id) => widget.assignedByAdhyayamId.containsKey(id));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            TextButton(
              key: const Key('cf_select_open_button'),
              onPressed: _selectOpenOnly,
              child: const Text('Select Open'),
            ),
            TextButton(
              key: const Key('cf_select_all_button'),
              onPressed: () => setState(() {
                _selectedIds = widget.activeEntries.map((e) => e.id).toSet();
                _errorText = null;
              }),
              child: const Text('Select All'),
            ),
            TextButton(
              key: const Key('cf_clear_button'),
              onPressed: () => setState(() {
                _selectedIds.clear();
                _errorText = null;
              }),
              child: const Text('Clear'),
            ),
          ],
        ),
        if (hasAssignedSelected)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.shade400),
            ),
            child: Text(
              'Selected chapters with assigned readers will be unallocated on this day so a new reader can be assigned on $toLabel.',
              style: TextStyle(fontSize: 13, color: Colors.amber.shade900),
            ),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: widget.activeEntries.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final entry = widget.activeEntries[index];
                final checked = _selectedIds.contains(entry.id);
                final reader = widget.assignedByAdhyayamId[entry.id];
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      Checkbox(
                        key: ValueKey('cf_check_${entry.id}'),
                        value: checked,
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
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '#${entry.orderInDay} ${entry.compactTitle}',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${entry.slokaCount} slokas • ${reader != null ? 'Assigned: ${reader.name}' : 'Open'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: reader != null
                                    ? Colors.green.shade800
                                    : Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        key: ValueKey('cf_from_here_${entry.id}'),
                        onPressed: () => _selectFromHere(index),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(48, 36),
                        ),
                        child: const Text(
                          'From here ↓',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Selected: ${_selectedIds.length} Adhyayam${_selectedIds.length == 1 ? '' : 's'}',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildPartialBody(
    String fromLabel,
    String toLabel,
    List<AdhyayamEntry> splittable,
  ) {
    final selected = _selectedPartialEntry;
    final parsed = int.tryParse(_slokaController.text.trim());
    final validPreview = selected != null &&
        parsed != null &&
        parsed >= selected.startSloka &&
        parsed < selected.endSloka;
    final trailing = selected != null ? _entriesAfter(selected) : const [];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: const Key('partial_split_adhyayam_dropdown'),
          initialValue: selected?.id,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Interrupted Adhyayam',
            border: OutlineInputBorder(),
          ),
          items: splittable.map((e) {
            return DropdownMenuItem<String>(
              value: e.id,
              child: Text(
                '#${e.orderInDay} ${e.compactTitle} (${e.slokaCount} slokas)',
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: (val) {
            setState(() {
              _partialEntryId = val;
              _slokaController.clear();
              _errorText = null;
            });
          },
        ),
        if (selected != null) ...[
          const SizedBox(height: 12),
          TextField(
            key: const Key('partial_last_completed_sloka_field'),
            controller: _slokaController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Last sloka completed on $fromLabel',
              hintText: '${selected.startSloka} – ${selected.endSloka - 1}',
              helperText:
                  'Chapter range: ${selected.slokaRangeLabel} (${selected.slokaCount} slokas)',
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.format_list_numbered),
            ),
            onChanged: (_) => setState(() => _errorText = null),
          ),
          if (validPreview) ...[
            const SizedBox(height: 10),
            Container(
              key: const Key('partial_split_preview'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.deepOrange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.deepOrange.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Stays on $fromLabel: Slokas ${selected.startSloka}–$parsed (${parsed - selected.startSloka + 1} slokas)',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Moves to $toLabel: Slokas ${parsed + 1}–${selected.endSloka} (${selected.endSloka - parsed} slokas)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.deepOrange.shade900,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (trailing.isNotEmpty) ...[
            const SizedBox(height: 8),
            CheckboxListTile(
              key: const Key('partial_also_carry_remaining_checkbox'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _alsoCarryRemaining,
              title: Text(
                'Also carry forward remaining ${trailing.length} Adhyayam${trailing.length == 1 ? '' : 's'} after this',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onChanged: (val) =>
                  setState(() => _alsoCarryRemaining = val ?? false),
            ),
          ],
        ],
      ],
    );
  }
}

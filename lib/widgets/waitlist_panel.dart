// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/category_colors.dart';
import '../core/utils/validators.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/reader_category.dart';
import '../models/waitlist_entry.dart';

typedef AddWaitlistResult = ({String name, String? preferredCategoryId});

/// Prompts for a reader name (and optional preferred capacity) to add to the
/// day's waitlist queue.
Future<AddWaitlistResult?> showAddToWaitlistDialog(
  BuildContext context, {
  required List<ReaderCategory> categories,
}) {
  return showDialog<AddWaitlistResult>(
    context: context,
    builder: (dialogContext) => _AddToWaitlistDialog(categories: categories),
  );
}

class _AddToWaitlistDialog extends StatefulWidget {
  final List<ReaderCategory> categories;

  const _AddToWaitlistDialog({required this.categories});

  @override
  State<_AddToWaitlistDialog> createState() => _AddToWaitlistDialogState();
}

class _AddToWaitlistDialogState extends State<_AddToWaitlistDialog> {
  final TextEditingController _nameController = TextEditingController();
  String? _preferredCategoryId;
  String? _errorText;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _confirm() {
    final name = _nameController.text.trim();
    final err = Validators.readerName(name);
    if (err != null) {
      setState(() => _errorText = err);
      return;
    }
    Navigator.of(context).pop((
      name: name,
      preferredCategoryId: _preferredCategoryId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Add to Waitlist',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Queue a reader so they can be promoted immediately if an assigned reader backs out.',
              style: TextStyle(fontSize: 15, color: Colors.black87),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('waitlist_name_field'),
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontSize: 18),
              decoration: InputDecoration(
                labelText: 'Reader Name',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.person_add_alt_1),
                errorText: _errorText,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              onSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Preferred Capacity (Optional)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('waitlist_cat_any'),
                  label: const Text('Any'),
                  selected: _preferredCategoryId == null,
                  onSelected: (_) =>
                      setState(() => _preferredCategoryId = null),
                ),
                ...widget.categories.map((cat) {
                  final selected = _preferredCategoryId == cat.id;
                  final color = CategoryColors.forId(cat.id);
                  return ChoiceChip(
                    key: Key('waitlist_cat_${cat.id}'),
                    selected: selected,
                    selectedColor: color,
                    backgroundColor: color.withValues(alpha: 0.12),
                    label: Text(
                      '${cat.id} (${cat.rangeLabel})',
                      softWrap: true,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : Colors.black87,
                      ),
                    ),
                    onSelected: (_) =>
                        setState(() => _preferredCategoryId = cat.id),
                  );
                }),
              ],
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
          key: const Key('waitlist_confirm_button'),
          onPressed: _confirm,
          style: ElevatedButton.styleFrom(minimumSize: const Size(100, 48)),
          child: const Text('Add', style: TextStyle(fontSize: 18)),
        ),
      ],
    );
  }
}

/// Shown after deleting an assigned reader when waitlisted readers exist for
/// the day, allowing 1-tap promotion into the newly freed Adhyayam.
Future<WaitlistEntry?> showPromoteFromWaitlistDialog(
  BuildContext context, {
  required AdhyayamEntry entry,
  required List<WaitlistEntry> waitlist,
}) {
  return showDialog<WaitlistEntry>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text(
        'Promote from Waitlist?',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${entry.fullTitle} (${entry.slokaCount} slokas) is now open. Tap a waitlisted reader to assign immediately:',
                style: const TextStyle(fontSize: 15),
              ),
              const SizedBox(height: 12),
              ...waitlist.asMap().entries.map((item) {
                final idx = item.key;
                final w = item.value;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    key: ValueKey('promote_option_${w.id}'),
                    leading: CircleAvatar(
                      backgroundColor: w.preferredCategoryId != null
                          ? CategoryColors.forId(w.preferredCategoryId!)
                          : Colors.deepPurple,
                      child: Text(
                        w.preferredCategoryId ?? '#${idx + 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      w.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      w.preferredCategoryId != null
                          ? 'Queue #${idx + 1} • Prefers Category ${w.preferredCategoryId}'
                          : 'Queue #${idx + 1}',
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () => Navigator.of(dialogContext).pop(w),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Leave Open', style: TextStyle(fontSize: 16)),
        ),
      ],
    ),
  );
}

/// Dialog shown when promoting a waitlisted reader manually from the Waitlist
/// tab: lets the admin pick any open Adhyayam (pre-selecting the best match).
Future<AdhyayamEntry?> showPickAdhyayamForWaitlistDialog(
  BuildContext context, {
  required WaitlistEntry entry,
  required List<AdhyayamEntry> unassigned,
  required List<ReaderCategory> categories,
}) {
  if (unassigned.isEmpty) return Future<AdhyayamEntry?>.value(null);

  String selectedId = unassigned.first.id;
  if (entry.preferredCategoryId != null) {
    final prefCat = categories
        .where((c) => c.id == entry.preferredCategoryId)
        .firstOrNull;
    if (prefCat != null) {
      final suggestion = BhagavatamSchedule.suggestAdhyayam(
        unassigned: unassigned,
        category: prefCat,
      );
      if (suggestion != null) {
        selectedId = suggestion.adhyayam.id;
      }
    }
  }

  return showDialog<AdhyayamEntry>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(
          'Assign ${entry.name}',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose an open Adhyayam to move this reader from the waitlist:',
                style: TextStyle(fontSize: 15),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('promote_adhyayam_dropdown'),
                initialValue: selectedId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Open Adhyayam',
                  border: OutlineInputBorder(),
                ),
                items: unassigned.map((a) {
                  return DropdownMenuItem<String>(
                    value: a.id,
                    child: Text(
                      '${a.fullTitle} — ${a.slokaCount} slokas',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedId = val);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('promote_confirm_button'),
            onPressed: () {
              final chosen = unassigned.firstWhere((a) => a.id == selectedId);
              Navigator.of(dialogContext).pop(chosen);
            },
            child: const Text('Promote & Assign'),
          ),
        ],
      ),
    ),
  );
}

/// Displays the day's waitlisted readers with Promote and Remove actions.
class WaitlistListView extends StatelessWidget {
  final List<WaitlistEntry> entries;
  final bool hasOpenAdhyayams;
  final bool isReadOnly;
  final VoidCallback onAddToWaitlist;
  final ValueChanged<WaitlistEntry> onPromote;
  final ValueChanged<WaitlistEntry> onRemove;

  const WaitlistListView({
    super.key,
    required this.entries,
    required this.hasOpenAdhyayams,
    required this.isReadOnly,
    required this.onAddToWaitlist,
    required this.onPromote,
    required this.onRemove,
  });

  static final DateFormat _timeFormat = DateFormat('hh:mm a, MMM dd');

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: Colors.white.withValues(alpha: 0.96),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.hourglass_empty, size: 48, color: Colors.grey.shade500),
              const SizedBox(height: 12),
              const Text(
                'No readers on the waitlist',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Add overflow readers here so you can move them into an open Adhyayam if someone backs out.',
                style: TextStyle(fontSize: 15, color: Colors.grey.shade700),
                textAlign: TextAlign.center,
              ),
              if (!isReadOnly) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  key: const Key('empty_add_waitlist_button'),
                  onPressed: onAddToWaitlist,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text(
                    'Add to Waitlist',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < entries.length; i++)
          _buildCard(context, entries[i], i + 1),
      ],
    );
  }

  Widget _buildCard(BuildContext context, WaitlistEntry entry, int position) {
    final badgeColor = entry.preferredCategoryId != null
        ? CategoryColors.forId(entry.preferredCategoryId!)
        : Colors.deepPurple;

    return Card(
      key: ValueKey('waitlist_tile_${entry.id}'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      color: Colors.white.withValues(alpha: 0.96),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.deepPurple.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '#$position',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.name,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (entry.preferredCategoryId != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Prefers ${entry.preferredCategoryId}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      Text(
                        _timeFormat.format(entry.addedAt),
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!isReadOnly) ...[
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasOpenAdhyayams)
                    ElevatedButton(
                      key: ValueKey('promote_btn_${entry.id}'),
                      onPressed: () => onPromote(entry),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(76, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: const Text('Assign'),
                    ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    tooltip: 'Remove from waitlist',
                    onPressed: () => onRemove(entry),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

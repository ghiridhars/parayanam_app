// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/category_colors.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/reader.dart';
import '../models/reader_category.dart';

/// Large, legible row for a single Adhyayam in the day schedule.
class AdhyayamTile extends StatelessWidget {
  final AdhyayamEntry entry;
  final ReaderCategory? naturalCategory;
  final Reader? assignedReader;
  final bool isSuggested;
  final bool isReadOnly;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final Color Function(String categoryId)? categoryColor;

  const AdhyayamTile({
    super.key,
    required this.entry,
    required this.naturalCategory,
    this.categoryColor,
    this.assignedReader,
    this.isSuggested = false,
    this.isReadOnly = false,
    this.onTap,
    this.onDelete,
  });

  static final DateFormat _timeFormat = DateFormat('hh:mm a, MMM dd');

  @override
  Widget build(BuildContext context) {
    final isAssigned = assignedReader != null;
    final catId = naturalCategory?.id ?? '';
    final catColor = (categoryColor ?? CategoryColors.forId)(catId);
    final canTap = !isAssigned && !isReadOnly && onTap != null;

    final statusLabel = isAssigned
        ? '${assignedReader!.name} (${assignedReader!.categoryId})'
        : (isReadOnly ? 'Open' : 'Open — tap to assign');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: isSuggested ? 4 : 1,
      color: isAssigned
          ? Colors.green.shade50.withValues(alpha: 0.96)
          : Colors.white.withValues(alpha: 0.96),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSuggested
              ? Colors.blue
              : (isAssigned ? Colors.green.shade300 : Colors.grey.shade300),
          width: isSuggested ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: canTap ? onTap : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: MergeSemantics(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          constraints: const BoxConstraints(
                            minWidth: 46,
                            minHeight: 46,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: isAssigned
                                ? Colors.green
                                : Colors.deepPurple.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '#${entry.orderInDay}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color:
                                    isAssigned ? Colors.white : Colors.black87,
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
                                entry.fullTitle,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    isAssigned
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                    size: 22,
                                    color: isAssigned
                                        ? Colors.green.shade700
                                        : Colors.grey.shade700,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      statusLabel,
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: isAssigned
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: isAssigned
                                            ? Colors.green.shade900
                                            : Colors.grey.shade800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (isAssigned) ...[
                                const SizedBox(height: 2),
                                Text(
                                  _timeFormat
                                      .format(assignedReader!.punchInTime),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade800,
                                  ),
                                ),
                              ],
                              if (isSuggested) ...[
                                const SizedBox(height: 6),
                                _pill(
                                  'Suggested',
                                  Colors.blue.shade700,
                                  Colors.white,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: catColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: catColor.withValues(alpha: 0.47),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${entry.slokaCount}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const Text(
                            'slokas',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (catId.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: catColor,
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              catId,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (isAssigned && !isReadOnly && onDelete != null) ...[
                      const SizedBox(height: 2),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        iconSize: 26,
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: onDelete,
                        tooltip: 'Delete reader',
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}

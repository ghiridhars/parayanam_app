// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/category_colors.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/reader.dart';
import '../models/reader_category.dart';
import 'timeline_ruler_rail.dart';

/// Large, legible row for a single Adhyayam in the day schedule.
class AdhyayamTile extends StatelessWidget {
  final AdhyayamEntry entry;
  final ReaderCategory? naturalCategory;
  final Reader? assignedReader;
  final bool isSuggested;
  final bool isReadOnly;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final Color Function(String categoryId)? categoryColor;
  final bool selectable;
  final bool selected;
  final ValueChanged<bool>? onSelectionChanged;
  final TimelineRulerSlot? timelineRuler;
  final bool rulerConnectTop;
  final bool rulerConnectBottom;
  final bool rulerShowBandFallback;

  const AdhyayamTile({
    super.key,
    required this.entry,
    required this.naturalCategory,
    this.categoryColor,
    this.assignedReader,
    this.isSuggested = false,
    this.isReadOnly = false,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.selectable = false,
    this.selected = false,
    this.onSelectionChanged,
    this.timelineRuler,
    this.rulerConnectTop = false,
    this.rulerConnectBottom = false,
    this.rulerShowBandFallback = false,
  });

  static final DateFormat _timeFormat = DateFormat('hh:mm a, MMM dd');

  @override
  Widget build(BuildContext context) {
    final isAssigned = assignedReader != null;
    final isSponsor = assignedReader?.isSponsorAssignment ?? false;
    final catId = naturalCategory?.id ?? '';
    final catColor = (categoryColor ?? CategoryColors.forId)(catId);
    final isSelectableRow =
        selectable && !isAssigned && !isReadOnly && onSelectionChanged != null;
    final canTap = isSelectableRow || (!isAssigned && !isReadOnly && onTap != null);

    final statusLabel = isAssigned
        ? '${assignedReader!.name} (${assignedReader!.categoryId})'
        : (isReadOnly
            ? 'Open'
            : (isSelectableRow
                ? (selected ? 'Selected for bulk assign' : 'Tap to select')
                : 'Open — tap to assign'));

    final cardBg = selected && isSelectableRow
        ? Colors.deepPurple.shade50.withValues(alpha: 0.96)
        : isAssigned
            ? (isSponsor
                ? Colors.amber.shade50.withValues(alpha: 0.96)
                : Colors.green.shade50.withValues(alpha: 0.96))
            : Colors.white.withValues(alpha: 0.96);

    final borderColor = selected && isSelectableRow
        ? Colors.deepPurple
        : isSuggested
            ? Colors.blue
            : isAssigned
                ? (isSponsor ? Colors.amber.shade600 : Colors.green.shade300)
                : (entry.isImportant
                    ? Colors.amber.shade400
                    : Colors.grey.shade300);

    final card = Card(
      margin: timelineRuler == null
          ? const EdgeInsets.only(bottom: 10)
          : EdgeInsets.zero,
      elevation: (isSuggested || selected) ? 4 : 1,
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: borderColor,
          width: (isSuggested || selected) ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: !canTap
            ? null
            : () {
                if (isSelectableRow) {
                  onSelectionChanged!(!selected);
                } else {
                  onTap?.call();
                }
              },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (isSelectableRow) ...[
                  Checkbox(
                    key: ValueKey('bulk_check_${entry.id}'),
                    value: selected,
                    onChanged: (val) => onSelectionChanged!(val ?? false),
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: MergeSemantics(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            maxWidth: 52,
                            minHeight: 44,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: isAssigned
                                ? (isSponsor ? Colors.amber.shade800 : Colors.green)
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
                              if (entry.isCarriedForward ||
                                  entry.isImportant) ...[
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (entry.isCarriedForward)
                                      Container(
                                        key: ValueKey(
                                          'carry_forward_badge_${entry.id}',
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.deepOrange.shade50,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: Colors.deepOrange.shade300,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.redo_rounded,
                                              size: 15,
                                              color: Colors.deepOrange.shade800,
                                            ),
                                            const SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                'From ${BhagavatamSchedule.dayLabel(entry.carriedFromDay!)}',
                                                softWrap: true,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors
                                                      .deepOrange.shade900,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (entry.isImportant)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.shade100,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: Colors.amber.shade400,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              Icons.star,
                                              size: 16,
                                              color: Colors.amber.shade900,
                                            ),
                                            const SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                entry.importantTitle!,
                                                softWrap: true,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.amber.shade900,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    isAssigned
                                        ? (isSponsor
                                            ? Icons.star_rounded
                                            : Icons.check_circle)
                                        : Icons.radio_button_unchecked,
                                    size: 22,
                                    color: isAssigned
                                        ? (isSponsor
                                            ? Colors.amber.shade800
                                            : Colors.green.shade700)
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
                                            ? (isSponsor
                                                ? Colors.amber.shade900
                                                : Colors.green.shade900)
                                            : Colors.grey.shade800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (isAssigned) ...[
                                const SizedBox(height: 2),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (isSponsor)
                                      _pill(
                                        'Sponsor',
                                        Colors.amber.shade800,
                                        Colors.white,
                                      ),
                                    Text(
                                      _timeFormat
                                          .format(assignedReader!.punchInTime),
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey.shade800,
                                      ),
                                    ),
                                  ],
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
                      constraints: const BoxConstraints(
                        minWidth: 56,
                        maxWidth: 72,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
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
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${entry.slokaCount}',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'slokas',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.black87,
                              ),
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
                    if (isAssigned &&
                        !isReadOnly &&
                        (onEdit != null || onDelete != null)) ...[
                      const SizedBox(height: 2),
                      _buildActionButtons(context),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (timelineRuler == null) {
      return card;
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final railWidth = TimelineRulerRail.railWidthFor(screenWidth);
    final railGap = TimelineRulerRail.railGapFor(screenWidth);

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.only(
            right: railWidth + railGap,
            bottom: 10,
          ),
          child: card,
        ),
        if (timelineRuler!.milestoneLabel != null)
          Positioned(
            right: railWidth,
            width: railGap,
            bottom: 21,
            height: 2,
            child: ColoredBox(color: Colors.teal.shade600),
          ),
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          width: railWidth,
          child: TimelineRulerRail(
            entryId: entry.id,
            slot: timelineRuler!,
            connectTop: rulerConnectTop,
            connectBottom: rulerConnectBottom,
            showBandFallback: rulerShowBandFallback,
            bottomCardGap: 10,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final editButton = onEdit == null
        ? null
        : IconButton(
            icon: Icon(Icons.edit_outlined, color: Colors.blue.shade700),
            iconSize: 24,
            constraints: const BoxConstraints(
              minWidth: 48,
              minHeight: 48,
            ),
            onPressed: onEdit,
            tooltip: 'Edit reader',
          );
    final deleteButton = onDelete == null
        ? null
        : IconButton(
            icon: const Icon(Icons.delete, color: Colors.red),
            iconSize: 26,
            constraints: const BoxConstraints(
              minWidth: 48,
              minHeight: 48,
            ),
            onPressed: onDelete,
            tooltip: 'Delete reader',
          );

    final buttons = <Widget>[
      ?editButton,
      ?deleteButton,
    ];

    final isWideCard = MediaQuery.sizeOf(context).width >= 500;
    if (isWideCard && buttons.length > 1) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: buttons,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: buttons,
    );
  }

  Widget _pill(String text, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: foreground,
          ),
        ),
      ),
    );
  }
}

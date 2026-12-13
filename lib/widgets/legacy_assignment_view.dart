// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/category_colors.dart';
import '../models/book.dart';
import '../models/day_configuration.dart';
import '../models/reader.dart';
import '../models/reader_category.dart';

/// Legacy counter-based (Lines / Paragraphs / Chapters) assignment view
/// used for non-canonical books.
class LegacyAssignmentView extends StatelessWidget {
  final Book book;
  final int currentDay;
  final List<Reader> readers;
  final List<ReaderCategory> categories;
  final List<DayConfiguration> dayConfigs;
  final int currentLine;
  final int currentParagraph;
  final int currentChapter;
  final bool isReadOnly;
  final Widget? readOnlyBanner;
  final TextEditingController nameController;
  final GlobalKey<FormFieldState<String>> categoryFieldKey;
  final String? selectedCategoryId;
  final ValueChanged<String?> onCategoryChanged;
  final VoidCallback onAddReader;
  final ValueChanged<Reader> onDeleteReader;

  const LegacyAssignmentView({
    super.key,
    required this.book,
    required this.currentDay,
    required this.readers,
    required this.categories,
    required this.dayConfigs,
    required this.currentLine,
    required this.currentParagraph,
    required this.currentChapter,
    required this.isReadOnly,
    required this.nameController,
    required this.categoryFieldKey,
    required this.selectedCategoryId,
    required this.onCategoryChanged,
    required this.onAddReader,
    required this.onDeleteReader,
    this.readOnlyBanner,
  });

  static final DateFormat _timeFormat = DateFormat('hh:mm a');
  static final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');

  double _safeProgress(int used, int max) {
    if (max <= 0) return 1.0;
    return (used / max).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    int usedLinesForDay = 0;
    int usedParagraphsForDay = 0;
    int usedChaptersForDay = 0;
    for (final reader in readers) {
      usedLinesForDay += reader.totalLines;
      usedParagraphsForDay += reader.totalParagraphs;
      usedChaptersForDay += reader.totalChapters;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Column(
            children: [
              if (isReadOnly && readOnlyBanner != null) readOnlyBanner!,
              if (!isReadOnly)
                _buildForm(
                  context,
                  usedLinesForDay,
                  usedParagraphsForDay,
                  usedChaptersForDay,
                ),
              _buildReadersList(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressMetric({
    required String label,
    required int used,
    required int max,
    required Color normalColor,
  }) {
    final value = _safeProgress(used, max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Colors.grey),
        ),
        LinearProgressIndicator(
          value: value,
          backgroundColor: Colors.grey.shade300,
          valueColor: AlwaysStoppedAnimation<Color>(
            value > 0.8 ? Colors.orange : normalColor,
          ),
        ),
      ],
    );
  }

  Widget _buildForm(
    BuildContext context,
    int usedLinesForDay,
    int usedParagraphsForDay,
    int usedChaptersForDay,
  ) {
    final dayConfig = (currentDay >= 1 && currentDay <= dayConfigs.length)
        ? dayConfigs[currentDay - 1]
        : null;

    return Card(
      margin: const EdgeInsets.all(16),
      elevation: 4,
      color: Colors.white.withValues(alpha: 0.90),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Add New Reader',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Day $currentDay of ${book.totalDays}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Reader Name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              key: categoryFieldKey,
              initialValue: selectedCategoryId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Select Category',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.category),
              ),
              items: categories.map((category) {
                return DropdownMenuItem(
                  value: category.id,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: CategoryColors.forId(category.id),
                        child: Text(
                          category.id,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${category.name} (${category.lineCount} slokas, ${category.paragraphCount}¶, ${category.chapterCount}Ch)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: onCategoryChanged,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Next Starting:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Sloka $currentLine | ¶ $currentParagraph | Ch $currentChapter',
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (dayConfig != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Day Usage:',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$usedLinesForDay/${dayConfig.maxLines} slokas | '
                            '$usedParagraphsForDay/${dayConfig.maxParagraphs} ¶ | '
                            '$usedChaptersForDay/${dayConfig.maxChapters} Ch',
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: _buildProgressMetric(
                            label: 'Slokas',
                            used: usedLinesForDay,
                            max: dayConfig.maxLines,
                            normalColor: Colors.blue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildProgressMetric(
                            label: 'Paragraphs',
                            used: usedParagraphsForDay,
                            max: dayConfig.maxParagraphs,
                            normalColor: Colors.green,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildProgressMetric(
                      label: 'Chapters',
                      used: usedChaptersForDay,
                      max: dayConfig.maxChapters,
                      normalColor: Colors.purple,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onAddReader,
              icon: const Icon(Icons.add),
              label: const Text('Add Reader'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReadersList() {
    if (readers.isEmpty) {
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        elevation: 2,
        color: Colors.white.withValues(alpha: 0.90),
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          child: Center(
            child: Text(
              'No readers assigned yet',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: readers.length,
      itemBuilder: (context, index) {
        final reader = readers[readers.length - 1 - index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          color: Colors.white.withValues(alpha: 0.92),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: CategoryColors.forId(reader.categoryId),
                  child: Text(
                    reader.categoryId,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reader.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Slokas: ${reader.startLine}-${reader.endLine} (${reader.totalLines} slokas)',
                      ),
                      Text(
                        'Paragraphs: ${reader.startParagraph}-${reader.endParagraph} (${reader.totalParagraphs} ¶)',
                      ),
                      Text(
                        'Chapters: ${reader.startChapter}-${reader.endChapter} (${reader.totalChapters} ch)',
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Punch In: ${_timeFormat.format(reader.punchInTime)} - ${_dateFormat.format(reader.punchInTime)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isReadOnly)
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => onDeleteReader(reader),
                    tooltip: 'Delete reader',
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

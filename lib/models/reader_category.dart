import '../core/constants/app_constants.dart';

class ReaderCategory {
  final String id;
  final String name;
  final String description;
  final int lineCount;
  final int minLines;
  final int? maxLines;
  final int paragraphCount;
  final int chapterCount;

  const ReaderCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.lineCount,
    int? minLines,
    this.maxLines,
    this.paragraphCount = AppConstants.categoryAParagraphs,
    this.chapterCount = AppConstants.categoryAChapters,
  }) : minLines = minLines ?? 1;

  bool matchesSlokaCount(int count) {
    return count >= minLines && (maxLines == null || count <= maxLines!);
  }

  String get rangeLabel {
    if (maxLines == null) {
      return '$minLines+ slokas';
    }
    if (minLines == maxLines) {
      return '$minLines slokas';
    }
    if (minLines <= 1) {
      return '<${maxLines! + 1} slokas';
    }
    return '$minLines–$maxLines slokas';
  }

  /// Representative sloka count for this range, preserving [current] if still in bounds.
  static int representativeLineCount({
    required int minLines,
    required int? maxLines,
    int? current,
  }) {
    if (current != null &&
        current >= minLines &&
        (maxLines == null || current <= maxLines)) {
      return current;
    }
    if (maxLines == null) return minLines;
    return (minLines + maxLines) ~/ 2;
  }

  ReaderCategory copyWith({
    String? id,
    String? name,
    String? description,
    int? lineCount,
    int? minLines,
    int? maxLines,
    bool clearMaxLines = false,
    int? paragraphCount,
    int? chapterCount,
  }) {
    return ReaderCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      lineCount: lineCount ?? this.lineCount,
      minLines: minLines ?? this.minLines,
      maxLines: clearMaxLines ? null : (maxLines ?? this.maxLines),
      paragraphCount: paragraphCount ?? this.paragraphCount,
      chapterCount: chapterCount ?? this.chapterCount,
    );
  }

  static List<ReaderCategory> getDefaultCategories() {
    return [
      ReaderCategory(
        id: 'A',
        name: 'Category A',
        description: 'Reader who reads 50+ slokas',
        lineCount: AppConstants.categoryALines,
        minLines: AppConstants.categoryAMinLines,
        maxLines: AppConstants.categoryAMaxLines,
        paragraphCount: AppConstants.categoryAParagraphs,
        chapterCount: AppConstants.categoryAChapters,
      ),
      ReaderCategory(
        id: 'B',
        name: 'Category B',
        description: 'Reader who reads 40–49 slokas',
        lineCount: AppConstants.categoryBLines,
        minLines: AppConstants.categoryBMinLines,
        maxLines: AppConstants.categoryBMaxLines,
        paragraphCount: AppConstants.categoryBParagraphs,
        chapterCount: AppConstants.categoryBChapters,
      ),
      ReaderCategory(
        id: 'C',
        name: 'Category C',
        description: 'Reader who reads 30–39 slokas',
        lineCount: AppConstants.categoryCLines,
        minLines: AppConstants.categoryCMinLines,
        maxLines: AppConstants.categoryCMaxLines,
        paragraphCount: AppConstants.categoryCParagraphs,
        chapterCount: AppConstants.categoryCChapters,
      ),
      ReaderCategory(
        id: 'D',
        name: 'Category D',
        description: 'Reader who reads <30 slokas',
        lineCount: AppConstants.categoryDLines,
        minLines: AppConstants.categoryDMinLines,
        maxLines: AppConstants.categoryDMaxLines,
        paragraphCount: AppConstants.categoryDParagraphs,
        chapterCount: AppConstants.categoryDChapters,
      ),
    ];
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'lineCount': lineCount,
      'minLines': minLines,
      'maxLines': maxLines,
      'paragraphCount': paragraphCount,
      'chapterCount': chapterCount,
    };
  }

  factory ReaderCategory.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final hasRangeFields = json.containsKey('minLines');

    if (hasRangeFields) {
      return ReaderCategory(
        id: id,
        name: json['name'],
        description: json['description'],
        lineCount: json['lineCount'],
        minLines: json['minLines'] ?? 1,
        maxLines: json['maxLines'],
        paragraphCount: json['paragraphCount'] ?? AppConstants.categoryAParagraphs,
        chapterCount: json['chapterCount'] ?? AppConstants.categoryAChapters,
      );
    }

    // Legacy JSON migration for standard categories A/B/C/D saved before range support.
    // Preserves customized non-default lineCount/chapterCount while upgrading old
    // generic defaults (100/70/50/30) cleanly to canonical Saptaham defaults.
    const oldDefaultLines = {'A': 100, 'B': 70, 'C': 50, 'D': 30};
    const oldDefaultChapters = {'A': 5, 'B': 3, 'C': 2, 'D': 1};
    final canonicalDefaults = {
      for (final cat in getDefaultCategories()) cat.id: cat,
    };
    final migrated = canonicalDefaults[id];
    if (migrated != null) {
      final rawLineCount = json['lineCount'] as int?;
      final rawChapterCount = json['chapterCount'] as int?;
      final isCustomLines =
          rawLineCount != null && rawLineCount != oldDefaultLines[id];
      final isCustomChapters =
          rawChapterCount != null && rawChapterCount != oldDefaultChapters[id];

      return ReaderCategory(
        id: id,
        name: json['name'] ?? migrated.name,
        description: migrated.description,
        lineCount: isCustomLines ? rawLineCount : migrated.lineCount,
        minLines: migrated.minLines,
        maxLines: migrated.maxLines,
        paragraphCount: json['paragraphCount'] ?? migrated.paragraphCount,
        chapterCount: isCustomChapters ? rawChapterCount : migrated.chapterCount,
      );
    }

    final legacyLines = json['lineCount'] as int;
    return ReaderCategory(
      id: id,
      name: json['name'],
      description: json['description'],
      lineCount: legacyLines,
      minLines: 1,
      maxLines: legacyLines,
      paragraphCount: json['paragraphCount'] ?? AppConstants.categoryAParagraphs,
      chapterCount: json['chapterCount'] ?? AppConstants.categoryAChapters,
    );
  }
}

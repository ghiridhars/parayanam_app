import 'reader_category.dart';

/// Immutable canonical entry for a single Adhyayam (chapter) within a Saptaham day.
class AdhyayamEntry {
  final String id;
  final int dayNumber;
  final int orderInDay;
  final int skandhamNumber;
  final String skandhamName;
  final String skandhamShortName;
  final int adhyayamNumber;
  final int slokaCount;
  final int? checkpointNumber;

  const AdhyayamEntry({
    required this.id,
    required this.dayNumber,
    required this.orderInDay,
    required this.skandhamNumber,
    required this.skandhamName,
    required this.skandhamShortName,
    required this.adhyayamNumber,
    required this.slokaCount,
    this.checkpointNumber,
  });

  String get fullTitle => '$skandhamName • Adhyayam $adhyayamNumber';
  String get compactTitle => '$skandhamShortName • Ch $adhyayamNumber';
}

/// Canonical schedule for one day of Srimad Bhagavata Saptaham.
class SaptahamDaySchedule {
  final int dayNumber;
  final String milestoneTitle;
  final String skandhamSummary;
  final List<AdhyayamEntry> adhyayams;

  const SaptahamDaySchedule({
    required this.dayNumber,
    required this.milestoneTitle,
    required this.skandhamSummary,
    required this.adhyayams,
  });

  int get totalAdhyayams => adhyayams.length;
  int get totalSlokas => adhyayams.fold(0, (sum, a) => sum + a.slokaCount);
}

/// Result returned by [BhagavatamSchedule.suggestAdhyayam].
class AdhyayamSuggestion {
  final AdhyayamEntry adhyayam;
  final bool isExactCategoryMatch;
  final String? fallbackNotice;

  const AdhyayamSuggestion({
    required this.adhyayam,
    required this.isExactCategoryMatch,
    this.fallbackNotice,
  });
}

class _SkandhamSegmentSpec {
  final int skandhamNumber;
  final String skandhamName;
  final String skandhamShortName;
  final int startChapter;
  final List<int> slokaCounts;
  final Map<int, int> checkpoints;

  const _SkandhamSegmentSpec({
    required this.skandhamNumber,
    required this.skandhamName,
    required this.skandhamShortName,
    required this.startChapter,
    required this.slokaCounts,
    this.checkpoints = const {},
  });
}

class _DayScheduleSpec {
  final int dayNumber;
  final String milestoneTitle;
  final String skandhamSummary;
  final List<_SkandhamSegmentSpec> segments;

  const _DayScheduleSpec({
    required this.dayNumber,
    required this.milestoneTitle,
    required this.skandhamSummary,
    required this.segments,
  });
}

/// Built-in canonical 7-day Srimad Bhagavata Saptaham schedule and
/// category-based Adhyayam auto-suggestion engine.
class BhagavatamSchedule {
  BhagavatamSchedule._();

  static const String bhagavatamBookId = 'bhagavatam';
  static const String _mahatmyamIdPrefix = 'mahatmyam_';

  /// Returns `true` if [bookId] uses the canonical Bhagavatam Adhyayam schedule.
  static bool isCanonicalBook(String bookId) => bookId == bhagavatamBookId;

  /// Returns `true` if [adhyayamId] belongs to Bhagavata Mahatmyam (Ch 1–6).
  static bool isMahatmyamAdhyayamId(String? adhyayamId) =>
      adhyayamId != null && adhyayamId.startsWith(_mahatmyamIdPrefix);

  /// Number of chapters in Bhagavata Mahatmyam (`6`).
  static int get mahatmyamAdhyayamCount =>
      _mahatmyamSegment.slokaCounts.length;

  /// Total slokas in Bhagavata Mahatmyam (`504`).
  static int get mahatmyamSlokaCount =>
      _mahatmyamSegment.slokaCounts.fold(0, (sum, count) => sum + count);

  /// Total Adhyayams across the 7-day schedule (`335`, or `341` with Mahatmyam).
  static int totalAdhyayams({bool includeMahatmyam = false}) =>
      getSchedule(includeMahatmyam: includeMahatmyam)
          .fold(0, (sum, day) => sum + day.totalAdhyayams);

  /// Total slokas across the 7-day schedule (`14099`, or `14603` with Mahatmyam).
  static int totalSlokas({bool includeMahatmyam = false}) =>
      getSchedule(includeMahatmyam: includeMahatmyam)
          .fold(0, (sum, day) => sum + day.totalSlokas);

  static const _SkandhamSegmentSpec _mahatmyamSegment = _SkandhamSegmentSpec(
    skandhamNumber: 0,
    skandhamName: 'Mahatmyam',
    skandhamShortName: 'Mahatmyam',
    startChapter: 1,
    slokaCounts: [80, 76, 74, 81, 90, 103],
  );

  static const List<_DayScheduleSpec> _daySpecs = [
    _DayScheduleSpec(
      dayNumber: 1,
      milestoneTitle: 'Up to Manu–Kardama Samvadam',
      skandhamSummary: 'Skandham I (Ch 1–19), II (Ch 1–10), III (Ch 1–22)',
      segments: [
        _SkandhamSegmentSpec(
          skandhamNumber: 1,
          skandhamName: 'Skandham I',
          skandhamShortName: 'Sk I',
          startChapter: 1,
          slokaCounts: [
            23, 34, 45, 33, 40, 39, 58, 52, 49, 36,
            39, 36, 59, 44, 51, 36, 45, 50, 40,
          ],
          checkpoints: {9: 7, 17: 8},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 2,
          skandhamName: 'Skandham II',
          skandhamShortName: 'Sk II',
          startChapter: 1,
          slokaCounts: [39, 37, 25, 25, 42, 45, 53, 29, 45, 51],
          checkpoints: {7: 9},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 3,
          skandhamName: 'Skandham III',
          skandhamShortName: 'Sk III',
          startChapter: 1,
          slokaCounts: [
            45, 34, 28, 36, 50, 40, 42, 33, 44, 29, 41,
            56, 50, 50, 50, 37, 31, 28, 38, 53, 56, 39,
          ],
          checkpoints: {5: 10, 14: 11, 22: 12},
        ),
      ],
    ),
    _DayScheduleSpec(
      dayNumber: 2,
      milestoneTitle: 'Up to Bhadrakali Pradurbhavam',
      skandhamSummary: 'Skandham III (Ch 23–33), IV (Ch 1–31), V (Ch 1–9)',
      segments: [
        _SkandhamSegmentSpec(
          skandhamNumber: 3,
          skandhamName: 'Skandham III',
          skandhamShortName: 'Sk III',
          startChapter: 23,
          slokaCounts: [57, 47, 44, 72, 30, 44, 45, 34, 48, 43, 37],
          checkpoints: {30: 7},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 4,
          skandhamName: 'Skandham IV',
          skandhamShortName: 'Sk IV',
          startChapter: 1,
          slokaCounts: [
            66, 35, 25, 34, 26, 53, 61, 82, 67, 30,
            35, 52, 49, 46, 26, 27, 36, 32, 42, 38,
            52, 63, 39, 79, 62, 26, 30, 65, 85, 51, 31,
          ],
          checkpoints: {7: 8, 14: 9, 24: 10, 31: 11},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 5,
          skandhamName: 'Skandham V',
          skandhamShortName: 'Sk V',
          startChapter: 1,
          slokaCounts: [41, 23, 20, 19, 35, 19, 14, 31, 20],
          checkpoints: {9: 12},
        ),
      ],
    ),
    _DayScheduleSpec(
      dayNumber: 3,
      milestoneTitle: 'Completion of Skandham VII',
      skandhamSummary: 'Skandham V (Ch 10–26), VI (Ch 1–19), VII (Ch 1–15)',
      segments: [
        _SkandhamSegmentSpec(
          skandhamNumber: 5,
          skandhamName: 'Skandham V',
          skandhamShortName: 'Sk V',
          startChapter: 10,
          slokaCounts: [
            25, 17, 16, 26, 46, 16, 29, 24, 39,
            31, 46, 19, 17, 9, 31, 15, 40,
          ],
          checkpoints: {18: 7, 26: 8},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 6,
          skandhamName: 'Skandham VI',
          skandhamShortName: 'Sk VI',
          startChapter: 1,
          slokaCounts: [
            68, 49, 35, 54, 44, 45, 40, 42, 55, 33,
            27, 35, 23, 61, 28, 65, 41, 78, 28,
          ],
          checkpoints: {9: 9, 18: 10},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 7,
          skandhamName: 'Skandham VII',
          skandhamShortName: 'Sk VII',
          startChapter: 1,
          slokaCounts: [
            47, 61, 38, 46, 57, 30, 55, 56, 55, 71, 35, 31, 46, 42, 80,
          ],
          checkpoints: {8: 11, 15: 12},
        ),
      ],
    ),
    _DayScheduleSpec(
      dayNumber: 4,
      milestoneTitle: 'Up to Sri Krishnavataram',
      skandhamSummary:
          'Skandham VIII (Ch 1–24), IX (Ch 1–24), X Purvardham (Ch 1–3)',
      segments: [
        _SkandhamSegmentSpec(
          skandhamNumber: 8,
          skandhamName: 'Skandham VIII',
          skandhamShortName: 'Sk VIII',
          startChapter: 1,
          slokaCounts: [
            33, 33, 33, 26, 50, 39, 46, 46, 29, 57, 48, 47,
            36, 11, 36, 62, 28, 32, 43, 34, 34, 36, 31, 61,
          ],
          checkpoints: {9: 7, 18: 8},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 9,
          skandhamName: 'Skandham IX',
          skandhamShortName: 'Sk IX',
          startChapter: 1,
          slokaCounts: [
            42, 36, 36, 71, 27, 55, 27, 31, 49, 56, 36, 16,
            27, 49, 41, 37, 18, 51, 29, 39, 36, 49, 39, 67,
          ],
          checkpoints: {3: 9, 11: 10, 21: 11},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 10,
          skandhamName: 'Skandham X (Purvardham)',
          skandhamShortName: 'Sk X (P)',
          startChapter: 1,
          slokaCounts: [69, 42, 53],
          checkpoints: {3: 12},
        ),
      ],
    ),
    _DayScheduleSpec(
      dayNumber: 5,
      milestoneTitle: 'Up to Rukmini Vivaham',
      skandhamSummary:
          'Skandham X Purvardham (Ch 4–49), X Uttarardham (Ch 50–54)',
      segments: [
        _SkandhamSegmentSpec(
          skandhamNumber: 10,
          skandhamName: 'Skandham X (Purvardham)',
          skandhamShortName: 'Sk X (P)',
          startChapter: 4,
          slokaCounts: [
            46, 32, 44, 37, 52, 23, 43, 59, 44, 64,
            61, 52, 67, 25, 32, 16, 49, 20, 38, 52,
            38, 33, 25, 28, 17, 48, 45, 19, 22, 40,
            32, 26, 40, 34, 43, 57, 30, 52, 38, 40,
            51, 50, 49, 69, 36, 31,
          ],
          checkpoints: {12: 7, 19: 8, 30: 9, 40: 10, 47: 11},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 10,
          skandhamName: 'Skandham X (Uttarardham)',
          skandhamShortName: 'Sk X (U)',
          startChapter: 50,
          slokaCounts: [58, 64, 44, 57, 60],
          checkpoints: {54: 12},
        ),
      ],
    ),
    _DayScheduleSpec(
      dayNumber: 6,
      milestoneTitle: 'Up to Hamsakhyanam',
      skandhamSummary: 'Skandham X Uttarardham (Ch 55–90), XI (Ch 1–13)',
      segments: [
        _SkandhamSegmentSpec(
          skandhamNumber: 10,
          skandhamName: 'Skandham X (Uttarardham)',
          skandhamShortName: 'Sk X (U)',
          startChapter: 55,
          slokaCounts: [
            40, 45, 42, 58, 45, 59, 40, 35, 53, 44, 32, 43,
            28, 54, 45, 47, 46, 48, 35, 54, 40, 33, 37, 40,
            34, 45, 41, 49, 43, 71, 59, 59, 50, 40, 66, 50,
          ],
          checkpoints: {62: 7, 71: 8, 80: 9, 87: 10},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 11,
          skandhamName: 'Skandham XI',
          skandhamShortName: 'Sk XI',
          startChapter: 1,
          slokaCounts: [24, 55, 55, 23, 52, 50, 74, 44, 33, 37, 49, 24, 42],
          checkpoints: {5: 11, 13: 12},
        ),
      ],
    ),
    _DayScheduleSpec(
      dayNumber: 7,
      milestoneTitle: 'Granthaparayanapurthi',
      skandhamSummary: 'Skandham XI (Ch 14–31), XII (Ch 1–13)',
      segments: [
        _SkandhamSegmentSpec(
          skandhamNumber: 11,
          skandhamName: 'Skandham XI',
          skandhamShortName: 'Sk XI',
          startChapter: 14,
          slokaCounts: [
            46, 36, 44, 58, 48, 45, 37, 43, 60,
            62, 29, 36, 35, 55, 44, 49, 50, 28,
          ],
          checkpoints: {21: 7, 28: 8},
        ),
        _SkandhamSegmentSpec(
          skandhamNumber: 12,
          skandhamName: 'Skandham XII',
          skandhamShortName: 'Sk XII',
          startChapter: 1,
          slokaCounts: [43, 44, 52, 43, 13, 80, 25, 49, 34, 42, 50, 68, 23],
          checkpoints: {6: 9},
        ),
      ],
    ),
  ];

  static final List<SaptahamDaySchedule> _standardSchedule =
      _buildSchedule(includeMahatmyam: false);
  static final List<SaptahamDaySchedule> _withMahatmyamSchedule =
      _buildSchedule(includeMahatmyam: true);

  static List<SaptahamDaySchedule> _buildSchedule({
    required bool includeMahatmyam,
  }) {
    final result = <SaptahamDaySchedule>[];
    for (final spec in _daySpecs) {
      final entries = <AdhyayamEntry>[];
      int order = 1;

      final segments = <_SkandhamSegmentSpec>[
        if (includeMahatmyam && spec.dayNumber == 1) _mahatmyamSegment,
        ...spec.segments,
      ];

      for (final seg in segments) {
        for (int i = 0; i < seg.slokaCounts.length; i++) {
          final chapterNum = seg.startChapter + i;
          final id = seg.skandhamNumber == 0
              ? 'mahatmyam_$chapterNum'
              : 's${seg.skandhamNumber}_ch$chapterNum';
          entries.add(
            AdhyayamEntry(
              id: id,
              dayNumber: spec.dayNumber,
              orderInDay: order++,
              skandhamNumber: seg.skandhamNumber,
              skandhamName: seg.skandhamName,
              skandhamShortName: seg.skandhamShortName,
              adhyayamNumber: chapterNum,
              slokaCount: seg.slokaCounts[i],
              checkpointNumber: seg.checkpoints[chapterNum],
            ),
          );
        }
      }

      final summary = (includeMahatmyam && spec.dayNumber == 1)
          ? 'Mahatmyam (Ch 1–6), ${spec.skandhamSummary}'
          : spec.skandhamSummary;

      result.add(
        SaptahamDaySchedule(
          dayNumber: spec.dayNumber,
          milestoneTitle: spec.milestoneTitle,
          skandhamSummary: summary,
          adhyayams: List<AdhyayamEntry>.unmodifiable(entries),
        ),
      );
    }
    return List<SaptahamDaySchedule>.unmodifiable(result);
  }

  /// Returns the immutable 7-day Saptaham schedule.
  ///
  /// When [includeMahatmyam] is `true`, Mahatmyam Ch 1–6 are prepended to Day 1.
  static List<SaptahamDaySchedule> getSchedule({
    bool includeMahatmyam = false,
  }) {
    return includeMahatmyam ? _withMahatmyamSchedule : _standardSchedule;
  }

  /// Returns the schedule for [dayNumber] (`1..7`), clamped to valid bounds.
  static SaptahamDaySchedule getDaySchedule(
    int dayNumber, {
    bool includeMahatmyam = false,
  }) {
    final schedule = getSchedule(includeMahatmyam: includeMahatmyam);
    final clampedIndex = (dayNumber - 1).clamp(0, schedule.length - 1);
    return schedule[clampedIndex];
  }

  /// Returns the first [ReaderCategory] whose range matches [slokaCount], or `null`.
  static ReaderCategory? matchCategoryForSlokas(
    int slokaCount,
    List<ReaderCategory> categories,
  ) {
    for (final category in categories) {
      if (category.matchesSlokaCount(slokaCount)) {
        return category;
      }
    }
    return null;
  }

  static int _distanceToCategory(int slokaCount, ReaderCategory category) {
    if (slokaCount < category.minLines) {
      return category.minLines - slokaCount;
    }
    if (category.maxLines != null && slokaCount > category.maxLines!) {
      return slokaCount - category.maxLines!;
    }
    return 0;
  }

  /// Auto-suggests the first unassigned Adhyayam in reading order matching [category].
  ///
  /// If no unassigned Adhyayam matches [category], falls back to the closest
  /// sloka-count unassigned Adhyayam (breaking ties by earliest reading order).
  static AdhyayamSuggestion? suggestAdhyayam({
    required List<AdhyayamEntry> unassigned,
    required ReaderCategory category,
  }) {
    if (unassigned.isEmpty) {
      return null;
    }

    final sorted = List<AdhyayamEntry>.from(unassigned)
      ..sort((a, b) => a.orderInDay.compareTo(b.orderInDay));

    for (final entry in sorted) {
      if (category.matchesSlokaCount(entry.slokaCount)) {
        return AdhyayamSuggestion(
          adhyayam: entry,
          isExactCategoryMatch: true,
        );
      }
    }

    AdhyayamEntry best = sorted.first;
    int bestDistance = _distanceToCategory(best.slokaCount, category);
    for (final entry in sorted.skip(1)) {
      final distance = _distanceToCategory(entry.slokaCount, category);
      if (distance < bestDistance) {
        best = entry;
        bestDistance = distance;
      }
    }

    return AdhyayamSuggestion(
      adhyayam: best,
      isExactCategoryMatch: false,
      fallbackNotice:
          'No ${category.name} (${category.rangeLabel}) Adhyayams left on this day — '
          'suggesting closest available (${best.compactTitle}, ${best.slokaCount} slokas).',
    );
  }
}

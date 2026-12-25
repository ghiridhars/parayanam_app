import 'carry_forward_record.dart';
import 'reader_category.dart';

/// Immutable canonical (or session-effective carried/split) entry for a single
/// Adhyayam slot within a Saptaham day.
class AdhyayamEntry {
  final String id;
  final String? baseAdhyayamId;
  final int dayNumber;
  final int orderInDay;
  final int skandhamNumber;
  final String skandhamName;
  final String skandhamShortName;
  final int adhyayamNumber;
  final int slokaCount;
  final int startSloka;
  final int endSloka;
  final int? canonicalSlokaCount;
  final int? checkpointNumber;
  final String? importantTitle;
  final int? carriedFromDay;

  const AdhyayamEntry({
    required this.id,
    this.baseAdhyayamId,
    required this.dayNumber,
    required this.orderInDay,
    required this.skandhamNumber,
    required this.skandhamName,
    required this.skandhamShortName,
    required this.adhyayamNumber,
    required this.slokaCount,
    int? startSloka,
    int? endSloka,
    this.canonicalSlokaCount,
    this.checkpointNumber,
    this.importantTitle,
    this.carriedFromDay,
  })  : startSloka = startSloka ?? 1,
        endSloka = endSloka ?? slokaCount;

  String get effectiveBaseId => baseAdhyayamId ?? id;
  int get effectiveCanonicalSlokas => canonicalSlokaCount ?? slokaCount;
  bool get isPartialRange =>
      startSloka > 1 || endSloka < effectiveCanonicalSlokas;
  bool get isCarriedForward => carriedFromDay != null;
  String get slokaRangeLabel => 'Slokas $startSloka–$endSloka';
  bool get isImportant => importantTitle != null && importantTitle!.isNotEmpty;

  /// True when this entry represents an exact hourly target milestone from
  /// `SLOKAS.docx` (`7:00 AM` – `12:00 PM`). Suppressed on carried-forward
  /// chapters and on the first half of a partially split chapter.
  bool get hasTargetTime =>
      checkpointNumber != null &&
      !isCarriedForward &&
      endSloka == effectiveCanonicalSlokas;

  /// Formatted target completion time (`7:00 AM`..`11:00 AM`, `12:00 PM`), or `null`.
  String? get targetTimeLabel {
    if (!hasTargetTime) return null;
    final hour = checkpointNumber!;
    if (hour == 12) return '12:00 PM';
    return '$hour:00 AM';
  }

  /// Compact target completion time for the vertical ruler (`7 AM`..`11 AM`, `12 PM`), or `null`.
  String? get compactTargetTimeLabel {
    if (!hasTargetTime) return null;
    final hour = checkpointNumber!;
    return hour == 12 ? '12 PM' : '$hour AM';
  }

  String get fullTitle =>
      '$skandhamName • Adhyayam $adhyayamNumber${isPartialRange ? ' ($slokaRangeLabel)' : ''}';
  String get compactTitle =>
      '$skandhamShortName • Ch $adhyayamNumber${isPartialRange ? ' ($startSloka–$endSloka)' : ''}';

  AdhyayamEntry copyWith({
    String? id,
    String? baseAdhyayamId,
    int? dayNumber,
    int? orderInDay,
    int? skandhamNumber,
    String? skandhamName,
    String? skandhamShortName,
    int? adhyayamNumber,
    int? slokaCount,
    int? startSloka,
    int? endSloka,
    int? canonicalSlokaCount,
    int? checkpointNumber,
    bool clearCheckpoint = false,
    String? importantTitle,
    int? carriedFromDay,
  }) {
    final nextSlokaCount = slokaCount ?? this.slokaCount;
    return AdhyayamEntry(
      id: id ?? this.id,
      baseAdhyayamId: baseAdhyayamId ?? this.baseAdhyayamId,
      dayNumber: dayNumber ?? this.dayNumber,
      orderInDay: orderInDay ?? this.orderInDay,
      skandhamNumber: skandhamNumber ?? this.skandhamNumber,
      skandhamName: skandhamName ?? this.skandhamName,
      skandhamShortName: skandhamShortName ?? this.skandhamShortName,
      adhyayamNumber: adhyayamNumber ?? this.adhyayamNumber,
      slokaCount: nextSlokaCount,
      startSloka: startSloka ?? this.startSloka,
      endSloka: endSloka ?? this.endSloka,
      canonicalSlokaCount: canonicalSlokaCount ?? this.canonicalSlokaCount,
      checkpointNumber:
          clearCheckpoint ? null : (checkpointNumber ?? this.checkpointNumber),
      importantTitle: importantTitle ?? this.importantTitle,
      carriedFromDay: carriedFromDay ?? this.carriedFromDay,
    );
  }
}

/// Metadata for one Adhyayam row's segment on the rightmost vertical timeline ruler.
class TimelineRulerSlot {
  final String? startLabel;
  final String? milestoneLabel;
  final String? midHourLabel;
  final String hourBandLabel;
  final String compactBandLabel;

  const TimelineRulerSlot({
    this.startLabel,
    this.milestoneLabel,
    this.midHourLabel,
    required this.hourBandLabel,
    required this.compactBandLabel,
  });
}

/// Canonical or carry-forward-adjusted schedule for one day of Srimad Bhagavata Saptaham.
class SaptahamDaySchedule {
  final int dayNumber;
  final String milestoneTitle;
  final String skandhamSummary;
  final List<AdhyayamEntry> adhyayams;
  final List<CarryForwardRecord> carriedOutRecords;

  const SaptahamDaySchedule({
    required this.dayNumber,
    required this.milestoneTitle,
    required this.skandhamSummary,
    required this.adhyayams,
    this.carriedOutRecords = const [],
  });

  int get totalAdhyayams => adhyayams.length;
  int get totalSlokas => adhyayams.fold(0, (sum, a) => sum + a.slokaCount);
  int get carriedInCount => adhyayams.where((a) => a.isCarriedForward).length;

  /// Builds per-entry vertical timeline ruler metadata keyed by [AdhyayamEntry.id].
  ///
  /// Returns an empty map for Mahatmyam Eve (`Day 0`) or any day without hourly
  /// target milestones.
  Map<String, TimelineRulerSlot> buildTimelineRulerSlots() {
    if (dayNumber == BhagavatamSchedule.mahatmyamDayNumber ||
        adhyayams.isEmpty ||
        !adhyayams.any((a) => a.hasTargetTime)) {
      return const <String, TimelineRulerSlot>{};
    }

    final milestones = <({int index, int hour})>[];
    for (int i = 0; i < adhyayams.length; i++) {
      final entry = adhyayams[i];
      if (entry.hasTargetTime) {
        milestones.add((index: i, hour: entry.checkpointNumber!));
      }
    }

    final slots = <String, TimelineRulerSlot>{};
    int segStart = 0;
    int prevHour = 6;

    for (final milestone in milestones) {
      final segEnd = milestone.index;
      final endHour = milestone.hour;
      final hourBandLabel = endHour == 12
          ? '$prevHour AM–12 PM'
          : '$prevHour–$endHour AM';
      final compactBandLabel = '$prevHour–$endHour';

      int? midIdx;
      if (endHour - prevHour == 1 && (segEnd - segStart + 1) >= 4) {
        int totalSegSlokas = 0;
        for (int i = segStart; i <= segEnd; i++) {
          totalSegSlokas += adhyayams[i].slokaCount;
        }
        final halfSlokas = totalSegSlokas / 2.0;
        final candidateStart = segStart == 0 ? 1 : segStart;
        double bestDist = double.infinity;
        int cumSlokas = 0;
        for (int i = segStart; i <= segEnd; i++) {
          final count = adhyayams[i].slokaCount;
          if (i >= candidateStart && i < segEnd) {
            final center = cumSlokas + count / 2.0;
            final dist = (center - halfSlokas).abs();
            if (dist < bestDist) {
              bestDist = dist;
              midIdx = i;
            }
          }
          cumSlokas += count;
        }
      }

      for (int i = segStart; i <= segEnd; i++) {
        final entry = adhyayams[i];
        slots[entry.id] = TimelineRulerSlot(
          startLabel: i == 0 ? '6 AM' : null,
          milestoneLabel: i == segEnd ? entry.compactTargetTimeLabel : null,
          midHourLabel: i == midIdx ? '$prevHour:30' : null,
          hourBandLabel: hourBandLabel,
          compactBandLabel: compactBandLabel,
        );
      }

      segStart = segEnd + 1;
      prevHour = endHour;
    }

    if (segStart < adhyayams.length) {
      final prevHourText = prevHour == 12 ? '12 PM' : '$prevHour AM';
      for (int i = segStart; i < adhyayams.length; i++) {
        final entry = adhyayams[i];
        slots[entry.id] = TimelineRulerSlot(
          startLabel: i == 0 ? '6 AM' : null,
          milestoneLabel: null,
          midHourLabel: null,
          hourBandLabel: 'After $prevHourText',
          compactBandLabel: '$prevHour+',
        );
      }
    }

    return Map<String, TimelineRulerSlot>.unmodifiable(slots);
  }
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
  static const int mahatmyamDayNumber = 0;

  /// Canonical 45 important Adhyayams from `IMPORTANT SLOKAS LIST.xlsx`,
  /// keyed by [AdhyayamEntry.id], default-assigned to the event Sponsor.
  static const Map<String, String> importantAdhyayams = {
    // Day 1 (4)
    's1_ch8': 'Kunthi Stuthi',
    's1_ch9': 'Bheeshma Stuthi',
    's2_ch9': 'Chathusloki Bhagavatam',
    's3_ch13': 'Sri Varaha Avatharam',
    // Day 2 (5)
    's3_ch24': 'Sri Kapila Avatharam',
    's4_ch9': 'Druva Stuthi',
    's4_ch15': 'Pruthu Avatharam',
    's5_ch3': 'Rishabha Deva Avatharam',
    's5_ch9': 'Sri Bhadra Avirbhavam',
    // Day 3 (4)
    's6_ch8': 'Narayana Kavacham',
    's6_ch11': 'Vruthra Stuthi',
    's7_ch8': 'Sri Narasimha Avatharam',
    's7_ch9': 'Prahladha Stuthi',
    // Day 4 (13)
    's8_ch3': 'Gajendra Moksham',
    's8_ch5': 'Brahma Stuthi',
    's8_ch7': 'Samudra Madhanam',
    's8_ch8':
        'Mahalakshmi Avirbhavam • Rama Mukunda Vivaham • Dhanwantri & Mohini Avatharam',
    's8_ch12': 'Punar Mohini Darshanam • Harihara Puthra Avatharam',
    's8_ch18': 'Sri Vamana Avatharam',
    's8_ch20': 'Thrivikrama Avatharam',
    's8_ch24': 'Sri Mathsya Avatharam',
    's9_ch10': 'Sri Rama Avatharam',
    's9_ch11': 'Ramayanam',
    's9_ch15': 'Sri Parasurama Avatharam',
    's10_ch2': 'Sri Bala Rama Avatharam',
    's10_ch3': 'Sri Krishna Jananam',
    // Day 5 (10)
    's10_ch21': 'Venu Geetham',
    's10_ch25': 'Govardhanodhaaranam',
    's10_ch27': 'Govinda Pattabhisekham',
    's10_ch29': 'Pranaya Geetham',
    's10_ch31': 'Gopika Geetham',
    's10_ch35': 'Yugma Geetham',
    's10_ch47': 'Bramara Geetham',
    's10_ch52': 'Rukmini Pathram',
    's10_ch53': 'Rukmini Haranam',
    's10_ch54': 'Krishna Rukmini Vivaham',
    // Day 6 (4)
    's10_ch80': 'Kuchelopakyanam',
    's10_ch81': 'Kuchelopakyanam',
    's10_ch87': 'Vedha Stuthi',
    's11_ch13': 'Sri Hamsaavatharam',
    // Day 7 (5)
    's11_ch23': 'Bikshu Geetham',
    's12_ch2': 'Sri Kalki Avatharam',
    's12_ch5': 'Brahmopadesam',
    's12_ch12': 'Sankrama Adhyayam',
    's12_ch13': 'Samapthihi',
  };

  /// Returns `true` if [bookId] uses the canonical Bhagavatam Adhyayam schedule.
  static bool isCanonicalBook(String bookId) => bookId == bhagavatamBookId;

  /// Returns `true` if [adhyayamId] belongs to Bhagavata Mahatmyam (Ch 1–6).
  static bool isMahatmyamAdhyayamId(String? adhyayamId) =>
      adhyayamId != null && adhyayamId.startsWith(_mahatmyamIdPrefix);

  /// Human-readable day label (`Mahatmyam Eve` for Day 0, `Day N` for 1–7).
  static String dayLabel(int dayNumber) =>
      dayNumber == mahatmyamDayNumber ? 'Mahatmyam Eve' : 'Day $dayNumber';

  /// Number of chapters in Bhagavata Mahatmyam (`6`).
  static int get mahatmyamAdhyayamCount =>
      _mahatmyamSegment.slokaCounts.length;

  /// Total slokas in Bhagavata Mahatmyam (`504`).
  static int get mahatmyamSlokaCount =>
      _mahatmyamSegment.slokaCounts.fold(0, (sum, count) => sum + count);

  /// All 45 important Adhyayam entries across Days 1–7 in canonical reading order.
  static List<AdhyayamEntry> get importantEntries => _standardSchedule
      .expand((day) => day.adhyayams)
      .where((entry) => entry.isImportant)
      .toList(growable: false);

  /// Total Adhyayams across the schedule (`335`, or `341` with Mahatmyam).
  static int totalAdhyayams({
    bool includeMahatmyam = false,
    bool separateMahatmyamDay = false,
  }) =>
      getSchedule(
        includeMahatmyam: includeMahatmyam,
        separateMahatmyamDay: separateMahatmyamDay,
      ).fold(0, (sum, day) => sum + day.totalAdhyayams);

  /// Total slokas across the schedule (`14099`, or `14603` with Mahatmyam).
  static int totalSlokas({
    bool includeMahatmyam = false,
    bool separateMahatmyamDay = false,
  }) =>
      getSchedule(
        includeMahatmyam: includeMahatmyam,
        separateMahatmyamDay: separateMahatmyamDay,
      ).fold(0, (sum, day) => sum + day.totalSlokas);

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

  static final SaptahamDaySchedule _mahatmyamDaySchedule = _buildMahatmyamDay();
  static final List<SaptahamDaySchedule> _separateMahatmyamSchedule =
      List<SaptahamDaySchedule>.unmodifiable([
    _mahatmyamDaySchedule,
    ..._standardSchedule,
  ]);

  static SaptahamDaySchedule _buildMahatmyamDay() {
    final entries = <AdhyayamEntry>[];
    for (int i = 0; i < _mahatmyamSegment.slokaCounts.length; i++) {
      final chapterNum = _mahatmyamSegment.startChapter + i;
      entries.add(
        AdhyayamEntry(
          id: 'mahatmyam_$chapterNum',
          dayNumber: mahatmyamDayNumber,
          orderInDay: i + 1,
          skandhamNumber: _mahatmyamSegment.skandhamNumber,
          skandhamName: _mahatmyamSegment.skandhamName,
          skandhamShortName: _mahatmyamSegment.skandhamShortName,
          adhyayamNumber: chapterNum,
          slokaCount: _mahatmyamSegment.slokaCounts[i],
        ),
      );
    }
    return SaptahamDaySchedule(
      dayNumber: mahatmyamDayNumber,
      milestoneTitle: 'Bhagavata Mahatmyam (Previous Evening)',
      skandhamSummary: 'Mahatmyam (Ch 1–6) • Multi-Adhyayam assignment enabled',
      adhyayams: List<AdhyayamEntry>.unmodifiable(entries),
    );
  }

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
              importantTitle: importantAdhyayams[id],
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

  /// Returns the immutable Saptaham schedule.
  ///
  /// When [includeMahatmyam] is `true`:
  /// - If [separateMahatmyamDay] is `true`, returns 8 days (`Day 0` Mahatmyam Eve + Days `1..7`).
  /// - Otherwise (legacy mode), prepends Mahatmyam Ch 1–6 to Day 1 (7 days).
  static List<SaptahamDaySchedule> getSchedule({
    bool includeMahatmyam = false,
    bool separateMahatmyamDay = false,
  }) {
    if (!includeMahatmyam) return _standardSchedule;
    return separateMahatmyamDay
        ? _separateMahatmyamSchedule
        : _withMahatmyamSchedule;
  }

  /// Returns the schedule for [dayNumber] (`0` for Mahatmyam Eve, or `1..7`).
  static SaptahamDaySchedule getDaySchedule(
    int dayNumber, {
    bool includeMahatmyam = false,
    bool separateMahatmyamDay = false,
  }) {
    if (dayNumber == mahatmyamDayNumber) {
      return _mahatmyamDaySchedule;
    }
    final schedule = getSchedule(
      includeMahatmyam: includeMahatmyam,
      separateMahatmyamDay: separateMahatmyamDay,
    );
    for (final day in schedule) {
      if (day.dayNumber == dayNumber) return day;
    }
    final clampedIndex = (dayNumber - 1).clamp(0, schedule.length - 1);
    return schedule[clampedIndex];
  }

  static final Map<String, AdhyayamEntry> _canonicalById = Map.unmodifiable({
    for (final e in _mahatmyamDaySchedule.adhyayams) e.id: e,
    for (final d in _standardSchedule)
      for (final e in d.adhyayams) e.id: e,
  });

  /// Looks up a canonical [AdhyayamEntry] across Mahatmyam and Days 1–7.
  static AdhyayamEntry? findCanonicalEntry(String baseAdhyayamId) =>
      _canonicalById[baseAdhyayamId];

  /// Returns the next day number in the session (`0 -> 1`, `1 -> 2`, ...,
  /// `6 -> 7`), or `null` when [currentDay] is the final day.
  static int? nextDayInSession(
    int currentDay, {
    required int totalDays,
    required bool hasSeparateMahatmyamDay,
  }) {
    if (currentDay == mahatmyamDayNumber) {
      return hasSeparateMahatmyamDay && totalDays >= 1 ? 1 : null;
    }
    if (currentDay >= 1 && currentDay < totalDays) {
      return currentDay + 1;
    }
    return null;
  }

  /// Resolves the session-effective schedule by overlaying [carryForwards]
  /// (whole Adhyayams and partial sloka splits) onto the canonical days.
  static List<SaptahamDaySchedule> resolveEffectiveSchedule({
    bool includeMahatmyam = false,
    bool separateMahatmyamDay = false,
    List<CarryForwardRecord> carryForwards = const [],
  }) {
    final baseDays = getSchedule(
      includeMahatmyam: includeMahatmyam,
      separateMahatmyamDay: separateMahatmyamDay,
    );
    if (carryForwards.isEmpty) {
      return baseDays;
    }

    final resolved = <SaptahamDaySchedule>[];
    for (final day in baseDays) {
      final incomingRecords = carryForwards
          .where((r) => r.toDay == day.dayNumber)
          .toList(growable: false);
      final incomingEntries = <AdhyayamEntry>[];
      for (final rec in incomingRecords) {
        final canonical = findCanonicalEntry(rec.baseAdhyayamId);
        if (canonical == null) continue;
        incomingEntries.add(
          AdhyayamEntry(
            id: rec.id,
            baseAdhyayamId: rec.baseAdhyayamId,
            dayNumber: day.dayNumber,
            orderInDay: 0,
            skandhamNumber: canonical.skandhamNumber,
            skandhamName: canonical.skandhamName,
            skandhamShortName: canonical.skandhamShortName,
            adhyayamNumber: canonical.adhyayamNumber,
            slokaCount: rec.slokaCount,
            startSloka: rec.startSloka,
            endSloka: rec.endSloka,
            canonicalSlokaCount: rec.canonicalSlokaCount,
            checkpointNumber: null,
            importantTitle: canonical.importantTitle,
            carriedFromDay: rec.fromDay,
          ),
        );
      }

      final active = <AdhyayamEntry>[...incomingEntries, ...day.adhyayams];
      final outgoingRecords = carryForwards
          .where((r) => r.fromDay == day.dayNumber)
          .toList(growable: false);

      for (final out in outgoingRecords) {
        final idx = active.indexWhere((e) => e.id == out.sourceSlotId);
        if (idx == -1) continue;
        final source = active[idx];
        if (out.startSloka <= source.startSloka) {
          active.removeAt(idx);
        } else {
          final remainingEnd = out.startSloka - 1;
          final remainingCount = remainingEnd - source.startSloka + 1;
          if (remainingCount <= 0) {
            active.removeAt(idx);
          } else {
            active[idx] = source.copyWith(
              endSloka: remainingEnd,
              slokaCount: remainingCount,
              canonicalSlokaCount: source.effectiveCanonicalSlokas,
              clearCheckpoint: true,
            );
          }
        }
      }

      final renumbered = <AdhyayamEntry>[
        for (int i = 0; i < active.length; i++)
          active[i].copyWith(orderInDay: i + 1),
      ];

      resolved.add(
        SaptahamDaySchedule(
          dayNumber: day.dayNumber,
          milestoneTitle: day.milestoneTitle,
          skandhamSummary: day.skandhamSummary,
          adhyayams: List<AdhyayamEntry>.unmodifiable(renumbered),
          carriedOutRecords: List<CarryForwardRecord>.unmodifiable(
            outgoingRecords,
          ),
        ),
      );
    }

    return List<SaptahamDaySchedule>.unmodifiable(resolved);
  }

  /// Resolves the effective schedule for a single [dayNumber] with [carryForwards].
  static SaptahamDaySchedule resolveEffectiveDaySchedule(
    int dayNumber, {
    bool includeMahatmyam = false,
    bool separateMahatmyamDay = false,
    List<CarryForwardRecord> carryForwards = const [],
  }) {
    if (carryForwards.isEmpty) {
      return getDaySchedule(
        dayNumber,
        includeMahatmyam: includeMahatmyam,
        separateMahatmyamDay: separateMahatmyamDay,
      );
    }
    final all = resolveEffectiveSchedule(
      includeMahatmyam: includeMahatmyam,
      separateMahatmyamDay: separateMahatmyamDay,
      carryForwards: carryForwards,
    );
    for (final day in all) {
      if (day.dayNumber == dayNumber) return day;
    }
    return getDaySchedule(
      dayNumber,
      includeMahatmyam: includeMahatmyam,
      separateMahatmyamDay: separateMahatmyamDay,
    );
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

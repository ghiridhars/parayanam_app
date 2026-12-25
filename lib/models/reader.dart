import 'bhagavatam_schedule.dart';

class Reader {
  final String id;
  final String name;
  final String categoryId;
  final DateTime punchInTime;
  final int startLine;
  final int endLine;
  final int startParagraph;
  final int endParagraph;
  final int startChapter;
  final int endChapter;
  final String bookId;
  final int dayNumber;
  final String? sessionId;
  final String? adhyayamId;
  final String? skandhamName;
  final int? adhyayamNumber;
  final int? slokaCount;
  final bool isSponsorAssignment;
  final bool isPartialAdhyayam;

  Reader({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.punchInTime,
    required this.startLine,
    required this.endLine,
    required this.startParagraph,
    required this.endParagraph,
    required this.startChapter,
    required this.endChapter,
    required this.bookId,
    this.dayNumber = 1,
    this.sessionId,
    this.adhyayamId,
    this.skandhamName,
    this.adhyayamNumber,
    this.slokaCount,
    this.isSponsorAssignment = false,
    this.isPartialAdhyayam = false,
  });

  /// Builds a canonical Adhyayam-assigned [Reader] from an [AdhyayamEntry].
  factory Reader.forAdhyayam({
    required String id,
    required String name,
    required String categoryId,
    required DateTime punchInTime,
    required String bookId,
    required int dayNumber,
    String? sessionId,
    required AdhyayamEntry entry,
    bool isSponsorAssignment = false,
  }) {
    return Reader(
      id: id,
      name: name,
      categoryId: categoryId,
      punchInTime: punchInTime,
      startLine: entry.startSloka,
      endLine: entry.endSloka,
      startParagraph: 1,
      endParagraph: 1,
      startChapter: entry.adhyayamNumber,
      endChapter: entry.adhyayamNumber,
      bookId: bookId,
      dayNumber: dayNumber,
      sessionId: sessionId,
      adhyayamId: entry.id,
      skandhamName: entry.skandhamName,
      adhyayamNumber: entry.adhyayamNumber,
      slokaCount: entry.slokaCount,
      isSponsorAssignment: isSponsorAssignment,
      isPartialAdhyayam: entry.isPartialRange,
    );
  }

  int get totalLines => endLine >= startLine ? endLine - startLine + 1 : 0;
  int get totalParagraphs =>
      endParagraph >= startParagraph ? endParagraph - startParagraph + 1 : 0;
  int get totalChapters =>
      endChapter >= startChapter ? endChapter - startChapter + 1 : 0;

  bool get hasAdhyayamAssignment => adhyayamId != null && adhyayamId!.isNotEmpty;
  int get effectiveLines => slokaCount ?? totalLines;
  String get adhyayamLabel {
    if (!hasAdhyayamAssignment) {
      return 'Chapter $startChapter';
    }
    final skandham = skandhamName?.trim() ?? '';
    final chapter = adhyayamNumber ?? startChapter;
    final base = skandham.isNotEmpty
        ? '$skandham • Adhyayam $chapter'
        : 'Adhyayam $chapter';
    if (isPartialAdhyayam || startLine > 1) {
      return '$base (Slokas $startLine–$endLine)';
    }
    return base;
  }

  Reader copyWith({
    String? id,
    String? name,
    String? categoryId,
    DateTime? punchInTime,
    int? startLine,
    int? endLine,
    int? startParagraph,
    int? endParagraph,
    int? startChapter,
    int? endChapter,
    String? bookId,
    int? dayNumber,
    String? sessionId,
    String? adhyayamId,
    String? skandhamName,
    int? adhyayamNumber,
    int? slokaCount,
    bool? isSponsorAssignment,
    bool? isPartialAdhyayam,
  }) {
    return Reader(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      punchInTime: punchInTime ?? this.punchInTime,
      startLine: startLine ?? this.startLine,
      endLine: endLine ?? this.endLine,
      startParagraph: startParagraph ?? this.startParagraph,
      endParagraph: endParagraph ?? this.endParagraph,
      startChapter: startChapter ?? this.startChapter,
      endChapter: endChapter ?? this.endChapter,
      bookId: bookId ?? this.bookId,
      dayNumber: dayNumber ?? this.dayNumber,
      sessionId: sessionId ?? this.sessionId,
      adhyayamId: adhyayamId ?? this.adhyayamId,
      skandhamName: skandhamName ?? this.skandhamName,
      adhyayamNumber: adhyayamNumber ?? this.adhyayamNumber,
      slokaCount: slokaCount ?? this.slokaCount,
      isSponsorAssignment: isSponsorAssignment ?? this.isSponsorAssignment,
      isPartialAdhyayam: isPartialAdhyayam ?? this.isPartialAdhyayam,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'categoryId': categoryId,
      'punchInTime': punchInTime.toIso8601String(),
      'startLine': startLine,
      'endLine': endLine,
      'startParagraph': startParagraph,
      'endParagraph': endParagraph,
      'startChapter': startChapter,
      'endChapter': endChapter,
      'bookId': bookId,
      'dayNumber': dayNumber,
      if (sessionId != null) 'sessionId': sessionId,
      if (adhyayamId != null) 'adhyayamId': adhyayamId,
      if (skandhamName != null) 'skandhamName': skandhamName,
      if (adhyayamNumber != null) 'adhyayamNumber': adhyayamNumber,
      if (slokaCount != null) 'slokaCount': slokaCount,
      if (isSponsorAssignment) 'isSponsorAssignment': true,
      if (isPartialAdhyayam) 'isPartialAdhyayam': true,
    };
  }

  factory Reader.fromJson(Map<String, dynamic> json) {
    return Reader(
      id: json['id'],
      name: json['name'],
      categoryId: json['categoryId'],
      punchInTime: DateTime.parse(json['punchInTime']),
      startLine: json['startLine'],
      endLine: json['endLine'],
      startParagraph: json['startParagraph'] ?? 0,
      endParagraph: json['endParagraph'] ?? 0,
      startChapter: json['startChapter'] ?? 0,
      endChapter: json['endChapter'] ?? 0,
      bookId: json['bookId'],
      dayNumber: json['dayNumber'] ?? 1,
      sessionId: json['sessionId'],
      adhyayamId: json['adhyayamId'],
      skandhamName: json['skandhamName'],
      adhyayamNumber: json['adhyayamNumber'],
      slokaCount: json['slokaCount'],
      isSponsorAssignment: json['isSponsorAssignment'] ?? false,
      isPartialAdhyayam: json['isPartialAdhyayam'] ?? false,
    );
  }
}

import '../core/constants/app_constants.dart';

class ReadingSession {
  final String id;
  final String name;
  final String bookId;
  final DateTime startDate;
  final DateTime endDate;
  final String userProfileId;
  final List<String> readerIds; // IDs of readers in this session
  final String colorCode; // For calendar display
  final bool includeMahatmyam;
  final bool separateMahatmyamDay;
  final String? sponsorName;
  final bool autoAssignImportantToSponsor;

  ReadingSession({
    required this.id,
    required this.name,
    required this.bookId,
    required this.startDate,
    required this.endDate,
    required this.userProfileId,
    required this.readerIds,
    required this.colorCode,
    this.includeMahatmyam = false,
    this.separateMahatmyamDay = false,
    this.sponsorName,
    this.autoAssignImportantToSponsor = false,
  });

  static DateTime _dateOnlyUtc(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  /// Calendar start date normalized to UTC midnight for timezone-safe comparisons.
  DateTime get startDay => _dateOnlyUtc(startDate);

  /// Calendar end date normalized to UTC midnight for timezone-safe comparisons.
  DateTime get endDay => _dateOnlyUtc(endDate);

  /// Whether Mahatmyam is scheduled on a dedicated Day 0 (previous evening, `startDate - 1`).
  bool get hasSeparateMahatmyamDay => includeMahatmyam && separateMahatmyamDay;

  /// Effective first calendar day (includes Mahatmyam Eve on `startDate - 1` when separated).
  DateTime get effectiveStartDay => hasSeparateMahatmyamDay
      ? DateTime.utc(startDate.year, startDate.month, startDate.day - 1)
      : startDay;

  /// Calendar date for [dayNumber] (`0` = previous evening `startDate - 1`, `1..N` = `startDate + dayNumber - 1`).
  DateTime dateForDay(int dayNumber) => DateTime(
        startDate.year,
        startDate.month,
        startDate.day + dayNumber - 1,
      );

  /// Total inclusive calendar days covered by the main Saptaham span (`startDate..endDate`).
  int get totalDays => endDay.difference(startDay).inDays + 1;

  bool isActive([DateTime? referenceDate]) {
    final today = _dateOnlyUtc(referenceDate ?? DateTime.now());
    return !today.isBefore(effectiveStartDay) && !today.isAfter(endDay);
  }

  bool isUpcoming([DateTime? referenceDate]) {
    final today = _dateOnlyUtc(referenceDate ?? DateTime.now());
    return today.isBefore(effectiveStartDay);
  }

  bool isCompleted([DateTime? referenceDate]) {
    final today = _dateOnlyUtc(referenceDate ?? DateTime.now());
    return today.isAfter(endDay);
  }

  /// Returns true if [day] falls inclusively on any calendar date of this session
  /// (including Mahatmyam Eve when separated).
  bool coversDay(DateTime day) {
    final target = _dateOnlyUtc(day);
    return !target.isBefore(effectiveStartDay) && !target.isAfter(endDay);
  }

  /// Returns true if this session overlaps the inclusive calendar range [rangeStart, rangeEnd].
  bool overlapsRange(DateTime rangeStart, DateTime rangeEnd) {
    final start = _dateOnlyUtc(rangeStart);
    final end = _dateOnlyUtc(rangeEnd);
    return !effectiveStartDay.isAfter(end) && !endDay.isBefore(start);
  }

  ReadingSession copyWith({
    String? id,
    String? name,
    String? bookId,
    DateTime? startDate,
    DateTime? endDate,
    String? userProfileId,
    List<String>? readerIds,
    String? colorCode,
    bool? includeMahatmyam,
    bool? separateMahatmyamDay,
    String? sponsorName,
    bool clearSponsorName = false,
    bool? autoAssignImportantToSponsor,
  }) {
    return ReadingSession(
      id: id ?? this.id,
      name: name ?? this.name,
      bookId: bookId ?? this.bookId,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      userProfileId: userProfileId ?? this.userProfileId,
      readerIds: readerIds ?? List<String>.from(this.readerIds),
      colorCode: colorCode ?? this.colorCode,
      includeMahatmyam: includeMahatmyam ?? this.includeMahatmyam,
      separateMahatmyamDay: separateMahatmyamDay ?? this.separateMahatmyamDay,
      sponsorName: clearSponsorName ? null : (sponsorName ?? this.sponsorName),
      autoAssignImportantToSponsor:
          autoAssignImportantToSponsor ?? this.autoAssignImportantToSponsor,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'bookId': bookId,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'userProfileId': userProfileId,
      'readerIds': readerIds,
      'colorCode': colorCode,
      'includeMahatmyam': includeMahatmyam,
      'separateMahatmyamDay': separateMahatmyamDay,
      if (sponsorName != null) 'sponsorName': sponsorName,
      'autoAssignImportantToSponsor': autoAssignImportantToSponsor,
    };
  }

  factory ReadingSession.fromJson(Map<String, dynamic> json) {
    return ReadingSession(
      id: json['id'],
      name: json['name'],
      bookId: json['bookId'],
      startDate: DateTime.parse(json['startDate']),
      endDate: DateTime.parse(json['endDate']),
      userProfileId: json['userProfileId'],
      readerIds: List<String>.from(json['readerIds']),
      colorCode: json['colorCode'],
      includeMahatmyam: json['includeMahatmyam'] ?? false,
      separateMahatmyamDay: json['separateMahatmyamDay'] ?? false,
      sponsorName: json['sponsorName'] as String?,
      autoAssignImportantToSponsor:
          json['autoAssignImportantToSponsor'] ?? false,
    );
  }

  /// Available colors for session visualization on calendar
  static List<String> get availableColors => AppConstants.sessionColors;
}

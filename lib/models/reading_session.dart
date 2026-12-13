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
  });

  static DateTime _dateOnlyUtc(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  /// Calendar start date normalized to UTC midnight for timezone-safe comparisons.
  DateTime get startDay => _dateOnlyUtc(startDate);

  /// Calendar end date normalized to UTC midnight for timezone-safe comparisons.
  DateTime get endDay => _dateOnlyUtc(endDate);

  /// Total inclusive calendar days covered by this session.
  int get totalDays => endDay.difference(startDay).inDays + 1;

  bool isActive([DateTime? referenceDate]) {
    final today = _dateOnlyUtc(referenceDate ?? DateTime.now());
    return !today.isBefore(startDay) && !today.isAfter(endDay);
  }

  bool isUpcoming([DateTime? referenceDate]) {
    final today = _dateOnlyUtc(referenceDate ?? DateTime.now());
    return today.isBefore(startDay);
  }

  bool isCompleted([DateTime? referenceDate]) {
    final today = _dateOnlyUtc(referenceDate ?? DateTime.now());
    return today.isAfter(endDay);
  }

  /// Returns true if [day] falls inclusively on any calendar date of this session.
  bool coversDay(DateTime day) {
    final target = _dateOnlyUtc(day);
    return !target.isBefore(startDay) && !target.isAfter(endDay);
  }

  /// Returns true if this session overlaps the inclusive calendar range [rangeStart, rangeEnd].
  bool overlapsRange(DateTime rangeStart, DateTime rangeEnd) {
    final start = _dateOnlyUtc(rangeStart);
    final end = _dateOnlyUtc(rangeEnd);
    return !startDay.isAfter(end) && !endDay.isBefore(start);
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
    );
  }

  /// Available colors for session visualization on calendar
  static List<String> get availableColors => AppConstants.sessionColors;
}

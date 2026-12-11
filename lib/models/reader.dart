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
  });

  int get totalLines => endLine >= startLine ? endLine - startLine + 1 : 0;
  int get totalParagraphs =>
      endParagraph >= startParagraph ? endParagraph - startParagraph + 1 : 0;
  int get totalChapters =>
      endChapter >= startChapter ? endChapter - startChapter + 1 : 0;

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
    );
  }
}

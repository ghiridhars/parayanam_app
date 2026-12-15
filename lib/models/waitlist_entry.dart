/// A reader queued on the waitlist for a Saptaham day when Adhyayam slots are
/// full or a reader is awaiting promotion after a cancellation.
class WaitlistEntry {
  final String id;
  final String name;
  final int dayNumber;
  final String? preferredCategoryId;
  final DateTime addedAt;

  const WaitlistEntry({
    required this.id,
    required this.name,
    required this.dayNumber,
    this.preferredCategoryId,
    required this.addedAt,
  });

  WaitlistEntry copyWith({
    String? id,
    String? name,
    int? dayNumber,
    String? preferredCategoryId,
    bool clearPreferredCategory = false,
    DateTime? addedAt,
  }) {
    return WaitlistEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      dayNumber: dayNumber ?? this.dayNumber,
      preferredCategoryId: clearPreferredCategory
          ? null
          : (preferredCategoryId ?? this.preferredCategoryId),
      addedAt: addedAt ?? this.addedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'dayNumber': dayNumber,
      if (preferredCategoryId != null)
        'preferredCategoryId': preferredCategoryId,
      'addedAt': addedAt.toIso8601String(),
    };
  }

  factory WaitlistEntry.fromJson(Map<String, dynamic> json) {
    return WaitlistEntry(
      id: json['id'] as String,
      name: json['name'] as String,
      dayNumber: (json['dayNumber'] as int?) ?? 1,
      preferredCategoryId: json['preferredCategoryId'] as String?,
      addedAt: DateTime.parse(json['addedAt'] as String),
    );
  }
}

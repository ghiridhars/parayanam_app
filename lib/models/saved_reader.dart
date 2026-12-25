/// A session-scoped saved reader entry remembering name and preferred/last
/// assigned category for fast type-ahead autocomplete on subsequent days.
class SavedReader {
  final String name;
  final String categoryId;
  final DateTime updatedAt;

  const SavedReader({
    required this.name,
    required this.categoryId,
    required this.updatedAt,
  });

  String get normalizedKey => name.trim().toLowerCase();

  SavedReader copyWith({
    String? name,
    String? categoryId,
    DateTime? updatedAt,
  }) {
    return SavedReader(
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'categoryId': categoryId,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory SavedReader.fromJson(Map<String, dynamic> json) {
    return SavedReader(
      name: json['name'] as String,
      categoryId: json['categoryId'] as String,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}

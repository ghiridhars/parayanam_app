/// Persisted record representing an unfinished Adhyayam (or remaining sloka
/// range of an interrupted Adhyayam) carried forward from [fromDay] to [toDay].
class CarryForwardRecord {
  /// Slot identifier on [toDay]. Equals [baseAdhyayamId] for whole-Adhyayam
  /// carry-forwards, or a deterministic split slot id for partial sloka splits.
  final String id;

  /// Slot identifier on [fromDay] that was moved or partially split.
  final String sourceSlotId;

  /// Canonical [AdhyayamEntry.id] from [BhagavatamSchedule] (e.g., `s3_ch20`).
  final String baseAdhyayamId;

  /// Day from which this reading portion was carried forward (`0`..`6`).
  final int fromDay;

  /// Target day receiving this reading portion (`1`..`7`).
  final int toDay;

  /// 1-based inclusive starting sloka carried forward to [toDay].
  final int startSloka;

  /// 1-based inclusive ending sloka carried forward to [toDay].
  final int endSloka;

  /// Full canonical sloka count of [baseAdhyayamId].
  final int canonicalSlokaCount;

  final DateTime createdAt;

  const CarryForwardRecord({
    required this.id,
    required this.sourceSlotId,
    required this.baseAdhyayamId,
    required this.fromDay,
    required this.toDay,
    required this.startSloka,
    required this.endSloka,
    required this.canonicalSlokaCount,
    required this.createdAt,
  });

  bool get isPartial => startSloka > 1 || endSloka < canonicalSlokaCount;

  int get slokaCount => endSloka >= startSloka ? endSloka - startSloka + 1 : 0;

  String get slokaRangeLabel => 'Slokas $startSloka–$endSloka';

  CarryForwardRecord copyWith({
    String? id,
    String? sourceSlotId,
    String? baseAdhyayamId,
    int? fromDay,
    int? toDay,
    int? startSloka,
    int? endSloka,
    int? canonicalSlokaCount,
    DateTime? createdAt,
  }) {
    return CarryForwardRecord(
      id: id ?? this.id,
      sourceSlotId: sourceSlotId ?? this.sourceSlotId,
      baseAdhyayamId: baseAdhyayamId ?? this.baseAdhyayamId,
      fromDay: fromDay ?? this.fromDay,
      toDay: toDay ?? this.toDay,
      startSloka: startSloka ?? this.startSloka,
      endSloka: endSloka ?? this.endSloka,
      canonicalSlokaCount: canonicalSlokaCount ?? this.canonicalSlokaCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sourceSlotId': sourceSlotId,
      'baseAdhyayamId': baseAdhyayamId,
      'fromDay': fromDay,
      'toDay': toDay,
      'startSloka': startSloka,
      'endSloka': endSloka,
      'canonicalSlokaCount': canonicalSlokaCount,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CarryForwardRecord.fromJson(Map<String, dynamic> json) {
    return CarryForwardRecord(
      id: json['id'] as String,
      sourceSlotId: json['sourceSlotId'] as String,
      baseAdhyayamId: json['baseAdhyayamId'] as String,
      fromDay: json['fromDay'] as int,
      toDay: json['toDay'] as int,
      startSloka: json['startSloka'] as int,
      endSloka: json['endSloka'] as int,
      canonicalSlokaCount: json['canonicalSlokaCount'] as int,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

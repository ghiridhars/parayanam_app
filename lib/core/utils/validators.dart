import '../constants/app_constants.dart';

/// Parsed and validated canonical sloka-range limits for a category.
typedef ValidatedCategoryRange = ({String id, int minLines, int? maxLines});

/// Shared input validators used across screens and widgets.
class Validators {
  Validators._();

  /// Validates a reader's display name and returns an error message or `null`.
  static String? readerName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Please enter reader name';
    }
    if (trimmed.length < AppConstants.minReaderNameLength) {
      return 'Reader name must be at least ${AppConstants.minReaderNameLength} characters';
    }
    if (trimmed.length > AppConstants.maxReaderNameLength) {
      return 'Reader name must be at most ${AppConstants.maxReaderNameLength} characters';
    }
    return null;
  }

  /// Validates a set of canonical category Min/Max line ranges atomically.
  ///
  /// Checks positive bounds, `max >= min`, and ensures ranges do not overlap
  /// or leave uncovered gaps between adjacent tiers.
  static ({String? error, List<ValidatedCategoryRange>? ranges})
      validateCanonicalCategoryRanges(
    List<({String id, String minText, String maxText})> inputs,
  ) {
    final parsed = <ValidatedCategoryRange>[];

    for (final input in inputs) {
      final minTrim = input.minText.trim();
      final maxTrim = input.maxText.trim();
      final minLines = int.tryParse(minTrim);
      final maxLines = maxTrim.isEmpty ? null : int.tryParse(maxTrim);

      if (minLines == null ||
          minLines < 1 ||
          (maxTrim.isNotEmpty && (maxLines == null || maxLines < minLines))) {
        return (
          error:
              'Category ${input.id}: Min slokas must be at least 1 and Max slokas (if set) must be >= Min slokas',
          ranges: null,
        );
      }

      parsed.add((id: input.id, minLines: minLines, maxLines: maxLines));
    }

    // Check overlaps and gaps after sorting by minLines ascending
    final sorted = List<ValidatedCategoryRange>.from(parsed)
      ..sort((a, b) => a.minLines.compareTo(b.minLines));

    for (int i = 0; i < sorted.length - 1; i++) {
      final current = sorted[i];
      final next = sorted[i + 1];

      if (current.maxLines == null || next.minLines <= current.maxLines!) {
        return (
          error:
              'Category ${current.id} and Category ${next.id} sloka ranges overlap',
          ranges: null,
        );
      }
      if (next.minLines > current.maxLines! + 1) {
        return (
          error:
              'Gap between Category ${current.id} (max ${current.maxLines}) and Category ${next.id} (min ${next.minLines})',
          ranges: null,
        );
      }
    }

    return (error: null, ranges: parsed);
  }
}

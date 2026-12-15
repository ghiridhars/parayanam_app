import 'package:flutter_test/flutter_test.dart';
import 'package:reader_app/models/bhagavatam_schedule.dart';
import 'package:reader_app/models/reader_category.dart';

void main() {
  group('BhagavatamSchedule Canonical Data Tests', () {
    test('standard 7-day schedule matches SLOKA NUMBER.pdf exact counts and totals', () {
      final schedule = BhagavatamSchedule.getSchedule(includeMahatmyam: false);

      expect(schedule.length, 7);
      expect(
        schedule.map((d) => d.totalAdhyayams).toList(),
        [51, 51, 51, 51, 51, 49, 31],
      );
      expect(
        schedule.map((d) => d.totalSlokas).toList(),
        [2110, 2168, 2047, 2059, 2132, 2212, 1371],
      );

      final grandAdhyayams =
          schedule.fold<int>(0, (sum, d) => sum + d.totalAdhyayams);
      final grandSlokas =
          schedule.fold<int>(0, (sum, d) => sum + d.totalSlokas);
      expect(grandAdhyayams, 335);
      expect(grandSlokas, 14099);
    });

    test('schedule with Mahatmyam prepends 6 chapters (504 slokas) to Day 1', () {
      final schedule = BhagavatamSchedule.getSchedule(includeMahatmyam: true);

      expect(schedule.length, 7);
      expect(schedule.first.totalAdhyayams, 57);
      expect(schedule.first.totalSlokas, 2614);
      expect(schedule.first.adhyayams.first.id, 'mahatmyam_1');
      expect(schedule.first.adhyayams.first.slokaCount, 80);
      expect(schedule.first.adhyayams[5].id, 'mahatmyam_6');
      expect(schedule.first.adhyayams[5].slokaCount, 103);
      expect(schedule.first.adhyayams[6].id, 's1_ch1');

      final grandAdhyayams =
          schedule.fold<int>(0, (sum, d) => sum + d.totalAdhyayams);
      final grandSlokas =
          schedule.fold<int>(0, (sum, d) => sum + d.totalSlokas);
      expect(grandAdhyayams, 341);
      expect(grandSlokas, 14603);
    });

    test('all 341 entries have unique IDs and contiguous orderInDay per day', () {
      final schedule = BhagavatamSchedule.getSchedule(includeMahatmyam: true);
      final seenIds = <String>{};

      for (final day in schedule) {
        for (int i = 0; i < day.adhyayams.length; i++) {
          final entry = day.adhyayams[i];
          expect(entry.dayNumber, day.dayNumber);
          expect(entry.orderInDay, i + 1);
          expect(seenIds.add(entry.id), isTrue, reason: 'Duplicate ID ${entry.id}');
        }
      }
      expect(seenIds.length, 341);
    });

    test('separate Mahatmyam Eve schedule exposes Day 0 (6 Adhyayams, 504 slokas) plus Days 1–7', () {
      final schedule = BhagavatamSchedule.getSchedule(
        includeMahatmyam: true,
        separateMahatmyamDay: true,
      );
      expect(schedule.length, 8);
      expect(schedule.first.dayNumber, 0);
      expect(schedule.first.totalAdhyayams, 6);
      expect(schedule.first.totalSlokas, 504);
      expect(schedule[1].dayNumber, 1);
      expect(schedule[1].totalAdhyayams, 51);
      expect(schedule[1].totalSlokas, 2110);
      expect(
        BhagavatamSchedule.totalAdhyayams(
          includeMahatmyam: true,
          separateMahatmyamDay: true,
        ),
        341,
      );
      expect(
        BhagavatamSchedule.totalSlokas(
          includeMahatmyam: true,
          separateMahatmyamDay: true,
        ),
        14603,
      );
    });

    test('all 45 Important Adhyayams from IMPORTANT SLOKAS LIST.xlsx are present with exact per-day counts', () {
      final important = BhagavatamSchedule.importantEntries;
      expect(important.length, 45);
      final countsByDay = <int, int>{};
      for (final e in important) {
        expect(e.isImportant, isTrue);
        expect(e.importantTitle, isNotNull);
        countsByDay[e.dayNumber] = (countsByDay[e.dayNumber] ?? 0) + 1;
      }
      expect(
        countsByDay,
        const {1: 4, 2: 5, 3: 4, 4: 13, 5: 10, 6: 4, 7: 5},
      );
      expect(
        important.firstWhere((e) => e.id == 's10_ch31').importantTitle,
        'Gopika Geetham',
      );
    });
  });

  group('BhagavatamSchedule Auto-Suggestion & Fallback Tests', () {
    final categories = ReaderCategory.getDefaultCategories();
    final catA = categories.firstWhere((c) => c.id == 'A');
    final catB = categories.firstWhere((c) => c.id == 'B');
    final catC = categories.firstWhere((c) => c.id == 'C');
    final catD = categories.firstWhere((c) => c.id == 'D');

    test('suggestAdhyayam selects first matching Adhyayam out of order on Day 1', () {
      final day1 = BhagavatamSchedule.getDaySchedule(1);
      final unassigned = List<AdhyayamEntry>.from(day1.adhyayams);

      // Category A (50+) skips Ch 1-6 (23-45) and selects Skandham I, Ch 7 (58)
      final sugA = BhagavatamSchedule.suggestAdhyayam(
        unassigned: unassigned,
        category: catA,
      );
      expect(sugA, isNotNull);
      expect(sugA!.isExactCategoryMatch, isTrue);
      expect(sugA.adhyayam.id, 's1_ch7');
      expect(sugA.adhyayam.slokaCount, 58);

      // Category D (<30) selects Skandham I, Ch 1 (23)
      final sugD = BhagavatamSchedule.suggestAdhyayam(
        unassigned: unassigned,
        category: catD,
      );
      expect(sugD, isNotNull);
      expect(sugD!.isExactCategoryMatch, isTrue);
      expect(sugD.adhyayam.id, 's1_ch1');
      expect(sugD.adhyayam.slokaCount, 23);

      // Category C (30-39) selects Skandham I, Ch 2 (34)
      final sugC = BhagavatamSchedule.suggestAdhyayam(
        unassigned: unassigned,
        category: catC,
      );
      expect(sugC, isNotNull);
      expect(sugC!.isExactCategoryMatch, isTrue);
      expect(sugC.adhyayam.id, 's1_ch2');
      expect(sugC.adhyayam.slokaCount, 34);

      // Category B (40-49) selects Skandham I, Ch 3 (45)
      final sugB = BhagavatamSchedule.suggestAdhyayam(
        unassigned: unassigned,
        category: catB,
      );
      expect(sugB, isNotNull);
      expect(sugB!.isExactCategoryMatch, isTrue);
      expect(sugB.adhyayam.id, 's1_ch3');
      expect(sugB.adhyayam.slokaCount, 45);
    });

    test('suggestAdhyayam falls back to nearest sloka count when category is exhausted on Day 6', () {
      final day6 = BhagavatamSchedule.getDaySchedule(6);
      // Remove all 4 Category D (<30) chapters on Day 6
      final unassigned = day6.adhyayams
          .where((a) => !catD.matchesSlokaCount(a.slokaCount))
          .toList();

      expect(day6.adhyayams.length - unassigned.length, 4);

      final fallback = BhagavatamSchedule.suggestAdhyayam(
        unassigned: unassigned,
        category: catD,
      );
      expect(fallback, isNotNull);
      expect(fallback!.isExactCategoryMatch, isFalse);
      expect(fallback.fallbackNotice, isNotNull);
      expect(fallback.adhyayam.id, 's10_ch65');
      expect(fallback.adhyayam.slokaCount, 32);
    });

    test('suggestAdhyayam returns null when no unassigned Adhyayams remain', () {
      final suggestion = BhagavatamSchedule.suggestAdhyayam(
        unassigned: const [],
        category: catA,
      );
      expect(suggestion, isNull);
    });
  });
}

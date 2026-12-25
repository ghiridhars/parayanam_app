import 'package:flutter_test/flutter_test.dart';
import 'package:reader_app/models/bhagavatam_schedule.dart';
import 'package:reader_app/models/carry_forward_record.dart';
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

    test('all 39 SLOKAS.docx hourly milestones expose exact 7:00 AM – 12:00 PM targetTimeLabel values', () {
      final expectedByDay = <int, Map<String, String>>{
        1: {
          's1_ch9': '7:00 AM',
          's1_ch17': '8:00 AM',
          's2_ch7': '9:00 AM',
          's3_ch5': '10:00 AM',
          's3_ch14': '11:00 AM',
          's3_ch22': '12:00 PM',
        },
        2: {
          's3_ch30': '7:00 AM',
          's4_ch7': '8:00 AM',
          's4_ch14': '9:00 AM',
          's4_ch24': '10:00 AM',
          's4_ch31': '11:00 AM',
          's5_ch9': '12:00 PM',
        },
        3: {
          's5_ch18': '7:00 AM',
          's5_ch26': '8:00 AM',
          's6_ch9': '9:00 AM',
          's6_ch18': '10:00 AM',
          's7_ch8': '11:00 AM',
          's7_ch15': '12:00 PM',
        },
        4: {
          's8_ch9': '7:00 AM',
          's8_ch18': '8:00 AM',
          's9_ch3': '9:00 AM',
          's9_ch11': '10:00 AM',
          's9_ch21': '11:00 AM',
          's10_ch3': '12:00 PM',
        },
        5: {
          's10_ch12': '7:00 AM',
          's10_ch19': '8:00 AM',
          's10_ch30': '9:00 AM',
          's10_ch40': '10:00 AM',
          's10_ch47': '11:00 AM',
          's10_ch54': '12:00 PM',
        },
        6: {
          's10_ch62': '7:00 AM',
          's10_ch71': '8:00 AM',
          's10_ch80': '9:00 AM',
          's10_ch87': '10:00 AM',
          's11_ch5': '11:00 AM',
          's11_ch13': '12:00 PM',
        },
        7: {
          's11_ch21': '7:00 AM',
          's11_ch28': '8:00 AM',
          's12_ch6': '9:00 AM',
        },
      };

      int totalMilestones = 0;
      for (final day in BhagavatamSchedule.getSchedule()) {
        final actual = <String, String>{
          for (final e in day.adhyayams)
            if (e.hasTargetTime) e.id: e.targetTimeLabel!,
        };
        expect(actual, expectedByDay[day.dayNumber]);
        totalMilestones += actual.length;
      }
      expect(totalMilestones, 39);

      // Mahatmyam Eve has no hourly target timestamps
      final eve = BhagavatamSchedule.getDaySchedule(
        BhagavatamSchedule.mahatmyamDayNumber,
      );
      expect(eve.adhyayams.where((e) => e.hasTargetTime), isEmpty);
    });

    test('compactTargetTimeLabel and buildTimelineRulerSlots compute 6 AM start, mid-hour graduations, and hourly milestones', () {
      // Day 0 (Mahatmyam Eve) returns empty ruler slots
      final eve = BhagavatamSchedule.getDaySchedule(
        BhagavatamSchedule.mahatmyamDayNumber,
      );
      expect(eve.buildTimelineRulerSlots(), isEmpty);

      // Day 1: 6 AM at #1, 7 AM at s1_ch9, 7:30 at s1_ch14 (within #12..#16), 8 AM at s1_ch17, 12 PM at s3_ch22
      final day1 = BhagavatamSchedule.getDaySchedule(1);
      final d1Slots = day1.buildTimelineRulerSlots();
      expect(d1Slots.length, day1.adhyayams.length);
      expect(d1Slots['s1_ch1']?.startLabel, '6 AM');
      expect(d1Slots['s1_ch1']?.hourBandLabel, '6–7 AM');
      expect(d1Slots['s1_ch9']?.milestoneLabel, '7 AM');
      expect(
        day1.adhyayams.firstWhere((e) => e.id == 's1_ch9').compactTargetTimeLabel,
        '7 AM',
      );
      expect(d1Slots['s1_ch14']?.midHourLabel, '7:30');
      expect(d1Slots['s1_ch14']?.hourBandLabel, '7–8 AM');
      expect(d1Slots['s1_ch17']?.milestoneLabel, '8 AM');
      expect(d1Slots['s3_ch22']?.milestoneLabel, '12 PM');
      expect(d1Slots['s3_ch22']?.hourBandLabel, '11 AM–12 PM');
      expect(
        day1.adhyayams.firstWhere((e) => e.id == 's3_ch22').compactTargetTimeLabel,
        '12 PM',
      );

      // Day 7: 6 AM start, 7–9 AM milestones, trailing chapters marked After 9 AM (no fake 10 AM)
      final day7 = BhagavatamSchedule.getDaySchedule(7);
      final d7Slots = day7.buildTimelineRulerSlots();
      expect(d7Slots['s11_ch14']?.startLabel, '6 AM');
      expect(d7Slots['s12_ch6']?.milestoneLabel, '9 AM');
      for (int ch = 7; ch <= 13; ch++) {
        final trailing = d7Slots['s12_ch$ch'];
        expect(trailing, isNotNull);
        expect(trailing!.milestoneLabel, isNull);
        expect(trailing.hourBandLabel, 'After 9 AM');
        expect(trailing.compactBandLabel, '9+');
      }
    });

    test('resolveEffectiveSchedule handles whole carry-forward, partial sloka splits, multi-day chaining, and Day 0 -> Day 1', () {
      final now = DateTime(2026, 12, 11, 12, 0);
      final records = [
        // Day 0 -> Day 1 whole Mahatmyam chapter
        CarryForwardRecord(
          id: 'mahatmyam_6',
          sourceSlotId: 'mahatmyam_6',
          baseAdhyayamId: 'mahatmyam_6',
          fromDay: 0,
          toDay: 1,
          startSloka: 1,
          endSloka: 103,
          canonicalSlokaCount: 103,
          createdAt: now,
        ),
        // Day 1 -> Day 2 partial split on s3_ch20 (53 slokas: 1-25 stay, 26-53 move)
        CarryForwardRecord(
          id: 's3_ch20__d2_26_53',
          sourceSlotId: 's3_ch20',
          baseAdhyayamId: 's3_ch20',
          fromDay: 1,
          toDay: 2,
          startSloka: 26,
          endSloka: 53,
          canonicalSlokaCount: 53,
          createdAt: now,
        ),
        // Day 1 -> Day 2 whole carry-forward of s3_ch22 (has 12:00 PM checkpoint on Day 1)
        CarryForwardRecord(
          id: 's3_ch22',
          sourceSlotId: 's3_ch22',
          baseAdhyayamId: 's3_ch22',
          fromDay: 1,
          toDay: 2,
          startSloka: 1,
          endSloka: 39,
          canonicalSlokaCount: 39,
          createdAt: now,
        ),
        // Chain: Day 2 -> Day 3 partial split on carried-in s3_ch20__d2_26_53 (26-40 stay on Day 2, 41-53 move to Day 3)
        CarryForwardRecord(
          id: 's3_ch20__d3_41_53',
          sourceSlotId: 's3_ch20__d2_26_53',
          baseAdhyayamId: 's3_ch20',
          fromDay: 2,
          toDay: 3,
          startSloka: 41,
          endSloka: 53,
          canonicalSlokaCount: 53,
          createdAt: now,
        ),
      ];

      final resolved = BhagavatamSchedule.resolveEffectiveSchedule(
        includeMahatmyam: true,
        separateMahatmyamDay: true,
        carryForwards: records,
      );

      final day0 = resolved.firstWhere((d) => d.dayNumber == 0);
      final day1 = resolved.firstWhere((d) => d.dayNumber == 1);
      final day2 = resolved.firstWhere((d) => d.dayNumber == 2);
      final day3 = resolved.firstWhere((d) => d.dayNumber == 3);

      // Day 0: 5 remaining, 1 carried out
      expect(day0.totalAdhyayams, 5);
      expect(day0.carriedOutRecords.length, 1);

      // Day 1: mahatmyam_6 prepended at #1, s3_ch20 trimmed to 1-25, s3_ch22 removed
      expect(day1.adhyayams.first.id, 'mahatmyam_6');
      expect(day1.adhyayams.first.carriedFromDay, 0);
      expect(day1.adhyayams.first.orderInDay, 1);
      final d1Ch20 = day1.adhyayams.firstWhere((e) => e.id == 's3_ch20');
      expect(d1Ch20.startSloka, 1);
      expect(d1Ch20.endSloka, 25);
      expect(d1Ch20.slokaCount, 25);
      expect(d1Ch20.fullTitle, 'Skandham III • Adhyayam 20 (Slokas 1–25)');
      expect(day1.adhyayams.any((e) => e.id == 's3_ch22'), isFalse);
      expect(day1.carriedOutRecords.length, 2);

      // Day 2: #1 is s3_ch20 trimmed to 26-40 (15 slokas), #2 is s3_ch22 (39 slokas, stale 12:00 PM cleared!)
      expect(day2.adhyayams[0].id, 's3_ch20__d2_26_53');
      expect(day2.adhyayams[0].startSloka, 26);
      expect(day2.adhyayams[0].endSloka, 40);
      expect(day2.adhyayams[0].slokaCount, 15);
      expect(day2.adhyayams[1].id, 's3_ch22');
      expect(day2.adhyayams[1].carriedFromDay, 1);
      expect(day2.adhyayams[1].hasTargetTime, isFalse);
      expect(day2.adhyayams[1].targetTimeLabel, isNull);

      // Day 3: #1 is chained s3_ch20 41-53 (13 slokas)
      expect(day3.adhyayams.first.id, 's3_ch20__d3_41_53');
      expect(day3.adhyayams.first.startSloka, 41);
      expect(day3.adhyayams.first.endSloka, 53);
      expect(day3.adhyayams.first.slokaCount, 13);
      expect(day3.adhyayams.first.carriedFromDay, 2);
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

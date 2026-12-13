import 'package:flutter_test/flutter_test.dart';
import 'package:reader_app/models/reader_category.dart';
import 'package:reader_app/core/constants/app_constants.dart';

void main() {
  group('ReaderCategory Model Tests', () {
    test('ReaderCategory getDefaultCategories returns 4 categories', () {
      final categories = ReaderCategory.getDefaultCategories();

      expect(categories.length, 4);
      expect(categories[0].id, 'A');
      expect(categories[1].id, 'B');
      expect(categories[2].id, 'C');
      expect(categories[3].id, 'D');
    });

    test('Category A has correct canonical Saptaham defaults (50+)', () {
      final categories = ReaderCategory.getDefaultCategories();
      final categoryA = categories.firstWhere((c) => c.id == 'A');

      expect(categoryA.name, 'Category A');
      expect(categoryA.lineCount, AppConstants.categoryALines);
      expect(categoryA.minLines, 50);
      expect(categoryA.maxLines, isNull);
      expect(categoryA.rangeLabel, '50+ slokas');
      expect(categoryA.matchesSlokaCount(50), isTrue);
      expect(categoryA.matchesSlokaCount(85), isTrue);
      expect(categoryA.matchesSlokaCount(49), isFalse);
    });

    test('Category B has correct canonical Saptaham defaults (40-49)', () {
      final categories = ReaderCategory.getDefaultCategories();
      final categoryB = categories.firstWhere((c) => c.id == 'B');

      expect(categoryB.name, 'Category B');
      expect(categoryB.lineCount, AppConstants.categoryBLines);
      expect(categoryB.minLines, 40);
      expect(categoryB.maxLines, 49);
      expect(categoryB.rangeLabel, '40–49 slokas');
      expect(categoryB.matchesSlokaCount(40), isTrue);
      expect(categoryB.matchesSlokaCount(49), isTrue);
      expect(categoryB.matchesSlokaCount(50), isFalse);
      expect(categoryB.matchesSlokaCount(39), isFalse);
    });

    test('Category C has correct canonical Saptaham defaults (30-39)', () {
      final categories = ReaderCategory.getDefaultCategories();
      final categoryC = categories.firstWhere((c) => c.id == 'C');

      expect(categoryC.name, 'Category C');
      expect(categoryC.lineCount, AppConstants.categoryCLines);
      expect(categoryC.minLines, 30);
      expect(categoryC.maxLines, 39);
      expect(categoryC.rangeLabel, '30–39 slokas');
      expect(categoryC.matchesSlokaCount(30), isTrue);
      expect(categoryC.matchesSlokaCount(39), isTrue);
      expect(categoryC.matchesSlokaCount(40), isFalse);
      expect(categoryC.matchesSlokaCount(29), isFalse);
    });

    test('Category D has correct canonical Saptaham defaults (<30)', () {
      final categories = ReaderCategory.getDefaultCategories();
      final categoryD = categories.firstWhere((c) => c.id == 'D');

      expect(categoryD.name, 'Category D');
      expect(categoryD.lineCount, AppConstants.categoryDLines);
      expect(categoryD.minLines, 1);
      expect(categoryD.maxLines, 29);
      expect(categoryD.rangeLabel, '<30 slokas');
      expect(categoryD.matchesSlokaCount(9), isTrue);
      expect(categoryD.matchesSlokaCount(29), isTrue);
      expect(categoryD.matchesSlokaCount(30), isFalse);
    });

    test('ReaderCategory serializes and deserializes range fields correctly', () {
      final category = ReaderCategory(
        id: 'X',
        name: 'Custom Category',
        description: 'Test category',
        lineCount: 60,
        minLines: 55,
        maxLines: 75,
        paragraphCount: 15,
      );

      final json = category.toJson();
      expect(json['id'], 'X');
      expect(json['minLines'], 55);
      expect(json['maxLines'], 75);

      final restored = ReaderCategory.fromJson(json);
      expect(restored.id, 'X');
      expect(restored.name, 'Custom Category');
      expect(restored.minLines, 55);
      expect(restored.maxLines, 75);
      expect(restored.lineCount, 60);
      expect(restored.paragraphCount, 15);
    });

    test('ReaderCategory migrates legacy JSON without minLines for A/B/C/D', () {
      final legacyA = ReaderCategory.fromJson({
        'id': 'A',
        'name': 'Category A',
        'description': 'Reader who reads more than 100 lines',
        'lineCount': 100,
        'paragraphCount': 10,
        'chapterCount': 5,
      });

      expect(legacyA.minLines, 50);
      expect(legacyA.maxLines, isNull);
      expect(legacyA.rangeLabel, '50+ slokas');

      final legacyD = ReaderCategory.fromJson({
        'id': 'D',
        'name': 'Category D',
        'description': 'Reader who reads less than 40 lines',
        'lineCount': 30,
      });

      expect(legacyD.minLines, 1);
      expect(legacyD.maxLines, 29);
      expect(legacyD.rangeLabel, '<30 slokas');
    });

    test('ReaderCategory uses default paragraphCount if missing in JSON', () {
      final json = {
        'id': 'Z',
        'name': 'Missing Paragraph Count',
        'description': 'Test',
        'lineCount': 100,
      };

      final category = ReaderCategory.fromJson(json);

      expect(category.paragraphCount, AppConstants.categoryAParagraphs);
      expect(category.minLines, 1);
      expect(category.maxLines, 100);
    });
  });
}

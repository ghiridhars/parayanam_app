// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_app/models/bhagavatam_schedule.dart';
import 'package:reader_app/models/reader.dart';
import 'package:reader_app/models/reader_category.dart';
import 'package:reader_app/widgets/adhyayam_tile.dart';

void main() {
  final entry = BhagavatamSchedule.getDaySchedule(1)
      .adhyayams
      .firstWhere((a) => a.id == 's1_ch7');
  final category = ReaderCategory.getDefaultCategories()
      .firstWhere((c) => c.id == 'A');

  Reader assigned() => Reader(
        id: 'r1',
        name: 'Meera',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 11, 9, 15),
        startLine: 1,
        endLine: 58,
        startParagraph: 1,
        endParagraph: 1,
        startChapter: 7,
        endChapter: 7,
        bookId: 'bhagavatam',
        dayNumber: 1,
        adhyayamId: 's1_ch7',
        skandhamName: 'Skandham I',
        adhyayamNumber: 7,
        slokaCount: 58,
      );

  Future<void> pumpTile(
    WidgetTester tester, {
    AdhyayamEntry? customEntry,
    Reader? reader,
    bool isSuggested = false,
    bool isReadOnly = false,
    Size size = const Size(360, 640),
    double textScale = 1.0,
    VoidCallback? onTap,
    VoidCallback? onEdit,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdhyayamTile(
              entry: customEntry ?? entry,
              naturalCategory: category,
              assignedReader: reader,
              isSuggested: isSuggested,
              isReadOnly: isReadOnly,
              categoryColor: (_) => Colors.green,
              onTap: onTap,
              onEdit: onEdit,
              onDelete: reader == null ? null : () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('AdhyayamTile', () {
    testWidgets('open tile shows large title, lines badge and tap prompt', (tester) async {
      var tapped = false;
      await pumpTile(tester, onTap: () => tapped = true);

      final title = tester.widget<Text>(find.text('Skandham I • Adhyayam 7'));
      expect(title.style?.fontSize, 20);
      final slokas = tester.widget<Text>(find.text('58'));
      expect(slokas.style?.fontSize, 22);
      expect(find.text('slokas'), findsOneWidget);
      expect(find.text('lines'), findsNothing);
      expect(find.text('Open — tap to assign'), findsOneWidget);
      expect(find.text('Slot 7'), findsNothing);

      await tester.tap(find.text('Skandham I • Adhyayam 7'));
      expect(tapped, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('assigned tile shows reader name, is not tappable and offers delete', (tester) async {
      var tapped = false;
      await pumpTile(tester, reader: assigned(), onTap: () => tapped = true);

      expect(find.text('Meera (A)'), findsOneWidget);
      expect(find.byTooltip('Delete reader'), findsOneWidget);

      await tester.tap(find.text('Skandham I • Adhyayam 7'));
      expect(tapped, isFalse);
    });

    testWidgets('suggested tile shows Suggested tag and fits at 1.3x text scale', (tester) async {
      await pumpTile(tester, isSuggested: true, textScale: 1.3);
      expect(find.text('Suggested'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('read-only open tile shows plain Open label and ignores taps', (tester) async {
      var tapped = false;
      await pumpTile(
        tester,
        isReadOnly: true,
        onTap: () => tapped = true,
      );

      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Open — tap to assign'), findsNothing);
      await tester.tap(find.text('Skandham I • Adhyayam 7'));
      expect(tapped, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('read-only assigned tile hides delete button', (tester) async {
      await pumpTile(
        tester,
        reader: assigned(),
        isReadOnly: true,
      );

      expect(find.text('Meera (A)'), findsOneWidget);
      expect(find.byTooltip('Delete reader'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('long Skandham title and 50-char reader name fit 320x640 at 1.5x scale without overflow', (tester) async {
      final longEntry = BhagavatamSchedule.getDaySchedule(5)
          .adhyayams
          .firstWhere((e) => e.skandhamName.contains('Purvardham'));
      final longReader = assigned().copyWith(
        name: 'Sri Venkataramana Narasimha Murthy Sharma Garu 123',
        adhyayamId: longEntry.id,
        skandhamName: longEntry.skandhamName,
        adhyayamNumber: longEntry.adhyayamNumber,
        slokaCount: longEntry.slokaCount,
      );

      await pumpTile(
        tester,
        customEntry: longEntry,
        reader: longReader,
        size: const Size(320, 640),
        textScale: 1.5,
        onEdit: () {},
      );
      expect(find.byTooltip('Edit reader'), findsOneWidget);
      expect(find.byTooltip('Delete reader'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('assigned tile shows Edit reader button, triggers callback, hides in read-only, and aligns side-by-side on tablets', (tester) async {
      var edited = false;
      await pumpTile(
        tester,
        reader: assigned(),
        size: const Size(800, 1280),
        onEdit: () => edited = true,
      );

      final editFinder = find.byTooltip('Edit reader');
      final deleteFinder = find.byTooltip('Delete reader');
      expect(editFinder, findsOneWidget);
      expect(deleteFinder, findsOneWidget);

      // Side-by-side on >=500dp width (same vertical center)
      expect(
        tester.getCenter(editFinder).dy,
        closeTo(tester.getCenter(deleteFinder).dy, 1.0),
      );
      expect(
        tester.getCenter(editFinder).dx,
        lessThan(tester.getCenter(deleteFinder).dx),
      );

      await tester.tap(editFinder);
      expect(edited, isTrue);

      // Hidden when read-only
      await pumpTile(
        tester,
        reader: assigned(),
        isReadOnly: true,
        onEdit: () {},
      );
      expect(find.byTooltip('Edit reader'), findsNothing);
    });
  });
}

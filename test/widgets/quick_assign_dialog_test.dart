// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_app/models/bhagavatam_schedule.dart';
import 'package:reader_app/models/reader.dart';
import 'package:reader_app/models/reader_category.dart';
import 'package:reader_app/models/saved_reader.dart';
import 'package:reader_app/models/waitlist_entry.dart';
import 'package:reader_app/widgets/quick_assign_dialog.dart';

void main() {
  final categories = ReaderCategory.getDefaultCategories();
  final entry = BhagavatamSchedule.getDaySchedule(1)
      .adhyayams
      .firstWhere((e) => e.id == 's1_ch7'); // 58 lines -> Category A

  Future<QuickAssignResult?> openDialog(
    WidgetTester tester, {
    required List<ReaderCategory> dialogCategories,
    required ReaderCategory? derivedCategory,
    Size size = const Size(360, 640),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    QuickAssignResult? captured;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                captured = await showQuickAssignDialog(
                  context,
                  entry: entry,
                  categories: dialogCategories,
                  derivedCategory: derivedCategory,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return captured;
  }

  group('QuickAssignDialog Widget Tests', () {
    testWidgets('pre-selects derived category and allows changing category before confirming', (tester) async {
      QuickAssignResult? result;
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showQuickAssignDialog(
                    context,
                    entry: entry,
                    categories: categories,
                    derivedCategory: categories.firstWhere((c) => c.id == 'A'),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Category A pre-selected
      expect(
        tester.widget<ChoiceChip>(find.byKey(const Key('quick_category_chip_A'))).selected,
        isTrue,
      );

      // Empty name validation
      await tester.tap(find.byKey(const Key('quick_assign_confirm_button')));
      await tester.pumpAndSettle();
      expect(find.text('Please enter reader name'), findsOneWidget);

      // Typing clears validation error
      await tester.enterText(find.byKey(const Key('quick_assign_name_field')), 'Sita');
      await tester.pumpAndSettle();
      expect(find.text('Please enter reader name'), findsNothing);

      // Switch category to B and confirm
      await tester.tap(find.byKey(const Key('quick_category_chip_B')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quick_assign_confirm_button')));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.name, 'Sita');
      expect(result!.category.id, 'B');
    });

    testWidgets('falls back to first category when derivedCategory is null and submits via keyboard done', (tester) async {
      QuickAssignResult? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showQuickAssignDialog(
                    context,
                    entry: entry,
                    categories: categories,
                    derivedCategory: null,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<ChoiceChip>(find.byKey(const Key('quick_category_chip_A'))).selected,
        isTrue,
      );

      await tester.enterText(find.byKey(const Key('quick_assign_name_field')), 'Lakshmi');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.name, 'Lakshmi');
      expect(result!.category.id, 'A');
    });

    testWidgets('returns null safely when categories list is empty', (tester) async {
      final result = await openDialog(
        tester,
        dialogCategories: const [],
        derivedCategory: null,
      );
      expect(result, isNull);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('renders without overflow on 320x640 at 1.5x text scale', (tester) async {
      await openDialog(
        tester,
        dialogCategories: categories,
        derivedCategory: categories.first,
        size: const Size(320, 640),
        textScale: 1.5,
      );
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('showEditAssignedReaderDialog edits name, category, sponsor flag and supports 1-tap Waitlist swap', (tester) async {
      tester.view.physicalSize = const Size(400, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final importantEntry = BhagavatamSchedule.getDaySchedule(1)
          .adhyayams
          .firstWhere((e) => e.isImportant); // s1_ch8 Kunthi Stuthi
      final currentReader = Reader(
        id: 'r-sp',
        name: 'Sponsor',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 11, 8, 0),
        startLine: 1,
        endLine: importantEntry.slokaCount,
        startParagraph: 1,
        endParagraph: 1,
        startChapter: importantEntry.adhyayamNumber,
        endChapter: importantEntry.adhyayamNumber,
        bookId: 'bhagavatam',
        dayNumber: 1,
        adhyayamId: importantEntry.id,
        skandhamName: importantEntry.skandhamName,
        adhyayamNumber: importantEntry.adhyayamNumber,
        slokaCount: importantEntry.slokaCount,
        isSponsorAssignment: true,
      );
      final waitlist = [
        WaitlistEntry(
          id: 'wl-1',
          name: 'Meenakshi',
          dayNumber: 1,
          preferredCategoryId: 'B',
          addedAt: DateTime(2026, 12, 11, 8, 30),
        ),
      ];

      EditAssignedReaderResult? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  captured = await showEditAssignedReaderDialog(
                    context,
                    entry: importantEntry,
                    currentReader: currentReader,
                    categories: categories,
                    dayWaitlist: waitlist,
                  );
                },
                child: const Text('Edit'),
              ),
            ),
          ),
        ),
      );

      // 1. Direct rename + category + uncheck sponsor
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sponsor_switch')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('edit_reader_name_field')),
        'Sri Krishna Das',
      );
      await tester.tap(find.byKey(const Key('quick_category_chip_B')));
      await tester.tap(find.byKey(const Key('edit_sponsor_switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit_reader_save_button')));
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(captured!.name, 'Sri Krishna Das');
      expect(captured!.category.id, 'B');
      expect(captured!.isSponsorAssignment, isFalse);
      expect(captured!.swappedWaitlistEntryId, isNull);

      // 2. Re-open and 1-tap swap from Waitlist chip
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      final swapChip = find.byKey(const Key('swap_waitlist_chip_wl-1'));
      await tester.ensureVisible(swapChip);
      await tester.tap(swapChip);
      await tester.pumpAndSettle();
      expect(find.text('Swap & Save'), findsOneWidget);

      await tester.tap(find.byKey(const Key('edit_reader_save_button')));
      await tester.pumpAndSettle();

      expect(captured!.name, 'Meenakshi');
      expect(captured!.category.id, 'B');
      expect(captured!.isSponsorAssignment, isFalse);
      expect(captured!.swappedWaitlistEntryId, 'wl-1');
    });

    testWidgets('saved reader autocomplete works on slow multi-frame click in QuickAssignDialog and stays hidden initially in EditAssignedReaderDialog', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final savedReaders = [
        SavedReader(
          name: 'Meera',
          categoryId: 'B',
          updatedAt: DateTime(2026, 12, 11, 8, 0),
        ),
      ];
      final currentReader = Reader(
        id: 'r-meera',
        name: 'Meera',
        categoryId: 'B',
        punchInTime: DateTime(2026, 12, 11, 8, 0),
        startLine: 1,
        endLine: entry.slokaCount,
        startParagraph: 1,
        endParagraph: 1,
        startChapter: entry.adhyayamNumber,
        endChapter: entry.adhyayamNumber,
        bookId: 'bhagavatam',
        dayNumber: 1,
        adhyayamId: entry.id,
        skandhamName: entry.skandhamName,
        adhyayamNumber: entry.adhyayamNumber,
        slokaCount: entry.slokaCount,
      );

      QuickAssignResult? quickResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  ElevatedButton(
                    onPressed: () async {
                      quickResult = await showQuickAssignDialog(
                        context,
                        entry: entry,
                        categories: categories,
                        derivedCategory: categories.first,
                        savedReaders: savedReaders,
                      );
                    },
                    child: const Text('Quick'),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      await showEditAssignedReaderDialog(
                        context,
                        entry: entry,
                        currentReader: currentReader,
                        categories: categories,
                        savedReaders: savedReaders,
                      );
                    },
                    child: const Text('Edit'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // 1. EditAssignedReaderDialog with pre-filled name does NOT pop open suggestions on open
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('saved_reader_suggestions')), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // 2. QuickAssignDialog shows suggestions on typing and real slow click populates name + category
      await tester.tap(find.text('Quick'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('quick_assign_name_field')),
        'Me',
      );
      await tester.pumpAndSettle();

      final option = find.byKey(const ValueKey('saved_reader_option_meera'));
      expect(option, findsOneWidget);
      final gesture = await tester.startGesture(tester.getCenter(option));
      await tester.pump(const Duration(milliseconds: 80));
      expect(option, findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();

      final nameField = tester.widget<TextField>(
        find.byKey(const Key('quick_assign_name_field')),
      );
      expect(nameField.controller?.text, 'Meera');
      expect(find.byKey(const Key('saved_reader_suggestions')), findsNothing);

      await tester.tap(find.byKey(const Key('quick_assign_confirm_button')));
      await tester.pumpAndSettle();
      expect(quickResult?.name, 'Meera');
      expect(quickResult?.category.id, 'B');
      expect(tester.takeException(), isNull);
    });
  });
}

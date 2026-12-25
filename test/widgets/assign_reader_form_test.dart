import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_app/models/bhagavatam_schedule.dart';
import 'package:reader_app/models/reader_category.dart';
import 'package:reader_app/models/saved_reader.dart';
import 'package:reader_app/widgets/assign_reader_form.dart';

void main() {
  final categories = ReaderCategory.getDefaultCategories();
  final day1Entries = BhagavatamSchedule.getDaySchedule(1).adhyayams;

  Future<void> pumpForm(
    WidgetTester tester, {
    required List<AdhyayamEntry> unassigned,
    List<ReaderCategory>? customCategories,
    int currentDay = 1,
    int totalDays = 7,
    Future<String?> Function(String, ReaderCategory, AdhyayamEntry)? onSubmit,
    Future<String?> Function(String, String?)? onSubmitWaitlist,
    bool initialWaitlistMode = false,
    List<SavedReader> savedReaders = const [],
    ValueChanged<String?>? onSelectedAdhyayamChanged,
    VoidCallback? onGoToNextDay,
    TargetPlatform? platform,
  }) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: platform),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: AssignReaderForm(
              categories: customCategories ?? categories,
              unassigned: unassigned,
              currentDay: currentDay,
              totalDays: totalDays,
              onSubmit: onSubmit ?? (_, _, _) async => null,
              onSubmitWaitlist: onSubmitWaitlist,
              initialWaitlistMode: initialWaitlistMode,
              savedReaders: savedReaders,
              onSelectedAdhyayamChanged: onSelectedAdhyayamChanged,
              onGoToNextDay: onGoToNextDay,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('AssignReaderForm Widget Tests', () {
    testWidgets('auto-suggests first matching Adhyayam and supports manual override and reset', (tester) async {
      final notifiedIds = <String?>[];
      await pumpForm(
        tester,
        unassigned: day1Entries.take(10).toList(),
        onSelectedAdhyayamChanged: notifiedIds.add,
      );

      // Select Category A (50+) -> s1_ch7 (58 lines)
      await tester.tap(find.byKey(const Key('category_chip_A')));
      await tester.pumpAndSettle();

      expect(notifiedIds.last, 's1_ch7');
      expect(find.text('Adhyayam (auto-suggested)'), findsOneWidget);
      expect(find.text('Auto-suggested first available match'), findsOneWidget);

      // Manually override dropdown to Skandham I • Adhyayam 1 (s1_ch1)
      await tester.tap(find.byKey(const Key('adhyayam_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skandham I • Adhyayam 1').last);
      await tester.pumpAndSettle();

      expect(notifiedIds.last, 's1_ch1');
      expect(find.text('Adhyayam (manual override)'), findsOneWidget);
      final resetBtn = find.textContaining('Reset to Auto-Suggested');
      expect(resetBtn, findsOneWidget);

      // Tap reset -> restores s1_ch7 and clears manual override
      await tester.tap(resetBtn);
      await tester.pumpAndSettle();
      expect(notifiedIds.last, 's1_ch7');
      expect(find.text('Adhyayam (auto-suggested)'), findsOneWidget);
      expect(find.textContaining('Reset to Auto-Suggested'), findsNothing);
    });

    testWidgets('shows fallback notice when chosen category has no exact matches remaining', (tester) async {
      // Only Category D (<30 lines) entries available
      final onlyShort = day1Entries.where((e) => e.slokaCount < 30).take(3).toList();
      await pumpForm(tester, unassigned: onlyShort);

      await tester.tap(find.byKey(const Key('category_chip_A')));
      await tester.pumpAndSettle();

      expect(find.textContaining('No Category A'), findsOneWidget);
      expect(find.text('Auto-suggested first available match'), findsNothing);
    });

    testWidgets('validates name/category, clears error on typing, and displays inline onSubmit errors', (tester) async {
      var submitAttempts = 0;
      await pumpForm(
        tester,
        unassigned: day1Entries.take(10).toList(),
        onSubmit: (_, _, _) async {
          submitAttempts++;
          return 'This Adhyayam is already assigned.';
        },
      );

      // Empty name validation
      await tester.tap(find.byKey(const Key('assign_reader_button')));
      await tester.pumpAndSettle();
      expect(find.text('Please enter reader name'), findsOneWidget);
      expect(submitAttempts, 0);

      // Typing clears validation error
      await tester.enterText(find.byKey(const Key('assign_reader_name_field')), 'Radha');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('assign_reader_error')), findsNothing);

      // Missing category validation
      await tester.tap(find.byKey(const Key('assign_reader_button')));
      await tester.pumpAndSettle();
      expect(find.text('Please select a category'), findsOneWidget);

      // Pick category & submit -> inline error returned by parent stays visible and preserves input
      await tester.tap(find.byKey(const Key('category_chip_A')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('assign_reader_button')));
      await tester.pumpAndSettle();

      expect(submitAttempts, 1);
      expect(find.text('This Adhyayam is already assigned.'), findsOneWidget);
      final field = tester.widget<TextField>(find.byKey(const Key('assign_reader_name_field')));
      expect(field.controller?.text, 'Radha');
    });

    testWidgets('didUpdateWidget clears stale manual override and removed category cleanly', (tester) async {
      final notifiedIds = <String?>[];
      final initialEntries = day1Entries.take(10).toList(); // includes s1_ch7 (58) and s1_ch8 (52)
      final s1ch7 = initialEntries.firstWhere((e) => e.id == 's1_ch7');
      final s1ch8 = initialEntries.firstWhere((e) => e.id == 's1_ch8');

      final unassignedNotifier = ValueNotifier<List<AdhyayamEntry>>(initialEntries);
      final categoriesNotifier = ValueNotifier<List<ReaderCategory>>(categories);
      addTearDown(unassignedNotifier.dispose);
      addTearDown(categoriesNotifier.dispose);

      tester.view.physicalSize = const Size(420, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ValueListenableBuilder<List<ReaderCategory>>(
                valueListenable: categoriesNotifier,
                builder: (_, cats, _) => ValueListenableBuilder<List<AdhyayamEntry>>(
                  valueListenable: unassignedNotifier,
                  builder: (_, open, _) => AssignReaderForm(
                    categories: cats,
                    unassigned: open,
                    currentDay: 1,
                    totalDays: 7,
                    onSubmit: (_, _, _) async => null,
                    onSelectedAdhyayamChanged: notifiedIds.add,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pick A -> auto-suggests s1_ch7, then manually override to s1_ch8
      await tester.tap(find.byKey(const Key('category_chip_A')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('adhyayam_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(s1ch8.fullTitle).last);
      await tester.pumpAndSettle();
      expect(find.text('Adhyayam (manual override)'), findsOneWidget);

      // Remove s1_ch7 from unassigned -> s1_ch8 becomes the new auto-suggestion,
      // so stale manual override flag must clear!
      unassignedNotifier.value =
          initialEntries.where((e) => e.id != s1ch7.id).toList();
      await tester.pumpAndSettle();
      expect(find.text('Adhyayam (auto-suggested)'), findsOneWidget);

      // Remove Category A from categories -> selection clears and parent is notified with null
      categoriesNotifier.value = categories.where((c) => c.id != 'A').toList();
      await tester.pumpAndSettle();
      expect(notifiedIds.last, isNull);
    });

    testWidgets('shows completion state when unassigned is empty and triggers onGoToNextDay', (tester) async {
      var movedNext = false;
      await pumpForm(
        tester,
        unassigned: const [],
        currentDay: 1,
        totalDays: 7,
        onGoToNextDay: () => movedNext = true,
      );

      expect(find.text('All Adhyayams for Day 1 have been assigned!'), findsOneWidget);
      final nextBtn = find.text('Go to Day 2');
      expect(nextBtn, findsOneWidget);
      await tester.tap(nextBtn);
      await tester.pumpAndSettle();
      expect(movedNext, isTrue);

      // On the final day, the Go to Day button is not shown
      await pumpForm(
        tester,
        unassigned: const [],
        currentDay: 7,
        totalDays: 7,
        onGoToNextDay: () {},
      );
      expect(find.textContaining('Go to Day'), findsNothing);
    });

    testWidgets('Waitlist category chip hides Adhyayam dropdown, submits to waitlist, and works when 0 open Adhyayams remain', (tester) async {
      final submitted = <({String name, String? pref})>[];
      await pumpForm(
        tester,
        unassigned: day1Entries.take(5).toList(),
        onSubmitWaitlist: (name, pref) async {
          submitted.add((name: name, pref: pref));
          return null;
        },
      );

      // Select Waitlist chip -> hides dropdown, shows info box and "Add to Waitlist"
      await tester.tap(find.byKey(const Key('category_chip_WAITLIST')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('adhyayam_dropdown')), findsNothing);
      expect(find.byKey(const Key('assign_waitlist_info_box')), findsOneWidget);
      expect(find.text('Add to Waitlist'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('assign_reader_name_field')),
        'Extra Devotee',
      );
      final prefB = find.byKey(const Key('assign_waitlist_pref_B'));
      await tester.ensureVisible(prefB);
      await tester.pumpAndSettle();
      await tester.tap(prefB);
      await tester.pumpAndSettle();
      final submitBtn = find.byKey(const Key('assign_reader_button'));
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(submitted.length, 1);
      expect(submitted.first.name, 'Extra Devotee');
      expect(submitted.first.pref, 'B');

      // When 0 Adhyayams remain and onSubmitWaitlist is provided, shows both completion banner AND waitlist form
      await pumpForm(
        tester,
        unassigned: const [],
        onSubmitWaitlist: (name, pref) async {
          submitted.add((name: name, pref: pref));
          return null;
        },
      );
      expect(
        find.text('All Adhyayams for Day 1 have been assigned!'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('category_chip_WAITLIST')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('assign_reader_name_field')),
        'Overflow Reader',
      );
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(submitted.length, 2);
      expect(submitted.last.name, 'Overflow Reader');
      expect(submitted.last.pref, isNull);
    });

    testWidgets('typing letters suggests saved readers and tapping fills name, category, and auto-suggested Adhyayam', (tester) async {
      final notifiedIds = <String?>[];
      await pumpForm(
        tester,
        unassigned: day1Entries.take(10).toList(),
        savedReaders: [
          SavedReader(
            name: 'Raghavan',
            categoryId: 'B',
            updatedAt: DateTime(2026, 12, 11, 9, 0),
          ),
          SavedReader(
            name: 'Meera',
            categoryId: 'A',
            updatedAt: DateTime(2026, 12, 11, 9, 5),
          ),
        ],
        onSelectedAdhyayamChanged: notifiedIds.add,
      );

      final nameField = find.byKey(const Key('assign_reader_name_field'));
      await tester.tap(nameField);
      await tester.enterText(nameField, 'Rag');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('saved_reader_suggestions')), findsOneWidget);
      final ragOption = find.byKey(const ValueKey('saved_reader_option_raghavan'));
      expect(ragOption, findsOneWidget);

      // Simulate a real multi-frame human mouse click (PointerDown -> 80ms frame -> PointerUp)
      // to verify TextFieldTapRegion prevents premature unfocus before onTap fires.
      final gesture = await tester.startGesture(tester.getCenter(ragOption));
      await tester.pump(const Duration(milliseconds: 80));
      expect(ragOption, findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();

      // Name field populated, suggestions close, Category B selected, and s1_ch3 auto-suggested
      final field = tester.widget<TextField>(nameField);
      expect(field.controller?.text, 'Raghavan');
      expect(find.byKey(const Key('saved_reader_suggestions')), findsNothing);
      final chipB = tester.widget<ChoiceChip>(find.byKey(const Key('category_chip_B')));
      expect(chipB.selected, isTrue);
      expect(notifiedIds.last, 's1_ch3');
      expect(tester.takeException(), isNull);
    });

    testWidgets('typing full exact short name ("das") keeps suggestion visible until clicked and auto-selects saved category', (tester) async {
      final notifiedIds = <String?>[];
      await pumpForm(
        tester,
        unassigned: day1Entries.take(10).toList(),
        savedReaders: [
          SavedReader(
            name: 'das',
            categoryId: 'C',
            updatedAt: DateTime(2026, 12, 11, 9, 0),
          ),
        ],
        onSelectedAdhyayamChanged: notifiedIds.add,
      );

      final nameField = find.byKey(const Key('assign_reader_name_field'));
      await tester.tap(nameField);
      await tester.enterText(nameField, 'das');
      await tester.pumpAndSettle();

      // Exact short name match MUST remain visible so the admin can click it to apply Category C
      expect(find.byKey(const Key('saved_reader_suggestions')), findsOneWidget);
      final dasOption = find.byKey(const ValueKey('saved_reader_option_das'));
      expect(dasOption, findsOneWidget);

      await tester.tap(dasOption);
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(nameField);
      expect(field.controller?.text, 'das');
      expect(find.byKey(const Key('saved_reader_suggestions')), findsNothing);
      final chipC = tester.widget<ChoiceChip>(find.byKey(const Key('category_chip_C')));
      expect(chipC.selected, isTrue);
      expect(notifiedIds.last, 's1_ch2'); // 34 slokas (first Category C match)
      expect(tester.takeException(), isNull);
    });

    testWidgets('Linux desktop mouse click selects saved reader even if focus is lost mid-click, and outside tap dismisses suggestions', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final notifiedIds = <String?>[];
        await pumpForm(
          tester,
          platform: TargetPlatform.linux,
          unassigned: day1Entries.take(10).toList(),
          savedReaders: [
            SavedReader(
              name: 'das',
              categoryId: 'D',
              updatedAt: DateTime(2026, 12, 11, 9, 0),
            ),
          ],
          onSelectedAdhyayamChanged: notifiedIds.add,
        );

        final nameField = find.byKey(const Key('assign_reader_name_field'));
        await tester.tap(nameField);
        await tester.enterText(nameField, 'da');
        await tester.pumpAndSettle();

        // Tapping outside (Category A chip) dismisses suggestions cleanly
        expect(find.byKey(const Key('saved_reader_suggestions')), findsOneWidget);
        await tester.tap(find.byKey(const Key('category_chip_A')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('saved_reader_suggestions')), findsNothing);

        // Re-focus and type 'da' -> simulate touch tap where FocusNode loses focus mid-click
        await tester.tap(nameField);
        await tester.enterText(nameField, 'da');
        await tester.pumpAndSettle();
        final dasOption = find.byKey(const ValueKey('saved_reader_option_das'));
        expect(dasOption, findsOneWidget);

        final touchGesture = await tester.startGesture(tester.getCenter(dasOption));
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump(const Duration(milliseconds: 80));
        // Pill must remain mounted despite mid-click focus loss
        expect(dasOption, findsOneWidget);
        await touchGesture.up();
        await tester.pumpAndSettle();

        expect(tester.widget<TextField>(nameField).controller?.text, 'das');
        expect(
          tester.widget<ChoiceChip>(find.byKey(const Key('category_chip_D'))).selected,
          isTrue,
        );
        expect(notifiedIds.last, 's1_ch1'); // 23 slokas (first Category D match)

        // Now test primary mouse click on Linux desktop (PointerDeviceKind.mouse)
        await tester.tap(nameField);
        await tester.enterText(nameField, 'd');
        await tester.pumpAndSettle();
        expect(dasOption, findsOneWidget);

        final mouseGesture = await tester.startGesture(
          tester.getCenter(dasOption),
          kind: PointerDeviceKind.mouse,
          buttons: kPrimaryMouseButton,
        );
        await tester.pump(const Duration(milliseconds: 50));
        await mouseGesture.up();
        await tester.pumpAndSettle();

        expect(tester.widget<TextField>(nameField).controller?.text, 'das');
        expect(find.byKey(const Key('saved_reader_suggestions')), findsNothing);
        expect(
          tester.widget<ChoiceChip>(find.byKey(const Key('category_chip_D'))).selected,
          isTrue,
        );
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  });
}

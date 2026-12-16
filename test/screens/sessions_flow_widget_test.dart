import 'dart:convert';
import 'dart:typed_data';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reader_app/core/constants/app_constants.dart';
import 'package:reader_app/models/bhagavatam_schedule.dart';
import 'package:reader_app/models/book.dart';
import 'package:reader_app/models/day_status.dart';
import 'package:reader_app/models/reader.dart';
import 'package:reader_app/models/reader_category.dart';
import 'package:reader_app/models/reading_session.dart';
import 'package:reader_app/models/user_profile.dart';
import 'package:reader_app/screens/create_session_screen.dart';
import 'package:reader_app/screens/day_planning_screen.dart';
import 'package:reader_app/screens/profile_screen.dart';
import 'package:reader_app/screens/reader_assignment_screen.dart';
import 'package:reader_app/screens/sessions_screen.dart';
import 'package:reader_app/services/csv_export_service.dart';
import 'package:reader_app/services/data_service.dart';
import 'package:reader_app/widgets/assign_reader_form.dart';

void main() {
  late DataService dataService;
  late UserProfile demoUser;
  late Book bhagavatam;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dataService = DataService();
    demoUser = UserProfile(
      email: 'demo@example.com',
      name: 'Demo User',
      passwordHash: 'demo-hash',
      createdAt: DateTime(2026, 12, 1),
    );
    bhagavatam = Book.availableBooks.firstWhere((b) => b.id == 'bhagavatam');
  });

  group('Sessions & Reader Assignment Flow Widget Tests', () {
    testWidgets(
      'SessionsScreen shows session on exact calendar dates (no Dec 10 shift) and allows planning Upcoming sessions',
      (tester) async {
        await dataService.setDemoUser(demoUser);

        final today = DateTime.now();
        final start = DateTime(today.year, today.month, today.day + 1);

        // Keep test inside current month when possible by shifting back if near month-end
        final safeStart = start.month == today.month
            ? start
            : DateTime(today.year, today.month, 11);
        final safeEnd = DateTime(safeStart.year, safeStart.month, safeStart.day + 6);

        final session = ReadingSession(
          id: 'upcoming-1',
          name: 'Upcoming Bhagavatam',
          bookId: bhagavatam.id,
          startDate: safeStart,
          endDate: safeEnd,
          userProfileId: demoUser.id,
          readerIds: const [],
          colorCode: AppConstants.sessionColors[0],
        );
        await dataService.saveReadingSession(session);

        await tester.pumpWidget(
          MaterialApp(
            home: SessionsScreen(
              userProfile: demoUser,
              selectedBook: bhagavatam,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Day before startDate should NOT show the session when tapped
        final dayBefore = DateTime(safeStart.year, safeStart.month, safeStart.day - 1);
        if (dayBefore.month == today.month && dayBefore.day != safeStart.day) {
          await tester.tap(find.text('${dayBefore.day}').first);
          await tester.pumpAndSettle();
          expect(find.text('Upcoming Bhagavatam'), findsNothing);
        }

        // Open all-month view or tap session card directly
        if (find.text('Show All Month').evaluate().isNotEmpty) {
          await tester.ensureVisible(find.text('Show All Month'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Show All Month'));
          await tester.pumpAndSettle();
        }

        await tester.ensureVisible(find.text('Upcoming Bhagavatam'));
        await tester.pumpAndSettle();
        expect(find.text('Upcoming Bhagavatam'), findsOneWidget);

        // Tap the session card to open details modal
        await tester.tap(find.text('Upcoming Bhagavatam'));
        await tester.pumpAndSettle();

        // Upcoming session must allow opening Day Planning (not locked as "Session Not Active")
        expect(find.text('Session Not Active'), findsNothing);
        final planButton = find.textContaining('Assign Readers');
        expect(planButton, findsOneWidget);

        await tester.ensureVisible(planButton);
        await tester.pumpAndSettle();
        await tester.tap(planButton);
        await tester.pumpAndSettle();

        expect(find.byType(DayPlanningScreen), findsOneWidget);
      },
    );

    testWidgets(
      'SessionsScreen opens Completed sessions in read-only DayPlanningScreen and fits 360x640 without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await dataService.setDemoUser(demoUser);
        final today = DateTime.now();
        final completedEnd = DateTime(today.year, today.month, today.day - 1);
        final completedStart = DateTime(completedEnd.year, completedEnd.month, completedEnd.day - 6);

        // Ensure it falls in current month for immediate list display
        final safeStart = completedEnd.month == today.month
            ? completedStart
            : DateTime(today.year, today.month, 1);
        final safeEnd = DateTime(safeStart.year, safeStart.month, safeStart.day + 6);
        // Only assert completed flow if safeEnd is strictly in the past
        if (safeEnd.isBefore(DateTime(today.year, today.month, today.day))) {
          final session = ReadingSession(
            id: 'completed-1',
            name: 'Completed Bhagavatam',
            bookId: bhagavatam.id,
            startDate: safeStart,
            endDate: safeEnd,
            userProfileId: demoUser.id,
            readerIds: const [],
            colorCode: AppConstants.sessionColors[1],
          );
          await dataService.saveReadingSession(session);

          await tester.pumpWidget(
            MaterialApp(
              home: SessionsScreen(
                userProfile: demoUser,
                selectedBook: bhagavatam,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          await tester.ensureVisible(find.text('Completed Bhagavatam'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Completed Bhagavatam'));
          await tester.pumpAndSettle();

          final viewButton = find.text('View Session (Completed)');
          expect(viewButton, findsOneWidget);
          await tester.ensureVisible(viewButton);
          await tester.pumpAndSettle();
          await tester.tap(viewButton);
          await tester.pumpAndSettle();

          expect(find.byType(DayPlanningScreen), findsOneWidget);
          expect(find.textContaining('read-only'), findsOneWidget);
        }
      },
    );

    testWidgets('CreateSessionScreen renders without overflow on 360x640 viewport', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: CreateSessionScreen(
            userProfile: demoUser,
            selectedBook: bhagavatam,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CreateSessionScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    Future<ReadingSession> seedSaptahamSession(String id) async {
      await dataService.setDemoUser(demoUser);
      final session = ReadingSession(
        id: id,
        name: 'Saptaham Session',
        bookId: bhagavatam.id,
        startDate: DateTime(2026, 12, 11),
        endDate: DateTime(2026, 12, 17),
        userProfileId: demoUser.id,
        readerIds: const [],
        colorCode: AppConstants.sessionColors[0],
      );
      await dataService.saveReadingSession(session);
      return session;
    }

    testWidgets(
      'mobile: Add Reader sheet auto-suggests by capacity, row tap quick-assigns, filters and delete work',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = await seedSaptahamSession('saptaham-mobile-1');

        await tester.pumpWidget(
          MaterialApp(
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: demoUser,
              session: session,
              selectedDay: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Mobile shows the top bordered Add Reader button (no floating FAB) and no inline form
        expect(find.byKey(const Key('top_add_reader_button')), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byType(AssignReaderForm), findsNothing);

        // 1. Add Reader sheet: Category A (50+) auto-suggests Skandham I, Adhyayam 7 (58 lines)
        await tester.tap(find.byKey(const Key('top_add_reader_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('assign_reader_name_field')),
          'Reader One',
        );
        final chipA = find.byKey(const Key('category_chip_A'));
        await tester.ensureVisible(chipA);
        await tester.pumpAndSettle();
        await tester.tap(chipA);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Skandham I • Adhyayam 7 — 58 slokas'),
          findsOneWidget,
        );

        final assignButton = find.byKey(const Key('assign_reader_button'));
        await tester.ensureVisible(assignButton);
        await tester.pumpAndSettle();
        await tester.tap(assignButton);
        await tester.pumpAndSettle();

        // Sheet closed; list shows the assigned reader
        expect(find.byType(AssignReaderForm), findsNothing);
        await tester.scrollUntilVisible(
          find.text('Reader One (A)'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Reader One (A)'), findsOneWidget);

        // 2. Tap an open row -> quick dialog with derived category D (23 lines)
        // Scroll back to top so row 1 is cleanly below the pinned summary bar
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, 2000),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Skandham I • Adhyayam 1'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Skandham I • Adhyayam 1'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('quick_assign_name_field')), findsOneWidget);
        final chipD = tester.widget<ChoiceChip>(
          find.byKey(const Key('quick_category_chip_D')),
        );
        expect(chipD.selected, isTrue);

        await tester.enterText(
          find.byKey(const Key('quick_assign_name_field')),
          'Reader Two',
        );
        await tester.tap(find.byKey(const Key('quick_assign_confirm_button')));
        await tester.pumpAndSettle();

        var stored = await dataService.loadSessionReaders(session.id);
        expect(stored.length, 2);
        expect(stored[0].adhyayamId, 's1_ch7');
        expect(stored[0].slokaCount, 58);
        expect(stored[0].categoryId, 'A');
        expect(stored[1].adhyayamId, 's1_ch1');
        expect(stored[1].slokaCount, 23);
        expect(stored[1].categoryId, 'D');

        // 3. Filters — scroll so the filter chip row sits cleanly below the pinned bar
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, 3000),
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -580),
        );
        await tester.pumpAndSettle();
        expect(find.text('Assigned (2)'), findsOneWidget);
        expect(find.text('Open (49)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('filter_open')));
        await tester.pumpAndSettle();
        expect(find.text('Reader One (A)'), findsNothing);
        expect(find.text('Reader Two (D)'), findsNothing);

        await tester.tap(find.byKey(const Key('filter_assigned')));
        await tester.pumpAndSettle();
        expect(find.text('Reader Two (D)'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Reader One (A)'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Reader One (A)'), findsOneWidget);

        // 4. Delete s1_ch1 (Reader Two) and verify s1_ch7 (Reader One) is untouched
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('adhyayam_tile_s1_ch1')),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        final deleteCh1 = find.descendant(
          of: find.byKey(const ValueKey('adhyayam_tile_s1_ch1')),
          matching: find.byTooltip('Delete reader'),
        );
        await tester.pumpAndSettle();
        await tester.tap(deleteCh1);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        stored = await dataService.loadSessionReaders(session.id);
        expect(stored.length, 1);
        expect(stored.first.adhyayamId, 's1_ch7');
        expect(find.text('Assigned (1)'), findsOneWidget);
        expect(find.text('Open (50)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'desktop: two-pane layout shows inline Assign form and Day Schedule without FAB',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = await seedSaptahamSession('saptaham-desktop-1');

        await tester.pumpWidget(
          MaterialApp(
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: demoUser,
              session: session,
              selectedDay: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('top_add_reader_button')), findsNothing);
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byType(AssignReaderForm), findsOneWidget);
        expect(find.text('Skandham I • Adhyayam 1'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('assign_reader_name_field')),
          'Desktop Reader',
        );
        final chipC = find.byKey(const Key('category_chip_C'));
        await tester.ensureVisible(chipC);
        await tester.pumpAndSettle();
        await tester.tap(chipC);
        await tester.pumpAndSettle();

        final assignButton = find.byKey(const Key('assign_reader_button'));
        await tester.ensureVisible(assignButton);
        await tester.pumpAndSettle();
        await tester.tap(assignButton);
        await tester.pumpAndSettle();

        final stored = await dataService.loadSessionReaders(session.id);
        expect(stored.length, 1);
        expect(stored.first.adhyayamId, 's1_ch2'); // first 30-39 line Adhyayam (34)
        expect(stored.first.categoryId, 'C');
        expect(find.text('Desktop Reader (C)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'read-only mode hides FAB and assign form and ignores row taps',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = await seedSaptahamSession('saptaham-readonly-1');

        await tester.pumpWidget(
          MaterialApp(
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: demoUser,
              session: session,
              selectedDay: 1,
              isReadOnly: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('top_add_reader_button')), findsNothing);
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byType(AssignReaderForm), findsNothing);

        await tester.scrollUntilVisible(
          find.text('Skandham I • Adhyayam 1'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Skandham I • Adhyayam 1'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('quick_assign_name_field')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CreateSessionScreen toggles Include Mahatmyam and adds separate Mahatmyam Eve day',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: CreateSessionScreen(
              userProfile: demoUser,
              selectedBook: bhagavatam,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Include Mahatmyam'), findsOneWidget);
        expect(find.textContaining('51 Adhyayams • 2110 slokas'), findsOneWidget);

        final toggle = find.byKey(const Key('include_mahatmyam_switch'));
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(find.text('6 Adhyayams • 504 slokas'), findsOneWidget);
        expect(find.textContaining('341 Adhyayams'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('ProfileScreen renders expanded book settings without overflow on 360x640', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(
            userProfile: demoUser,
            selectedBookId: bhagavatam.id,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.byKey(const Key('activation_status_badge')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'DayPlanningScreen and ReaderAssignmentScreen export day-wise and full-session CSVs (including read-only mode)',
      (tester) async {
        await dataService.setDemoUser(demoUser);
        final session = ReadingSession(
          id: 'export-session-1',
          name: 'Export Saptaham',
          bookId: bhagavatam.id,
          startDate: DateTime(2026, 12, 11),
          endDate: DateTime(2026, 12, 17),
          userProfileId: demoUser.id,
          readerIds: const ['exp-r1'],
          colorCode: AppConstants.sessionColors[0],
        );
        await dataService.saveReadingSession(session);
        await dataService.saveSessionReaders(session.id, [
          Reader(
            id: 'exp-r1',
            name: 'Meera',
            categoryId: 'A',
            punchInTime: DateTime(2026, 12, 11, 9, 15),
            startLine: 1,
            endLine: 58,
            startParagraph: 1,
            endParagraph: 1,
            startChapter: 7,
            endChapter: 7,
            bookId: bhagavatam.id,
            dayNumber: 1,
            sessionId: session.id,
            adhyayamId: 's1_ch7',
            skandhamName: 'Skandham I',
            adhyayamNumber: 7,
            slokaCount: 58,
          ),
        ]);

        final exports = <({String fileName, String csv})>[];
        final mockExportService = CsvExportService(
          fileSaver: ({
            required String fileName,
            required Uint8List bytes,
            String? dialogTitle,
          }) async {
            exports.add((
              fileName: fileName,
              csv: utf8.decode(bytes.sublist(3)),
            ));
            return Uri.file('/tmp/$fileName');
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            home: DayPlanningScreen(
              session: session,
              book: bhagavatam,
              userProfile: demoUser,
              csvExportService: mockExportService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Export All 7 Days CSV from DayPlanningScreen AppBar
        await tester.tap(find.byKey(const Key('export_all_days_csv_button')));
        await tester.pumpAndSettle();
        expect(find.text('All 7 days CSV exported'), findsOneWidget);
        expect(exports.last.fileName, 'export_saptaham_all_days.csv');
        expect(exports.last.csv.split('\r\n').length, 336);
        expect(exports.last.csv, contains(',Assigned,Meera,A,'));

        // 2. Export Day 1 CSV directly from Day 1 card
        await tester.tap(find.byKey(const Key('export_day_1_csv_button')));
        await tester.pumpAndSettle();
        expect(find.text('Day 1 CSV exported'), findsOneWidget);
        expect(exports.last.fileName, 'export_saptaham_day_1_2026-12-11.csv');
        expect(exports.last.csv.split('\r\n').length, 52);

        // 3. Export Day 1 CSV from ReaderAssignmentScreen in read-only mode
        await tester.pumpWidget(
          MaterialApp(
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: demoUser,
              session: session,
              selectedDay: 1,
              isReadOnly: true,
              csvExportService: mockExportService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('export_day_csv_button')));
        await tester.pumpAndSettle();
        expect(find.text('Day 1 CSV exported'), findsOneWidget);
        expect(exports.length, 3);
        expect(exports.last.csv, contains(',Assigned,Meera,A,'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'advancing via Go to Day 2 enforces read-only when Day 2 is already marked Done',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = await seedSaptahamSession('saptaham-day2-done');
        // Pre-assign all 51 Day 1 Adhyayams so Day 1 shows completion banner with "Go to Day 2"
        final day1Entries = BhagavatamSchedule.getDaySchedule(1).adhyayams;
        final day1Readers = [
          for (var i = 0; i < day1Entries.length; i++)
            Reader(
              id: 'd1-r$i',
              name: 'Reader $i',
              categoryId: 'A',
              punchInTime: DateTime(2026, 12, 11, 8, 0),
              startLine: 1,
              endLine: day1Entries[i].slokaCount,
              startParagraph: 1,
              endParagraph: 1,
              startChapter: day1Entries[i].adhyayamNumber,
              endChapter: day1Entries[i].adhyayamNumber,
              bookId: bhagavatam.id,
              dayNumber: 1,
              sessionId: session.id,
              adhyayamId: day1Entries[i].id,
              skandhamName: day1Entries[i].skandhamName,
              adhyayamNumber: day1Entries[i].adhyayamNumber,
              slokaCount: day1Entries[i].slokaCount,
            ),
        ];
        await dataService.saveSessionReaders(session.id, day1Readers);
        await dataService.saveDayStatuses(session.id, [
          DayStatus(dayNumber: 1, isDone: false, readersCount: day1Readers.length),
          DayStatus(dayNumber: 2, isDone: true, readersCount: 0),
          for (var d = 3; d <= 7; d++) DayStatus(dayNumber: d),
        ]);

        await tester.pumpWidget(
          MaterialApp(
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: demoUser,
              session: session,
              selectedDay: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final nextBtn = find.text('Go to Day 2');
        expect(nextBtn, findsOneWidget);
        await tester.ensureVisible(nextBtn);
        await tester.pumpAndSettle();
        await tester.tap(nextBtn);
        await tester.pumpAndSettle();

        // Day 2 is marked Done -> AssignReaderForm must be hidden and rows read-only
        expect(find.textContaining('Day 2'), findsWidgets);
        expect(find.byType(AssignReaderForm), findsNothing);
        expect(find.text('Open — tap to assign'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CreateSessionScreen edit mode locks book, guards Mahatmyam, and keeps categories read-only',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await dataService.setDemoUser(demoUser);
        final session = ReadingSession(
          id: 'edit-lock-sess',
          name: 'Mahatmyam Session',
          bookId: bhagavatam.id,
          startDate: DateTime(2026, 12, 11),
          endDate: DateTime(2026, 12, 17),
          userProfileId: demoUser.id,
          readerIds: const ['m1'],
          colorCode: AppConstants.sessionColors[0],
          includeMahatmyam: true,
        );
        await dataService.saveReadingSession(session);
        await dataService.saveSessionCategories(
          session.id,
          ReaderCategory.getDefaultCategories(),
        );
        await dataService.saveSessionReaders(session.id, [
          Reader(
            id: 'm1',
            name: 'Mahatmyam Reader',
            categoryId: 'A',
            punchInTime: DateTime(2026, 12, 11, 7, 0),
            startLine: 1,
            endLine: 80,
            startParagraph: 1,
            endParagraph: 1,
            startChapter: 1,
            endChapter: 1,
            bookId: bhagavatam.id,
            dayNumber: 1,
            sessionId: session.id,
            adhyayamId: 'mahatmyam_ch1',
            skandhamName: 'Mahatmyam',
            adhyayamNumber: 1,
            slokaCount: 80,
          ),
        ]);

        await tester.pumpWidget(
          MaterialApp(
            home: CreateSessionScreen(
              userProfile: demoUser,
              selectedBook: bhagavatam,
              editSession: session,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Book dropdown is disabled during edit
        final dropdown = tester.widget<DropdownButtonFormField<String>>(
          find.byType(DropdownButtonFormField<String>),
        );
        expect(dropdown.onChanged, isNull);

        // Categories are displayed read-only (no editable Min/Max Slokas inputs)
        expect(find.byKey(const Key('readonly_categories_summary')), findsOneWidget);
        expect(find.text('Min Slokas'), findsNothing);
        expect(find.text('Max Slokas'), findsNothing);
        expect(find.text('50+ slokas'), findsOneWidget);

        // Trying to disable Mahatmyam while Mahatmyam readers exist shows warning and keeps it enabled
        final mahatmyamSwitchFinder =
            find.byKey(const Key('include_mahatmyam_switch'));
        await tester.ensureVisible(mahatmyamSwitchFinder);
        await tester.pumpAndSettle();
        await tester.tap(mahatmyamSwitchFinder);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Cannot disable Mahatmyam'),
          findsOneWidget,
        );
        expect(
          tester.widget<SwitchListTile>(mahatmyamSwitchFinder).value,
          isTrue,
        );
      },
    );

    testWidgets(
      'ProfileScreen validates canonical sloka ranges (gap & overlap) and resets to defaults',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: ProfileScreen(
              userProfile: demoUser,
              selectedBookId: bhagavatam.id,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Min Slokas'), findsNWidgets(4));
        expect(find.text('Max Slokas'), findsNWidgets(4));

        // 1. Create a gap: change Category B max from 49 to 45 (gap 46-49 between B and A)
        final max49 = find.widgetWithText(TextField, '49');
        await tester.ensureVisible(max49);
        await tester.pumpAndSettle();
        await tester.enterText(max49, '45');
        await tester.pumpAndSettle();

        final saveBtn = find.text('Save Categories');
        await tester.ensureVisible(saveBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();
        expect(find.textContaining('Gap between'), findsOneWidget);

        // 2. Create an overlap: change Category B max from 45 to 60 (overlaps Category A min 50)
        final max45 = find.widgetWithText(TextField, '45');
        await tester.ensureVisible(max45);
        await tester.pumpAndSettle();
        await tester.enterText(max45, '60');
        await tester.pumpAndSettle();

        await tester.ensureVisible(saveBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();
        expect(find.textContaining('sloka ranges overlap'), findsOneWidget);

        // 3. Reset to defaults restores 49 and persists cleanly
        final resetBtn = find.text('Reset to Default Ranges');
        await tester.ensureVisible(resetBtn);
        await tester.pumpAndSettle();
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();

        expect(find.text('Category ranges reset to Saptaham defaults'), findsOneWidget);
        final saved = await dataService.loadCategories(bhagavatam.id);
        expect(saved.firstWhere((c) => c.id == 'B').maxLines, 49);
      },
    );

    testWidgets(
      'SessionsScreen auto-populates Start and End Date when a calendar date is tapped before New Session',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await dataService.setDemoUser(demoUser);
        final now = DateTime.now();
        final pickedDate = DateTime(now.year, now.month, 15);
        final expectedEnd = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day + bhagavatam.totalDays - 1,
        );
        final fmt = DateFormat('MMM dd, yyyy');

        await tester.pumpWidget(
          MaterialApp(
            home: SessionsScreen(
              userProfile: demoUser,
              selectedBook: bhagavatam,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap day 15 on the calendar, then tap New Session
        await tester.tap(find.text('15').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('New Session'));
        await tester.pumpAndSettle();

        expect(find.byType(CreateSessionScreen), findsOneWidget);
        expect(find.text(fmt.format(pickedDate)), findsOneWidget);
        expect(find.text(fmt.format(expectedEnd)), findsOneWidget);

        // Go back, clear date selection via Show All Month, and verify dates start blank
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show All Month'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('New Session'));
        await tester.pumpAndSettle();

        expect(find.text('Start Date'), findsOneWidget);
        expect(find.text('End Date'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Session snapshots Settings categories at creation time and ReaderAssignmentScreen hides Settings gear',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await dataService.setDemoUser(demoUser);

        // Configure custom Settings categories before creating Session 1
        final customSettings = ReaderCategory.getDefaultCategories().map((c) {
          if (c.id == 'A') {
            return c.copyWith(minLines: 60, clearMaxLines: true, lineCount: 60);
          }
          if (c.id == 'B') {
            return c.copyWith(minLines: 40, maxLines: 59, lineCount: 50);
          }
          return c;
        }).toList();
        await dataService.saveCategories(bhagavatam.id, customSettings);

        // Push CreateSessionScreen onto a Navigator (just like SessionsScreen does)
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CreateSessionScreen(
                        userProfile: demoUser,
                        selectedBook: bhagavatam,
                        initialStartDate: DateTime(2026, 12, 15),
                      ),
                    ),
                  ),
                  child: const Text('Launch Create'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Launch Create'));
        await tester.pumpAndSettle();

        expect(find.text('60+ slokas'), findsOneWidget);
        expect(find.text('40–59 slokas'), findsOneWidget);
        expect(find.text('Min Slokas'), findsNothing);

        await tester.enterText(
          find.byType(TextField).first,
          'Custom Snapshot Session',
        );
        final createBtn = find.widgetWithText(ElevatedButton, 'Create Session');
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -1500),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(createBtn);
        await tester.pumpAndSettle();
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        final sessions = await dataService.getAllReadingSessions();
        expect(sessions.length, 1);
        final session1 = sessions.first;

        // Change global Settings back to default (50+ slokas) AFTER Session 1 was created
        await dataService.saveCategories(
          bhagavatam.id,
          ReaderCategory.getDefaultCategories(),
        );

        // Open Session 1 in ReaderAssignmentScreen -> must still use 60+ slokas snapshot and hide Settings gear
        await tester.pumpWidget(
          MaterialApp(
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: demoUser,
              session: session1,
              selectedDay: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.settings), findsNothing);
        expect(find.textContaining('60+ slokas'), findsWidgets);
        expect(find.textContaining('40–59 slokas'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Clear All Readers removes session assignments cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = await seedSaptahamSession('saptaham-clear-all');
        await dataService.addReaderToSession(
          session,
          Reader(
            id: 'clr-1',
            name: 'Devotee One',
            categoryId: 'D',
            punchInTime: DateTime(2026, 12, 11, 8, 0),
            startLine: 1,
            endLine: 23,
            startParagraph: 1,
            endParagraph: 1,
            startChapter: 1,
            endChapter: 1,
            bookId: bhagavatam.id,
            dayNumber: 1,
            sessionId: session.id,
            adhyayamId: 's1_ch1',
            skandhamName: 'Skandham I',
            adhyayamNumber: 1,
            slokaCount: 23,
          ),
          totalDays: 7,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: demoUser,
              session: session,
              selectedDay: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Devotee One (D)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('day_more_menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear All Readers'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear All'));
        await tester.pumpAndSettle();

        expect(await dataService.loadSessionReaders(session.id), isEmpty);
        expect(find.text('Devotee One (D)'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Sponsor auto-assigns 45 Important Adhyayams, Important filter & Change Day Sponsor work, and Search finds readers across day and session',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await dataService.setDemoUser(demoUser);

        // Push CreateSessionScreen and create session with Sponsor Name + Mahatmyam Eve
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CreateSessionScreen(
                        userProfile: demoUser,
                        selectedBook: bhagavatam,
                        initialStartDate: DateTime(2026, 12, 12),
                      ),
                    ),
                  ),
                  child: const Text('Launch'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Launch'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextField).first,
          'Sponsor Saptaham',
        );
        final sponsorField = find.byKey(const Key('sponsor_name_field'));
        await tester.ensureVisible(sponsorField);
        await tester.pumpAndSettle();
        await tester.enterText(sponsorField, 'Sri Sharma Family');

        final mahToggle = find.byKey(const Key('include_mahatmyam_switch'));
        await tester.ensureVisible(mahToggle);
        await tester.pumpAndSettle();
        await tester.tap(mahToggle);
        await tester.pumpAndSettle();

        final createBtn = find.widgetWithText(ElevatedButton, 'Create Session');
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -1800),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(createBtn);
        await tester.pumpAndSettle();
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        final sessions = await dataService.getAllReadingSessions();
        expect(sessions.length, 1);
        final session = sessions.first;
        expect(session.hasSeparateMahatmyamDay, isTrue);

        // All 45 Important Adhyayams pre-assigned to Sri Sharma Family
        final seededReaders = await dataService.loadSessionReaders(session.id);
        expect(seededReaders.length, 45);
        expect(
          seededReaders.every(
            (r) => r.name == 'Sri Sharma Family' && r.isSponsorAssignment,
          ),
          isTrue,
        );

        // DayPlanningScreen shows Mahatmyam Eve card and Session-Wide Search finds Sponsor
        await tester.pumpWidget(
          MaterialApp(
            home: DayPlanningScreen(
              session: session,
              book: bhagavatam,
              userProfile: demoUser,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('day_card_0')), findsOneWidget);
        expect(find.text('Mahatmyam Eve'), findsOneWidget);

        await tester.tap(find.byKey(const Key('session_search_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('session_search_field')),
          'Sharma',
        );
        await tester.pumpAndSettle();
        expect(find.text('Assigned (45)'), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        // Open Day 1 -> ★ Important filter shows 4 Adhyayams, Change Day Sponsor renames Day 1
        await tester.tap(find.byKey(const ValueKey('day_card_1')));
        await tester.pumpAndSettle();

        final impChip = find.byKey(const Key('filter_important'));
        expect(impChip, findsOneWidget);
        await tester.tap(impChip);
        await tester.pumpAndSettle();
        expect(find.text('Kunthi Stuthi'), findsOneWidget);
        expect(find.text('Sri Sharma Family (A)'), findsWidgets);

        // Change Day 1 Sponsor via More menu
        await tester.tap(find.byKey(const Key('day_more_menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Change Day Sponsor'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('day_sponsor_name_field')),
          'Sri Menon Family',
        );
        await tester.tap(find.byKey(const Key('day_sponsor_save_button')));
        await tester.pumpAndSettle();
        expect(find.text('Sri Menon Family (A)'), findsWidgets);

        // Inline search narrows to Bheeshma Stuthi
        await tester.tap(find.byKey(const Key('day_search_toggle')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('day_search_field')),
          'Bheeshma',
        );
        await tester.pumpAndSettle();
        expect(find.text('Bheeshma Stuthi'), findsOneWidget);
        expect(find.text('Kunthi Stuthi'), findsNothing);
      },
    );

    testWidgets(
      'Waitlist flow: adding a waitlisted reader and 1-tap promotion when an assigned reader cancels',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = await seedSaptahamSession('saptaham-waitlist-flow');
        await dataService.addReaderToSession(
          session,
          Reader(
            id: 'wl-assigned-1',
            name: 'Backing Out Reader',
            categoryId: 'D',
            punchInTime: DateTime(2026, 12, 11, 8, 0),
            startLine: 1,
            endLine: 23,
            startParagraph: 1,
            endParagraph: 1,
            startChapter: 1,
            endChapter: 1,
            bookId: bhagavatam.id,
            dayNumber: 1,
            sessionId: session.id,
            adhyayamId: 's1_ch1',
            skandhamName: 'Skandham I',
            adhyayamNumber: 1,
            slokaCount: 23,
          ),
          totalDays: 7,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: demoUser,
              session: session,
              selectedDay: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Add reader to Waitlist directly via Waitlist category chip inside AssignReaderForm
        await tester.enterText(
          find.byKey(const Key('assign_reader_name_field')),
          'Queued Devotee',
        );
        final wlChip = find.byKey(const Key('category_chip_WAITLIST'));
        await tester.ensureVisible(wlChip);
        await tester.pumpAndSettle();
        await tester.tap(wlChip);
        await tester.pumpAndSettle();

        final submitWlBtn = find.byKey(const Key('assign_reader_button'));
        await tester.ensureVisible(submitWlBtn);
        await tester.pumpAndSettle();
        await tester.tap(submitWlBtn);
        await tester.pumpAndSettle();

        // Waitlist tab badge updates to Waitlist (1)
        expect(find.text('Waitlist (1)'), findsOneWidget);

        // Delete assigned reader on s1_ch1 -> 1-tap Promote from Waitlist dialog appears
        final deleteCh1 = find.descendant(
          of: find.byKey(const ValueKey('adhyayam_tile_s1_ch1')),
          matching: find.byTooltip('Delete reader'),
        );
        await tester.tap(deleteCh1);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        expect(find.text('Promote from Waitlist?'), findsOneWidget);
        await tester.tap(find.text('Queued Devotee'));
        await tester.pumpAndSettle();

        // Queued Devotee is now assigned to s1_ch1 and waitlist is empty!
        expect(find.text('Queued Devotee (D)'), findsOneWidget);
        expect(find.text('Waitlist (0)'), findsOneWidget);
        expect(await dataService.loadSessionWaitlist(session.id), isEmpty);
      },
    );

    testWidgets(
      'Direct Edit Assigned Reader updates reader in place and supports 1-tap Swap from Waitlist without deleting',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1280);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = await seedSaptahamSession('saptaham-direct-edit');
        await dataService.addReaderToSession(
          session,
          Reader(
            id: 'edit-r1',
            name: 'Old Reader',
            categoryId: 'D',
            punchInTime: DateTime(2026, 12, 11, 8, 0),
            startLine: 1,
            endLine: 23,
            startParagraph: 1,
            endParagraph: 1,
            startChapter: 1,
            endChapter: 1,
            bookId: bhagavatam.id,
            dayNumber: 1,
            sessionId: session.id,
            adhyayamId: 's1_ch1',
            skandhamName: 'Skandham I',
            adhyayamNumber: 1,
            slokaCount: 23,
          ),
          totalDays: 7,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: demoUser,
              session: session,
              selectedDay: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Android tablet portrait (800x1280) shows uncluttered single-column view with top Add Reader button
        expect(find.byKey(const Key('top_add_reader_button')), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsNothing);

        // 1. Add a waitlisted reader using the top Add Reader sheet -> Waitlist category chip
        await tester.tap(find.byKey(const Key('top_add_reader_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('assign_reader_name_field')),
          'Standby Devotee',
        );
        await tester.tap(find.byKey(const Key('category_chip_WAITLIST')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('assign_reader_button')));
        await tester.pumpAndSettle();
        expect(find.text('Waitlist (1)'), findsOneWidget);

        // 2. Direct Edit on s1_ch1 -> rename to "Renamed Reader" & category C
        final editCh1 = find.descendant(
          of: find.byKey(const ValueKey('adhyayam_tile_s1_ch1')),
          matching: find.byTooltip('Edit reader'),
        );
        await tester.ensureVisible(editCh1);
        await tester.pumpAndSettle();
        await tester.tap(editCh1);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('edit_reader_name_field')),
          'Renamed Reader',
        );
        await tester.tap(find.byKey(const Key('quick_category_chip_C')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('edit_reader_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Renamed Reader (C)'), findsOneWidget);
        expect(find.text('Old Reader (D)'), findsNothing);

        // 3. Direct Edit on s1_ch1 again -> 1-tap swap with Standby Devotee from Waitlist
        await tester.tap(editCh1);
        await tester.pumpAndSettle();
        final swapChip = find.text('Standby Devotee');
        await tester.ensureVisible(swapChip);
        await tester.tap(swapChip);
        await tester.pumpAndSettle();
        expect(find.text('Swap & Save'), findsOneWidget);

        await tester.tap(find.byKey(const Key('edit_reader_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Standby Devotee (C)'), findsOneWidget);
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, 600),
        );
        await tester.pumpAndSettle();
        expect(find.text('Waitlist (0)'), findsOneWidget);
        expect(await dataService.loadSessionWaitlist(session.id), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reader_app/core/constants/app_constants.dart';
import 'package:reader_app/models/book.dart';
import 'package:reader_app/models/reading_session.dart';
import 'package:reader_app/models/user_profile.dart';
import 'package:reader_app/screens/create_session_screen.dart';
import 'package:reader_app/screens/day_planning_screen.dart';
import 'package:reader_app/screens/profile_screen.dart';
import 'package:reader_app/screens/reader_assignment_screen.dart';
import 'package:reader_app/screens/sessions_screen.dart';
import 'package:reader_app/services/data_service.dart';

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

    testWidgets(
      'ReaderAssignmentScreen assigns reader with correct day rollover and resets category dropdown',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await dataService.setDemoUser(demoUser);
        final session = ReadingSession(
          id: 'rollover-1',
          name: 'Rollover Session',
          bookId: bhagavatam.id,
          startDate: DateTime(2026, 12, 11),
          endDate: DateTime(2026, 12, 17),
          userProfileId: demoUser.id,
          readerIds: const [],
          colorCode: AppConstants.sessionColors[0],
        );
        await dataService.saveReadingSession(session);

        // Set Day 1 maxLines to 100 so 1st reader fits (100) and 2nd reader triggers Day 2 rollover
        final configs = await dataService.loadDayConfigurations(bhagavatam.id, bhagavatam.totalDays);
        configs[0].maxLines = 100;
        await dataService.saveSessionDayConfig(session.id, configs);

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

        // Add Reader 1 on Day 1
        await tester.enterText(find.widgetWithText(TextField, 'Reader Name'), 'Reader One');
        await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Category A').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Add Reader'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add Reader'));
        await tester.pumpAndSettle();

        expect(find.text('Reader One'), findsOneWidget);
        expect(find.text('Day 1 of 7'), findsOneWidget);

        // Attempt Reader 2 -> triggers Day Limit Reached dialog -> Move to Day 2
        await tester.ensureVisible(find.widgetWithText(TextField, 'Reader Name'));
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextField, 'Reader Name'), 'Reader Two');
        await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Category A').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Add Reader'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add Reader'));
        await tester.pumpAndSettle();

        expect(find.text('Day Limit Reached'), findsOneWidget);
        await tester.tap(find.text('Next Day'));
        await tester.pumpAndSettle();

        expect(find.text('Day 2 of 7'), findsOneWidget);
        expect(find.text('Reader Two'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final storedReaders = await dataService.loadSessionReaders(session.id);
        expect(storedReaders.length, 2);
        expect(storedReaders[0].dayNumber, 1);
        expect(storedReaders[1].dayNumber, 2);
        expect(storedReaders[1].startLine, 101);
        expect(storedReaders[1].endLine, 200);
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
      expect(tester.takeException(), isNull);
    });
  });
}

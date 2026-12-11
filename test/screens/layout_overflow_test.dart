// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reader_app/core/constants/app_constants.dart';
import 'package:reader_app/models/book.dart';
import 'package:reader_app/models/day_status.dart';
import 'package:reader_app/models/reader.dart';
import 'package:reader_app/models/reading_session.dart';
import 'package:reader_app/models/user_profile.dart';
import 'package:reader_app/screens/book_selection_screen.dart';
import 'package:reader_app/screens/create_session_screen.dart';
import 'package:reader_app/screens/day_planning_screen.dart';
import 'package:reader_app/screens/login_screen.dart';
import 'package:reader_app/screens/profile_screen.dart';
import 'package:reader_app/screens/reader_assignment_screen.dart';
import 'package:reader_app/screens/register_screen.dart';
import 'package:reader_app/screens/sessions_screen.dart';
import 'package:reader_app/services/data_service.dart';

void main() {
  late DataService dataService;
  late UserProfile userProfile;
  late Book bhagavatam;
  late ReadingSession session;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dataService = DataService();
    userProfile = UserProfile(
      email: 'demo@example.com',
      name: 'Demo User',
      passwordHash: 'demo-hash',
      createdAt: DateTime(2026, 12, 1),
    );
    bhagavatam = Book.availableBooks.firstWhere((b) => b.id == 'bhagavatam');
    session = ReadingSession(
      id: 'layout-session-1',
      name: 'Bhagavatam Dec 2026 Group Session',
      bookId: bhagavatam.id,
      startDate: DateTime(2026, 12, 11),
      endDate: DateTime(2026, 12, 17),
      userProfileId: userProfile.id,
      readerIds: const ['r1'],
      colorCode: AppConstants.sessionColors[0],
    );
    await dataService.setDemoUser(userProfile);
    await dataService.saveReadingSession(session);
    await dataService.saveDayStatuses(session.id, [
      DayStatus(dayNumber: 1, isDone: true, readersCount: 1),
      for (int i = 2; i <= bhagavatam.totalDays; i++) DayStatus(dayNumber: i),
    ]);
    await dataService.saveSessionReaders(session.id, [
      Reader(
        id: 'r1',
        name: 'Sita Devi',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 11, 9, 30),
        startLine: 1,
        endLine: 100,
        startParagraph: 1,
        endParagraph: 10,
        startChapter: 1,
        endChapter: 5,
        bookId: bhagavatam.id,
        dayNumber: 1,
        sessionId: session.id,
      ),
    ]);
  });

  Future<void> verifyScreenLayout(
    WidgetTester tester, {
    required String label,
    required Widget screen,
    required Size size,
    required TargetPlatform platform,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
          useMaterial3: true,
          platform: platform,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: screen,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.takeException(),
      isNull,
      reason: 'Layout exception on $label ($platform, $size, textScale=$textScale)',
    );
  }

  final profiles = [
    (
      name: 'Linux Desktop 1280x720',
      size: const Size(1280, 720),
      platform: TargetPlatform.linux,
      textScale: 1.0,
    ),
    (
      name: 'Mobile 360x640',
      size: const Size(360, 640),
      platform: TargetPlatform.android,
      textScale: 1.0,
    ),
    (
      name: 'Mobile 360x640 (1.3x font)',
      size: const Size(360, 640),
      platform: TargetPlatform.android,
      textScale: 1.3,
    ),
  ];

  group('Multi-Platform Layout & Overflow Regression Tests', () {
    for (final profile in profiles) {
      testWidgets('BookSelectionScreen has no overflow on ${profile.name}', (tester) async {
        await verifyScreenLayout(
          tester,
          label: 'BookSelectionScreen',
          screen: BookSelectionScreen(userProfile: userProfile),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
      });

      testWidgets('SessionsScreen has no overflow on ${profile.name}', (tester) async {
        await verifyScreenLayout(
          tester,
          label: 'SessionsScreen',
          screen: SessionsScreen(userProfile: userProfile, selectedBook: bhagavatam),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
        expect(find.text('2 weeks'), findsNothing);
        final bgSize = tester.getSize(
          find
              .descendant(
                of: find.byType(Scaffold),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(bgSize.width, profile.size.width);
        expect(bgSize.height, greaterThanOrEqualTo(profile.size.height - kToolbarHeight));
      });

      testWidgets('CreateSessionScreen has no overflow on ${profile.name}', (tester) async {
        await verifyScreenLayout(
          tester,
          label: 'CreateSessionScreen',
          screen: CreateSessionScreen(userProfile: userProfile, selectedBook: bhagavatam),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
      });

      testWidgets('DayPlanningScreen has no overflow on ${profile.name}', (tester) async {
        await verifyScreenLayout(
          tester,
          label: 'DayPlanningScreen',
          screen: DayPlanningScreen(
            session: session,
            book: bhagavatam,
            userProfile: userProfile,
          ),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
      });

      testWidgets('ReaderAssignmentScreen has no overflow on ${profile.name}', (tester) async {
        await verifyScreenLayout(
          tester,
          label: 'ReaderAssignmentScreen',
          screen: ReaderAssignmentScreen(
            book: bhagavatam,
            userProfile: userProfile,
            session: session,
            selectedDay: 1,
          ),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
      });

      testWidgets('ProfileScreen has no overflow on ${profile.name}', (tester) async {
        await verifyScreenLayout(
          tester,
          label: 'ProfileScreen',
          screen: ProfileScreen(userProfile: userProfile, selectedBookId: bhagavatam.id),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
      });

      testWidgets('LoginScreen has no overflow on ${profile.name}', (tester) async {
        SharedPreferences.setMockInitialValues({});
        await verifyScreenLayout(
          tester,
          label: 'LoginScreen',
          screen: const LoginScreen(),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
      });

      testWidgets('RegisterScreen has no overflow on ${profile.name}', (tester) async {
        await verifyScreenLayout(
          tester,
          label: 'RegisterScreen',
          screen: const RegisterScreen(),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
      });
    }
  });
}

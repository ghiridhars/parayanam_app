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
import 'package:reader_app/screens/pin_lock_screen.dart';
import 'package:reader_app/screens/profile_screen.dart';
import 'package:reader_app/screens/reader_assignment_screen.dart';
import 'package:reader_app/screens/register_screen.dart';
import 'package:reader_app/screens/sessions_screen.dart';
import 'package:reader_app/services/data_service.dart';
import 'package:reader_app/widgets/assign_reader_form.dart';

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
      DayStatus(dayNumber: 1, isDone: false, readersCount: 1),
      DayStatus(dayNumber: 2, isDone: true, readersCount: 0),
      for (int i = 3; i <= bhagavatam.totalDays; i++) DayStatus(dayNumber: i),
    ]);
    await dataService.saveSessionReaders(session.id, [
      Reader(
        id: 'r1',
        name: 'Sita Devi',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 11, 9, 30),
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
      name: 'Android Tablet Portrait 800x1280',
      size: const Size(800, 1280),
      platform: TargetPlatform.android,
      textScale: 1.0,
    ),
    (
      name: 'Android Tablet Landscape 1280x800',
      size: const Size(1280, 800),
      platform: TargetPlatform.android,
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

        // Add-reader flow (top bordered button + sheet on mobile/portrait tablet, inline form on >=1080dp)
        expect(find.byType(FloatingActionButton), findsNothing);
        final topAddButton = find.byKey(const Key('top_add_reader_button'));
        final usedSheet = topAddButton.evaluate().isNotEmpty;
        if (usedSheet) {
          expect(profile.size.width, lessThan(1080));
          await tester.tap(topAddButton);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Layout exception on Add Reader sheet (${profile.name})',
          );
        } else {
          expect(profile.size.width, greaterThanOrEqualTo(1080));
          expect(find.byType(AssignReaderForm), findsOneWidget);
        }

        final chipA = find.byKey(const Key('category_chip_A'));
        await tester.ensureVisible(chipA);
        await tester.pumpAndSettle();
        await tester.tap(chipA);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Layout exception after choosing category (${profile.name})',
        );

        if (usedSheet) {
          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();
        }

        // Scrolling the Adhyayam list must not overflow either
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -800),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Layout exception while scrolling Adhyayam list (${profile.name})',
        );
      });

      testWidgets('ReaderAssignmentScreen read-only has no overflow on ${profile.name}', (tester) async {
        await verifyScreenLayout(
          tester,
          label: 'ReaderAssignmentScreen (read-only)',
          screen: ReaderAssignmentScreen(
            book: bhagavatam,
            userProfile: userProfile,
            session: session,
            selectedDay: 1,
            isReadOnly: true,
          ),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -800),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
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

      testWidgets('PinLockScreen has no overflow on ${profile.name}', (tester) async {
        await verifyScreenLayout(
          tester,
          label: 'PinLockScreen',
          screen: const PinLockScreen(),
          size: profile.size,
          platform: profile.platform,
          textScale: profile.textScale,
        );
      });
    }

    testWidgets(
      'ReaderAssignmentScreen and Add Reader sheet fit 320x640 @ 1.5x font with soft keyboard inset',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
              useMaterial3: true,
              platform: TargetPlatform.android,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.5),
                viewInsets: const EdgeInsets.only(bottom: 220),
              ),
              child: child!,
            ),
            home: ReaderAssignmentScreen(
              book: bhagavatam,
              userProfile: userProfile,
              session: session,
              selectedDay: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final topBtn = find.byKey(const Key('top_add_reader_button'));
        await tester.ensureVisible(topBtn);
        await tester.pumpAndSettle();
        await tester.tap(topBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}

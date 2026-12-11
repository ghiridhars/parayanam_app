import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reader_app/core/constants/app_constants.dart';
import 'package:reader_app/core/errors/exceptions.dart';
import 'package:reader_app/models/reader.dart';
import 'package:reader_app/models/reading_session.dart';
import 'package:reader_app/models/user_profile.dart';
import 'package:reader_app/services/data_service.dart';

void main() {
  late DataService dataService;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dataService = DataService();
  });

  ReadingSession makeSession({
    required String id,
    required String userId,
    String bookId = 'bhagavatam',
  }) {
    return ReadingSession(
      id: id,
      name: 'Session $id',
      bookId: bookId,
      startDate: DateTime(2026, 12, 11),
      endDate: DateTime(2026, 12, 17),
      userProfileId: userId,
      readerIds: const [],
      colorCode: AppConstants.sessionColors[0],
    );
  }

  Reader makeReader({
    required String id,
    required String name,
    required int dayNumber,
    required int startLine,
    required int endLine,
    required int startParagraph,
    required int endParagraph,
    required int startChapter,
    required int endChapter,
    String? sessionId,
  }) {
    return Reader(
      id: id,
      name: name,
      categoryId: 'A',
      punchInTime: DateTime(2026, 12, 11, 9, 0),
      startLine: startLine,
      endLine: endLine,
      startParagraph: startParagraph,
      endParagraph: endParagraph,
      startChapter: startChapter,
      endChapter: endChapter,
      bookId: 'bhagavatam',
      dayNumber: dayNumber,
      sessionId: sessionId,
    );
  }

  group('DataService Session Isolation & Continuity Tests', () {
    test('session readers are completely isolated between sessions of the same book', () async {
      final profile = UserProfile(
        email: 'user@example.com',
        name: 'Coordinator',
        passwordHash: 'hash',
        createdAt: DateTime(2026, 12, 1),
      );
      await dataService.setDemoUser(profile);

      final s1 = makeSession(id: 's1', userId: profile.id);
      final s2 = makeSession(id: 's2', userId: profile.id);
      await dataService.saveReadingSession(s1);
      await dataService.saveReadingSession(s2);

      final r1 = makeReader(
        id: 'r1',
        name: 'Alice',
        dayNumber: 1,
        startLine: 1,
        endLine: 100,
        startParagraph: 1,
        endParagraph: 10,
        startChapter: 1,
        endChapter: 5,
      );
      final r2 = makeReader(
        id: 'r2',
        name: 'Bob',
        dayNumber: 1,
        startLine: 1,
        endLine: 70,
        startParagraph: 1,
        endParagraph: 7,
        startChapter: 1,
        endChapter: 3,
      );

      final updatedS1 = await dataService.addReaderToSession(s1, r1, totalDays: 7);
      final updatedS2 = await dataService.addReaderToSession(s2, r2, totalDays: 7);

      expect(updatedS1.readerIds, ['r1']);
      expect(updatedS2.readerIds, ['r2']);

      final s1Readers = await dataService.loadSessionReaders('s1');
      final s2Readers = await dataService.loadSessionReaders('s2');
      expect(s1Readers.map((r) => r.name), ['Alice']);
      expect(s2Readers.map((r) => r.name), ['Bob']);

      // Clearing s1 must not affect s2
      await dataService.clearSessionReaders(updatedS1, totalDays: 7);
      expect(await dataService.loadSessionReaders('s1'), isEmpty);
      expect((await dataService.loadSessionReaders('s2')).map((r) => r.name), ['Bob']);
    });

    test('deleteReaderFromSession recalculates subsequent lines, paragraphs, chapters and syncs metadata', () async {
      final profile = UserProfile(
        email: 'user@example.com',
        name: 'Coordinator',
        passwordHash: 'hash',
        createdAt: DateTime(2026, 12, 1),
      );
      await dataService.setDemoUser(profile);

      var session = makeSession(id: 's-recalc', userId: profile.id);
      await dataService.saveReadingSession(session);

      session = await dataService.addReaderToSession(
        session,
        makeReader(
          id: 'r1',
          name: 'Reader 1',
          dayNumber: 1,
          startLine: 1,
          endLine: 100,
          startParagraph: 1,
          endParagraph: 10,
          startChapter: 1,
          endChapter: 5,
        ),
        totalDays: 7,
      );
      session = await dataService.addReaderToSession(
        session,
        makeReader(
          id: 'r2',
          name: 'Reader 2',
          dayNumber: 1,
          startLine: 101,
          endLine: 170,
          startParagraph: 11,
          endParagraph: 17,
          startChapter: 6,
          endChapter: 8,
        ),
        totalDays: 7,
      );
      session = await dataService.addReaderToSession(
        session,
        makeReader(
          id: 'r3',
          name: 'Reader 3',
          dayNumber: 2,
          startLine: 171,
          endLine: 220,
          startParagraph: 18,
          endParagraph: 22,
          startChapter: 9,
          endChapter: 10,
        ),
        totalDays: 7,
      );

      // Delete middle reader r2
      final updated = await dataService.deleteReaderFromSession(session, 'r2', totalDays: 7);

      expect(updated.readerIds, ['r1', 'r3']);

      final remaining = await dataService.loadSessionReaders('s-recalc');
      expect(remaining.length, 2);
      expect(remaining[0].startLine, 1);
      expect(remaining[0].endLine, 100);
      // r3 seamlessly shifts down to close the gap left by r2
      expect(remaining[1].id, 'r3');
      expect(remaining[1].dayNumber, 2);
      expect(remaining[1].startLine, 101);
      expect(remaining[1].endLine, 150);
      expect(remaining[1].startParagraph, 11);
      expect(remaining[1].endParagraph, 15);
      expect(remaining[1].startChapter, 6);
      expect(remaining[1].endChapter, 7);

      final dayStatuses = await dataService.loadDayStatuses('s-recalc', 7);
      expect(dayStatuses[0].readersCount, 1);
      expect(dayStatuses[1].readersCount, 1);
    });

    test('deleteReadingSession preserves sessions owned by other users', () async {
      final userA = UserProfile(
        email: 'a@example.com',
        name: 'User A',
        passwordHash: 'hashA',
        createdAt: DateTime(2026, 12, 1),
      );
      final userB = UserProfile(
        email: 'b@example.com',
        name: 'User B',
        passwordHash: 'hashB',
        createdAt: DateTime(2026, 12, 1),
      );

      await dataService.saveReadingSession(makeSession(id: 'session-a', userId: userA.id));
      await dataService.saveReadingSession(makeSession(id: 'session-b', userId: userB.id));

      // Log in as User A and delete User A's session
      await dataService.setDemoUser(userA);
      await dataService.deleteReadingSession('session-a');

      expect(await dataService.getAllReadingSessions(), isEmpty);

      // Switch to User B: User B's session must still exist
      await dataService.setDemoUser(userB);
      final userBSessions = await dataService.getAllReadingSessions();
      expect(userBSessions.length, 1);
      expect(userBSessions.first.id, 'session-b');
    });

    test('registerUser validates email format and rejects invalid emails', () async {
      expect(
        () => dataService.registerUser('Test User', 'not-an-email', 'secret123'),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}

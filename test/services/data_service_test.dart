import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reader_app/core/constants/app_constants.dart';
import 'package:reader_app/core/errors/exceptions.dart';
import 'package:reader_app/models/bhagavatam_schedule.dart';
import 'package:reader_app/models/reader.dart';
import 'package:reader_app/models/reader_category.dart';
import 'package:reader_app/models/reading_session.dart';
import 'package:reader_app/models/user_profile.dart';
import 'package:reader_app/models/waitlist_entry.dart';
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

    test('Adhyayam-assigned readers do not shift when another reader is deleted and duplicates are rejected', () async {
      final profile = UserProfile(
        email: 'saptaham@example.com',
        name: 'Admin',
        passwordHash: 'hash',
        createdAt: DateTime(2026, 12, 1),
      );
      await dataService.setDemoUser(profile);

      var session = makeSession(id: 's-adhyayam', userId: profile.id);
      await dataService.saveReadingSession(session);

      final r1 = Reader(
        id: 'adh-r1',
        name: 'Reader A',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 11, 8, 0),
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

      final r2 = Reader(
        id: 'adh-r2',
        name: 'Reader D',
        categoryId: 'D',
        punchInTime: DateTime(2026, 12, 11, 8, 5),
        startLine: 1,
        endLine: 23,
        startParagraph: 1,
        endParagraph: 1,
        startChapter: 1,
        endChapter: 1,
        bookId: 'bhagavatam',
        dayNumber: 1,
        adhyayamId: 's1_ch1',
        skandhamName: 'Skandham I',
        adhyayamNumber: 1,
        slokaCount: 23,
      );

      session = await dataService.addReaderToSession(session, r1, totalDays: 7);
      session = await dataService.addReaderToSession(session, r2, totalDays: 7);

      // Duplicate Adhyayam assignment must be rejected
      final duplicate = r1.copyWith(id: 'adh-dup', name: 'Duplicate');
      await expectLater(
        () => dataService.addReaderToSession(session, duplicate, totalDays: 7),
        throwsA(isA<ValidationException>()),
      );

      // Delete r1; r2 must retain its exact Adhyayam (s1_ch1, 23 lines) untouched
      session = await dataService.deleteReaderFromSession(session, 'adh-r1', totalDays: 7);
      final remaining = await dataService.loadSessionReaders(session.id);
      expect(remaining.length, 1);
      expect(remaining.first.id, 'adh-r2');
      expect(remaining.first.adhyayamId, 's1_ch1');
      expect(remaining.first.skandhamName, 'Skandham I');
      expect(remaining.first.adhyayamNumber, 1);
      expect(remaining.first.slokaCount, 23);
      expect(remaining.first.startLine, 1);
      expect(remaining.first.endLine, 23);
    });

    test('non-session addReader enforces unique adhyayamId and preserves legacy counters', () async {
      await dataService.setCurrentLine('bhagavatam', 250);
      await dataService.setCurrentParagraph('bhagavatam', 25);
      await dataService.setCurrentChapter('bhagavatam', 12);

      final r1 = Reader(
        id: 'ns-r1',
        name: 'Standalone Reader',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 11, 8, 0),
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

      await dataService.addReader(r1);

      // Legacy counters must not be clobbered by Adhyayam assignment
      expect(await dataService.getCurrentLine('bhagavatam'), 250);
      expect(await dataService.getCurrentParagraph('bhagavatam'), 25);
      expect(await dataService.getCurrentChapter('bhagavatam'), 12);

      // Duplicate Adhyayam in non-session mode must throw ValidationException
      await expectLater(
        () => dataService.addReader(r1.copyWith(id: 'ns-dup')),
        throwsA(isA<ValidationException>()),
      );

      // Deleting Adhyayam reader must also preserve legacy counters
      await dataService.deleteReader('bhagavatam', 'ns-r1');
      expect(await dataService.getCurrentLine('bhagavatam'), 250);
      expect(await dataService.getCurrentParagraph('bhagavatam'), 25);
      expect(await dataService.getCurrentChapter('bhagavatam'), 12);
    });

    test('ReaderCategory.fromJson preserves customized legacy line/chapter counts while upgrading old defaults', () {
      final upgraded = ReaderCategory.fromJson({
        'id': 'A',
        'name': 'Category A',
        'description': 'Old default',
        'lineCount': 100,
        'paragraphCount': 10,
        'chapterCount': 5,
      });
      expect(upgraded.minLines, 50);
      expect(upgraded.maxLines, isNull);
      expect(upgraded.lineCount, 50);

      final customLegacy = ReaderCategory.fromJson({
        'id': 'A',
        'name': 'Category A',
        'description': 'Custom legacy',
        'lineCount': 120,
        'paragraphCount': 12,
        'chapterCount': 6,
      });
      expect(customLegacy.lineCount, 120);
      expect(customLegacy.paragraphCount, 12);
      expect(customLegacy.chapterCount, 6);

      // Reader.adhyayamLabel handles empty skandhamName cleanly
      final r = Reader(
        id: 'empty-sk',
        name: 'Test',
        categoryId: 'D',
        punchInTime: DateTime(2026, 12, 11),
        startLine: 1,
        endLine: 20,
        startParagraph: 1,
        endParagraph: 1,
        startChapter: 3,
        endChapter: 3,
        bookId: 'bhagavatam',
        dayNumber: 1,
        adhyayamId: 's1_ch3',
        skandhamName: '',
        adhyayamNumber: 3,
        slokaCount: 20,
      );
      expect(r.adhyayamLabel, 'Adhyayam 3');
    });

    test('waitlist CRUD, atomic promotion, bulk addReadersToSession, Day 0 status, and renameDaySponsorReaders work cleanly', () async {
      final profile = UserProfile(
        email: 'coord@example.com',
        name: 'Coord',
        passwordHash: 'hash',
        createdAt: DateTime(2026, 12, 1),
      );
      await dataService.setDemoUser(profile);

      var session = makeSession(id: 's-v2', userId: profile.id).copyWith(
        includeMahatmyam: true,
        separateMahatmyamDay: true,
        sponsorName: 'Sponsor',
      );
      await dataService.saveReadingSession(session);

      // Day 0 status included when includeMahatmyamDay is true
      final statuses = await dataService.loadDayStatuses(
        session.id,
        7,
        includeMahatmyamDay: true,
      );
      expect(statuses.length, 8);
      expect(statuses.first.dayNumber, 0);

      // Bulk add multiple Adhyayams (e.g., 2 Mahatmyam chapters + 1 Sponsor chapter)
      final m1 = Reader(
        id: 'm1',
        name: 'Subramanian',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 10, 18, 0),
        startLine: 1,
        endLine: 80,
        startParagraph: 1,
        endParagraph: 1,
        startChapter: 1,
        endChapter: 1,
        bookId: 'bhagavatam',
        dayNumber: 0,
        adhyayamId: 'mahatmyam_1',
        skandhamName: 'Mahatmyam',
        adhyayamNumber: 1,
        slokaCount: 80,
      );
      final m2 = m1.copyWith(
        id: 'm2',
        endLine: 76,
        startChapter: 2,
        endChapter: 2,
        adhyayamId: 'mahatmyam_2',
        adhyayamNumber: 2,
        slokaCount: 76,
      );
      final sponsorD1 = m1.copyWith(
        id: 'sp1',
        name: 'Sponsor',
        dayNumber: 1,
        endLine: 52,
        startChapter: 8,
        endChapter: 8,
        adhyayamId: 's1_ch8',
        skandhamName: 'Skandham I',
        adhyayamNumber: 8,
        slokaCount: 52,
        isSponsorAssignment: true,
      );
      session = await dataService.addReadersToSession(
        session,
        [m1, m2, sponsorD1],
        totalDays: 7,
      );
      expect(session.readerIds.length, 3);

      // Rename Day 1 sponsor readers
      final renamed = await dataService.renameDaySponsorReaders(
        session,
        dayNumber: 1,
        newSponsorName: 'Sri Nair Family',
      );
      expect(renamed, 1);
      final afterRename = await dataService.loadSessionReaders(session.id);
      expect(
        afterRename.firstWhere((r) => r.id == 'sp1').name,
        'Sri Nair Family',
      );

      // Waitlist add & atomic promotion
      final wl = WaitlistEntry(
        id: 'wl-1',
        name: 'Waitlist Reader',
        dayNumber: 1,
        addedAt: DateTime(2026, 12, 11, 9, 0),
      );
      await dataService.addSessionWaitlistEntry(session.id, wl);
      expect((await dataService.loadSessionWaitlist(session.id)).length, 1);

      // Promoting into an already-occupied Adhyayam fails AND preserves waitlist entry
      await expectLater(
        () => dataService.promoteWaitlistEntry(
          session: session,
          waitlistEntryId: wl.id,
          reader: sponsorD1.copyWith(id: 'dup-promo', name: wl.name),
          totalDays: 7,
        ),
        throwsA(isA<ValidationException>()),
      );
      expect((await dataService.loadSessionWaitlist(session.id)).length, 1);

      // Promoting into an open Adhyayam succeeds and removes waitlist entry
      session = await dataService.promoteWaitlistEntry(
        session: session,
        waitlistEntryId: wl.id,
        reader: sponsorD1.copyWith(
          id: 'ok-promo',
          name: wl.name,
          adhyayamId: 's1_ch1',
          adhyayamNumber: 1,
          slokaCount: 23,
          isSponsorAssignment: false,
        ),
        totalDays: 7,
      );
      expect(await dataService.loadSessionWaitlist(session.id), isEmpty);
      expect(session.readerIds, contains('ok-promo'));
    });

    test('updateReaderInSession edits reader in place and swapReaderWithWaitlistEntry swaps atomically', () async {
      final profile = UserProfile(
        email: 'edit@example.com',
        name: 'Coord',
        passwordHash: 'hash',
        createdAt: DateTime(2026, 12, 1),
      );
      await dataService.setDemoUser(profile);

      var session = makeSession(id: 's-edit-swap', userId: profile.id);
      await dataService.saveReadingSession(session);

      final r1 = Reader(
        id: 'r-orig',
        name: 'Original Reader',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 11, 8, 0),
        startLine: 1,
        endLine: 58,
        startParagraph: 1,
        endParagraph: 1,
        startChapter: 7,
        endChapter: 7,
        bookId: 'bhagavatam',
        dayNumber: 1,
        sessionId: session.id,
        adhyayamId: 's1_ch7',
        skandhamName: 'Skandham I',
        adhyayamNumber: 7,
        slokaCount: 58,
      );
      session = await dataService.addReaderToSession(session, r1, totalDays: 7);

      // Direct edit in place
      session = await dataService.updateReaderInSession(
        session,
        r1.copyWith(name: 'Edited Reader', categoryId: 'B', isSponsorAssignment: true),
        totalDays: 7,
      );
      var readers = await dataService.loadSessionReaders(session.id);
      expect(readers.length, 1);
      expect(readers.first.id, 'r-orig');
      expect(readers.first.name, 'Edited Reader');
      expect(readers.first.categoryId, 'B');
      expect(readers.first.isSponsorAssignment, isTrue);

      // Atomic swap with a waitlist entry
      final wl = WaitlistEntry(
        id: 'wl-swap-1',
        name: 'Waitlist Replacement',
        dayNumber: 1,
        preferredCategoryId: 'A',
        addedAt: DateTime(2026, 12, 11, 9, 0),
      );
      await dataService.addSessionWaitlistEntry(session.id, wl);

      final replacement = r1.copyWith(
        id: 'r-replacement',
        name: wl.name,
        categoryId: 'A',
        isSponsorAssignment: false,
      );
      session = await dataService.swapReaderWithWaitlistEntry(
        session: session,
        existingReaderId: 'r-orig',
        waitlistEntryId: wl.id,
        replacementReader: replacement,
        totalDays: 7,
      );

      readers = await dataService.loadSessionReaders(session.id);
      expect(readers.length, 1);
      expect(readers.first.id, 'r-replacement');
      expect(readers.first.name, 'Waitlist Replacement');
      expect(readers.first.adhyayamId, 's1_ch7');
      expect(await dataService.loadSessionWaitlist(session.id), isEmpty);
      expect(session.readerIds, ['r-replacement']);

      // Non-session updateReader works too
      final standalone = r1.copyWith(id: 'standalone-1', sessionId: null);
      await dataService.addReader(standalone);
      await dataService.updateReader(standalone.copyWith(name: 'Standalone Edited'));
      final standaloneList = await dataService.loadReaders('bhagavatam');
      expect(standaloneList.first.name, 'Standalone Edited');
    });

    test('saved readers auto-upsert, skip Sponsor, backfill once without resurrecting deletes, and clean up on session delete', () async {
      final profile = UserProfile(
        email: 'saved@example.com',
        name: 'Coord',
        passwordHash: 'hash',
        createdAt: DateTime(2026, 12, 1),
      );
      await dataService.setDemoUser(profile);

      var session = makeSession(id: 's-saved-readers', userId: profile.id);
      await dataService.saveReadingSession(session);

      // Pre-seed one regular reader and one Sponsor reader before saved-readers key exists
      session = await dataService.addReadersToSession(
        session,
        [
          Reader(
            id: 'r-pre-1',
            name: 'Ananya',
            categoryId: 'B',
            punchInTime: DateTime(2026, 12, 11, 8, 0),
            startLine: 1,
            endLine: 45,
            startParagraph: 1,
            endParagraph: 1,
            startChapter: 3,
            endChapter: 3,
            bookId: 'bhagavatam',
            dayNumber: 1,
            adhyayamId: 's1_ch3',
            skandhamName: 'Skandham I',
            adhyayamNumber: 3,
            slokaCount: 45,
          ),
          Reader(
            id: 'r-sp-1',
            name: 'Sponsor',
            categoryId: 'A',
            punchInTime: DateTime(2026, 12, 11, 8, 0),
            startLine: 1,
            endLine: 52,
            startParagraph: 1,
            endParagraph: 1,
            startChapter: 8,
            endChapter: 8,
            bookId: 'bhagavatam',
            dayNumber: 1,
            adhyayamId: 's1_ch8',
            skandhamName: 'Skandham I',
            adhyayamNumber: 8,
            slokaCount: 52,
            isSponsorAssignment: true,
          ),
        ],
        totalDays: 7,
      );

      // First load backfills Ananya (skips Sponsor)
      var saved = await dataService.loadSavedReaders(
        sessionId: session.id,
        bookId: 'bhagavatam',
      );
      expect(saved.length, 1);
      expect(saved.first.name, 'Ananya');
      expect(saved.first.categoryId, 'B');

      // Case-insensitive upsert updates category, and Sponsor placeholder is skipped
      await dataService.upsertSavedReader(
        sessionId: session.id,
        bookId: 'bhagavatam',
        name: 'ananya',
        categoryId: 'A',
      );
      await dataService.upsertSavedReader(
        sessionId: session.id,
        bookId: 'bhagavatam',
        name: 'Sponsor',
        categoryId: 'A',
      );
      saved = await dataService.loadSavedReaders(
        sessionId: session.id,
        bookId: 'bhagavatam',
      );
      expect(saved.length, 1);
      expect(saved.first.categoryId, 'A');

      // Deleting Ananya persists empty list and does NOT re-backfill on next load
      await dataService.deleteSavedReader(
        sessionId: session.id,
        bookId: 'bhagavatam',
        name: 'Ananya',
      );
      saved = await dataService.loadSavedReaders(
        sessionId: session.id,
        bookId: 'bhagavatam',
      );
      expect(saved, isEmpty);

      // Add another saved reader and verify deleteReadingSession cleans up storage
      await dataService.upsertSavedReader(
        sessionId: session.id,
        bookId: 'bhagavatam',
        name: 'Raghavan',
        categoryId: 'C',
      );
      await dataService.deleteReadingSession(session.id);
      final afterDelete = await dataService.loadSavedReaders(
        sessionId: session.id,
        bookId: 'bhagavatam',
      );
      expect(afterDelete, isEmpty);
    });

    test('applyCarryForward and undoCarryForward trim/restore partial slokas, guard done days, and guard chained undos', () async {
      final profile = UserProfile(
        email: 'cf@example.com',
        name: 'Coord',
        passwordHash: 'hash',
        createdAt: DateTime(2026, 12, 1),
      );
      await dataService.setDemoUser(profile);

      var session = makeSession(id: 's-cf-1', userId: profile.id);
      await dataService.saveReadingSession(session);

      final day1 = BhagavatamSchedule.getDaySchedule(1);
      final ch20 = day1.adhyayams.firstWhere((e) => e.id == 's3_ch20'); // 53 slokas
      final ch21 = day1.adhyayams.firstWhere((e) => e.id == 's3_ch21'); // 56 slokas

      // Assign readers on Day 1 for both ch20 and ch21
      session = await dataService.addReadersToSession(
        session,
        [
          Reader(
            id: 'r-20',
            name: 'Anand',
            categoryId: 'A',
            punchInTime: DateTime(2026, 12, 11, 11, 0),
            startLine: 1,
            endLine: 53,
            startParagraph: 1,
            endParagraph: 1,
            startChapter: 20,
            endChapter: 20,
            bookId: 'bhagavatam',
            dayNumber: 1,
            adhyayamId: 's3_ch20',
            skandhamName: 'Skandham III',
            adhyayamNumber: 20,
            slokaCount: 53,
          ),
          Reader(
            id: 'r-21',
            name: 'Bala',
            categoryId: 'A',
            punchInTime: DateTime(2026, 12, 11, 11, 10),
            startLine: 1,
            endLine: 56,
            startParagraph: 1,
            endParagraph: 1,
            startChapter: 21,
            endChapter: 21,
            bookId: 'bhagavatam',
            dayNumber: 1,
            adhyayamId: 's3_ch21',
            skandhamName: 'Skandham III',
            adhyayamNumber: 21,
            slokaCount: 56,
          ),
        ],
        totalDays: 7,
      );

      // Carry forward ch20 partial (after sloka 25) + ch21 whole to Day 2
      session = await dataService.applyCarryForward(
        session: session,
        fromDay: 1,
        toDay: 2,
        wholeEntries: [ch21],
        partialEntry: ch20,
        lastCompletedSlokaOnFromDay: 25,
        totalDays: 7,
      );

      var readers = await dataService.loadSessionReaders(session.id);
      // Bala (whole moved) removed from Day 1; Anand trimmed to 1-25 (25 slokas)
      expect(readers.length, 1);
      expect(readers.first.name, 'Anand');
      expect(readers.first.startLine, 1);
      expect(readers.first.endLine, 25);
      expect(readers.first.slokaCount, 25);
      expect(readers.first.isPartialAdhyayam, isTrue);
      expect(readers.first.adhyayamLabel, 'Skandham III • Adhyayam 20 (Slokas 1–25)');

      final cfs = await dataService.loadSessionCarryForwards(session.id);
      expect(cfs.length, 2);
      final partialCf = cfs.firstWhere((c) => c.baseAdhyayamId == 's3_ch20');
      expect(partialCf.id, 's3_ch20__d2_26_53');
      expect(partialCf.slokaCount, 28);

      // Undo partial carry-forward -> restores Anand back to 53 slokas
      session = await dataService.undoCarryForward(
        session: session,
        carryForwardId: partialCf.id,
        totalDays: 7,
      );
      readers = await dataService.loadSessionReaders(session.id);
      expect(readers.first.endLine, 53);
      expect(readers.first.slokaCount, 53);
      expect(readers.first.isPartialAdhyayam, isFalse);

      // Marking Day 2 as Done blocks carrying forward from Day 1 -> Day 2
      final statuses = await dataService.loadDayStatuses(session.id, 7);
      await dataService.saveDayStatuses(
        session.id,
        statuses
            .map((s) => s.dayNumber == 2 ? s.copyWith(isDone: true) : s)
            .toList(),
      );
      await expectLater(
        () => dataService.applyCarryForward(
          session: session,
          fromDay: 1,
          toDay: 2,
          wholeEntries: [ch20],
          totalDays: 7,
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('chained whole-Adhyayam carry-forward (Day 1 -> 2 -> 3) blocks early Day 1 undo, then unwinds cleanly Day 2 -> Day 1', () async {
      final profile = UserProfile(
        email: 'chain@example.com',
        name: 'Coord',
        passwordHash: 'hash',
        createdAt: DateTime(2026, 12, 1),
      );
      await dataService.setDemoUser(profile);

      var session = makeSession(id: 's-cf-chain', userId: profile.id);
      await dataService.saveReadingSession(session);

      final day1Ch22 = BhagavatamSchedule.getDaySchedule(1)
          .adhyayams
          .firstWhere((e) => e.id == 's3_ch22');

      // Step 1: Carry s3_ch22 whole from Day 1 -> Day 2
      session = await dataService.applyCarryForward(
        session: session,
        fromDay: 1,
        toDay: 2,
        wholeEntries: [day1Ch22],
        totalDays: 7,
      );

      var cfs = await dataService.loadSessionCarryForwards(session.id);
      expect(cfs.length, 1);
      final hop1 = cfs.first;
      expect(hop1.id, 's3_ch22__d2');
      expect(hop1.sourceSlotId, 's3_ch22');

      // Resolve Day 2 and carry that carried-in slot forward from Day 2 -> Day 3
      final day2Schedule = BhagavatamSchedule.resolveEffectiveDaySchedule(
        2,
        carryForwards: cfs,
      );
      final day2Carried = day2Schedule.adhyayams.first;
      expect(day2Carried.id, 's3_ch22__d2');
      expect(day2Carried.carriedFromDay, 1);

      session = await dataService.applyCarryForward(
        session: session,
        fromDay: 2,
        toDay: 3,
        wholeEntries: [day2Carried],
        totalDays: 7,
      );

      cfs = await dataService.loadSessionCarryForwards(session.id);
      expect(cfs.length, 2);
      final hop2 = cfs.firstWhere((c) => c.fromDay == 2 && c.toDay == 3);
      expect(hop2.id, 's3_ch22__d3');
      expect(hop2.sourceSlotId, 's3_ch22__d2');

      // Attempting to undo Day 1 -> 2 while Day 2 -> 3 exists must be rejected
      await expectLater(
        () => dataService.undoCarryForward(
          session: session,
          carryForwardId: hop1.id,
          fromDay: hop1.fromDay,
          totalDays: 7,
        ),
        throwsA(isA<ValidationException>()),
      );

      // Undoing the tail hop (Day 2 -> 3) succeeds cleanly (no deadlock!)
      session = await dataService.undoCarryForward(
        session: session,
        carryForwardId: hop2.id,
        fromDay: hop2.fromDay,
        totalDays: 7,
      );
      cfs = await dataService.loadSessionCarryForwards(session.id);
      expect(cfs.length, 1);
      expect(cfs.single.id, hop1.id);

      // Now undoing Day 1 -> 2 also succeeds cleanly
      session = await dataService.undoCarryForward(
        session: session,
        carryForwardId: hop1.id,
        fromDay: hop1.fromDay,
        totalDays: 7,
      );
      expect(await dataService.loadSessionCarryForwards(session.id), isEmpty);
    });
  });
}

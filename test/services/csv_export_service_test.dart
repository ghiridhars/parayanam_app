import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_app/core/constants/app_constants.dart';
import 'package:reader_app/models/book.dart';
import 'package:reader_app/models/carry_forward_record.dart';
import 'package:reader_app/models/reader.dart';
import 'package:reader_app/models/reader_category.dart';
import 'package:reader_app/models/reading_session.dart';
import 'package:reader_app/models/waitlist_entry.dart';
import 'package:reader_app/services/csv_export_service.dart';

void main() {
  final bhagavatam =
      Book.availableBooks.firstWhere((b) => b.id == 'bhagavatam');
  final categories = ReaderCategory.getDefaultCategories();

  ReadingSession makeSession({bool includeMahatmyam = false}) {
    return ReadingSession(
      id: 'sess-csv-1',
      name: 'Bhagavatam Dec 2026',
      bookId: bhagavatam.id,
      startDate: DateTime(2026, 12, 11),
      endDate: DateTime(2026, 12, 17),
      userProfileId: 'demo@example.com',
      readerIds: const ['r1'],
      colorCode: AppConstants.sessionColors[0],
      includeMahatmyam: includeMahatmyam,
    );
  }

  group('CsvExportService Unit Tests', () {
    test('buildDayCsv exports all 51 Adhyayams of Day 1 in reading order with 13 columns', () {
      final service = CsvExportService();
      final session = makeSession();
      final assignedReader = Reader(
        id: 'r1',
        name: 'Rama, Jr.',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 11, 8, 30),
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
      );

      final csv = service.buildDayCsv(
        book: bhagavatam,
        session: session,
        dayNumber: 1,
        dayReaders: [assignedReader],
        categories: categories,
      );

      final lines = csv.split('\r\n');
      expect(lines.length, 52); // 1 header + 51 Day 1 Adhyayams
      expect(CsvExportService.headers.length, 13);
      expect(CsvExportService.headers, contains('Slokas'));
      expect(CsvExportService.headers, isNot(contains('Lines (Slokas)')));
      expect(lines.first, CsvExportService.headers.join(','));
      expect(lines.first, isNot(contains('Day Milestone')));
      expect(lines.first, isNot(contains('Day Status')));
      expect(lines.first, isNot(contains('Checkpoint Slot')));

      // Row 1 (Order 1): Skandham I Ch 1 (23 slokas, Cat D, Unassigned)
      expect(
        lines[1],
        'Bhagavatam Dec 2026,Bhagavatam,1,2026-12-11,1,Skandham I,1,23,D (<30 slokas),Unassigned,,,',
      );

      // Row 7 (Order 7): Skandham I Ch 7 (58 slokas, Cat A, Assigned to "Rama, Jr.")
      expect(
        lines[7],
        'Bhagavatam Dec 2026,Bhagavatam,1,2026-12-11,7,Skandham I,7,58,A (50+ slokas),Assigned,"Rama, Jr.",A,2026-12-11 08:30',
      );
    });

    test('buildDayCsv includes 6 Mahatmyam rows first on Day 1 when includeMahatmyam is true', () {
      final service = CsvExportService();
      final session = makeSession(includeMahatmyam: true);

      final csv = service.buildDayCsv(
        book: bhagavatam,
        session: session,
        dayNumber: 1,
        dayReaders: const [],
        categories: categories,
      );

      final lines = csv.split('\r\n');
      expect(lines.length, 58); // 1 header + 57 Adhyayams
      expect(lines[1], contains(',2026-12-11,1,Mahatmyam,1,80,A (50+ slokas),'));
      expect(lines[6], contains(',2026-12-11,6,Mahatmyam,6,103,A (50+ slokas),'));
      expect(lines[7], contains(',2026-12-11,7,Skandham I,1,23,D (<30 slokas),'));
    });

    test('escapeCsvField protects against CSV formula injection and quotes special chars', () {
      expect(CsvExportService.escapeCsvField('=CMD()'), "'=CMD()");
      expect(CsvExportService.escapeCsvField('+1+2'), "'+1+2");
      expect(CsvExportService.escapeCsvField('+123'), "'+123");
      expect(CsvExportService.escapeCsvField('+Infinity'), "'+Infinity");
      expect(CsvExportService.escapeCsvField('-Infinity'), "'-Infinity");
      expect(CsvExportService.escapeCsvField('@SUM(A1)'), "'@SUM(A1)");
      expect(CsvExportService.escapeCsvField('|cmd'), "'|cmd");
      expect(CsvExportService.escapeCsvField('\tfoo'), "'\tfoo");
      expect(CsvExportService.escapeCsvField('Rama, "Sr."'), '"Rama, ""Sr."""');
      expect(CsvExportService.escapeCsvField('=1,2'), '"\'=1,2"');
      expect(CsvExportService.escapeCsvField('58'), '58');
      expect(CsvExportService.escapeCsvField('-5'), '-5');
    });

    test('buildFullSessionCsv exports all 335 Adhyayams (341 with Mahatmyam) across Days 1-7 with advancing dates', () {
      final service = CsvExportService();
      final standardSession = makeSession(includeMahatmyam: false);
      final standardCsv = service.buildFullSessionCsv(
        book: bhagavatam,
        session: standardSession,
        allReaders: const [],
        categories: categories,
      );
      final standardLines = standardCsv.split('\r\n');
      expect(standardLines.length, 336); // 1 header + 335 Adhyayams
      expect(standardLines[1], contains(',1,2026-12-11,'));
      expect(standardLines.last, contains(',7,2026-12-17,'));
      expect(standardLines.last, contains(',31,Skandham XII,13,23,'));

      final mahatmyamSession = makeSession(includeMahatmyam: true);
      final mahatmyamCsv = service.buildFullSessionCsv(
        book: bhagavatam,
        session: mahatmyamSession,
        allReaders: const [],
        categories: categories,
      );
      expect(mahatmyamCsv.split('\r\n').length, 342); // 1 header + 341 Adhyayams
    });

    test('exportDayCsv and exportFullSessionCsv prepend UTF-8 BOM and sanitize filenames', () async {
      String? savedName;
      Uint8List? savedBytes;
      final service = CsvExportService(
        fileSaver: ({
          required String fileName,
          required Uint8List bytes,
          String? dialogTitle,
        }) async {
          savedName = fileName;
          savedBytes = bytes;
          return Uri.file('/tmp/$fileName');
        },
      );

      final session = makeSession();
      final dayResult = await service.exportDayCsv(
        book: bhagavatam,
        session: session,
        dayNumber: 2,
        dayReaders: const [],
        categories: categories,
      );

      expect(dayResult.didExport, isTrue);
      expect(dayResult.status, CsvExportStatus.saved);
      expect(dayResult.uri, isNotNull);
      expect(savedName, 'bhagavatam_dec_2026_day_2_2026-12-12.csv');
      expect(savedBytes!.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final decodedDay = utf8.decode(savedBytes!.sublist(3));
      expect(decodedDay.split('\r\n').length, 52);

      final fullResult = await service.exportFullSessionCsv(
        book: bhagavatam,
        session: session,
        allReaders: const [],
        categories: categories,
      );

      expect(fullResult.didExport, isTrue);
      expect(fullResult.status, CsvExportStatus.saved);
      expect(fullResult.uri, isNotNull);
      expect(savedName, 'bhagavatam_dec_2026_all_days.csv');
      expect(savedBytes!.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final decodedFull = utf8.decode(savedBytes!.sublist(3));
      expect(decodedFull.split('\r\n').length, 336);
    });

    test('exportDayCsv distinguishes web browser download from native cancel when saver returns null', () async {
      final session = makeSession();

      final webService = CsvExportService(
        isWebPlatform: true,
        fileSaver: ({
          required String fileName,
          required Uint8List bytes,
          String? dialogTitle,
        }) async =>
            null,
      );
      final webResult = await webService.exportDayCsv(
        book: bhagavatam,
        session: session,
        dayNumber: 1,
        dayReaders: const [],
        categories: categories,
      );
      expect(webResult.didExport, isTrue);
      expect(webResult.status, CsvExportStatus.downloaded);
      expect(webResult.uri, isNull);

      final nativeCancelledService = CsvExportService(
        isWebPlatform: false,
        fileSaver: ({
          required String fileName,
          required Uint8List bytes,
          String? dialogTitle,
        }) async =>
            null,
      );
      final cancelledResult = await nativeCancelledService.exportDayCsv(
        book: bhagavatam,
        session: session,
        dayNumber: 1,
        dayReaders: const [],
        categories: categories,
      );
      expect(cancelledResult.didExport, isFalse);
      expect(cancelledResult.status, CsvExportStatus.cancelled);
    });

    test('buildDayCsv preserves unmatched legacy readers on canonical Bhagavatam and exports non-canonical books', () {
      final service = CsvExportService();
      final session = makeSession();
      final legacyReader = Reader(
        id: 'legacy-1',
        name: 'Legacy Devotee',
        categoryId: 'B',
        punchInTime: DateTime(2026, 12, 11, 10, 0),
        startLine: 1,
        endLine: 45,
        startParagraph: 1,
        endParagraph: 4,
        startChapter: 1,
        endChapter: 2,
        bookId: bhagavatam.id,
        dayNumber: 1,
        sessionId: session.id,
      );

      final canonicalCsv = service.buildDayCsv(
        book: bhagavatam,
        session: session,
        dayNumber: 1,
        dayReaders: [legacyReader],
        categories: categories,
      );
      final canonicalLines = canonicalCsv.split('\r\n');
      expect(canonicalLines.length, 53); // 1 header + 51 canonical + 1 unmatched legacy row
      expect(canonicalLines.last, contains(',Assigned,Legacy Devotee,B,'));

      final ramayanam =
          Book.availableBooks.firstWhere((b) => b.id == 'ramayanam');
      final ramSession = ReadingSession(
        id: 'ram-sess-1',
        name: 'Ramayanam Navaham',
        bookId: ramayanam.id,
        startDate: DateTime(2026, 12, 11),
        endDate: DateTime(2026, 12, 19),
        userProfileId: 'demo@example.com',
        readerIds: const ['ram-r1'],
        colorCode: AppConstants.sessionColors[0],
      );
      final ramReader = Reader(
        id: 'ram-r1',
        name: 'Hanuman',
        categoryId: 'A',
        punchInTime: DateTime(2026, 12, 11, 7, 45),
        startLine: 1,
        endLine: 60,
        startParagraph: 1,
        endParagraph: 6,
        startChapter: 1,
        endChapter: 2,
        bookId: ramayanam.id,
        dayNumber: 1,
        sessionId: ramSession.id,
      );
      final nonCanonicalCsv = service.buildDayCsv(
        book: ramayanam,
        session: ramSession,
        dayNumber: 1,
        dayReaders: [ramReader],
        categories: categories,
      );
      final ramLines = nonCanonicalCsv.split('\r\n');
      expect(ramLines.length, 2); // header + 1 reader row
      expect(ramLines[1], contains('Ramayanam Navaham,Ramayanam,1,2026-12-11,1,,1-2,60,,Assigned,Hanuman,A,'));
    });

    test('supports separate Mahatmyam Eve (Day 0) export and appends Waitlisted readers', () {
      final service = CsvExportService();
      final session = ReadingSession(
        id: 'sess-eve',
        name: 'Saptaham Eve',
        bookId: bhagavatam.id,
        startDate: DateTime(2026, 12, 11),
        endDate: DateTime(2026, 12, 17),
        userProfileId: 'demo@example.com',
        readerIds: const [],
        colorCode: AppConstants.sessionColors[0],
        includeMahatmyam: true,
        separateMahatmyamDay: true,
      );

      final eveFileName = CsvExportService.buildDayFileName(
        book: bhagavatam,
        session: session,
        dayNumber: 0,
      );
      expect(eveFileName, 'saptaham_eve_mahatmyam_eve_2026-12-10.csv');

      final waitlist = [
        WaitlistEntry(
          id: 'w1',
          name: 'Waiting Devotee',
          dayNumber: 0,
          preferredCategoryId: 'A',
          addedAt: DateTime(2026, 12, 10, 17, 30),
        ),
      ];
      final eveCsv = service.buildDayCsv(
        book: bhagavatam,
        session: session,
        dayNumber: 0,
        dayReaders: const [],
        categories: categories,
        dayWaitlist: waitlist,
      );
      final eveLines = eveCsv.split('\r\n');
      expect(eveLines.length, 8); // 1 header + 6 Mahatmyam + 1 Waitlisted
      expect(eveLines[1], contains(',Mahatmyam Eve,2026-12-10,1,Mahatmyam,1,80,'));
      expect(eveLines.last, contains(',Mahatmyam Eve,2026-12-10,W1,,,,,Waitlisted,Waiting Devotee,A,'));

      final fullCsv = service.buildFullSessionCsv(
        book: bhagavatam,
        session: session,
        allReaders: const [],
        categories: categories,
        allWaitlist: waitlist,
      );
      expect(fullCsv.split('\r\n').length, 343); // 1 header + 6 Eve + 335 Days 1–7 + 1 Waitlist
    });

    test('exports carry-forward whole chapters and partial sloka splits cleanly within 13 columns', () {
      final service = CsvExportService();
      final session = makeSession();
      final cfs = [
        CarryForwardRecord(
          id: 's3_ch20__d2_26_53',
          sourceSlotId: 's3_ch20',
          baseAdhyayamId: 's3_ch20',
          fromDay: 1,
          toDay: 2,
          startSloka: 26,
          endSloka: 53,
          canonicalSlokaCount: 53,
          createdAt: DateTime(2026, 12, 11, 12, 0),
        ),
        CarryForwardRecord(
          id: 's3_ch22',
          sourceSlotId: 's3_ch22',
          baseAdhyayamId: 's3_ch22',
          fromDay: 1,
          toDay: 2,
          startSloka: 1,
          endSloka: 39,
          canonicalSlokaCount: 39,
          createdAt: DateTime(2026, 12, 11, 12, 0),
        ),
      ];

      final day1Csv = service.buildDayCsv(
        book: bhagavatam,
        session: session,
        dayNumber: 1,
        dayReaders: const [],
        categories: categories,
        carryForwards: cfs,
      );
      final day1Lines = day1Csv.split('\r\n');
      expect(day1Lines.length, 51); // 1 header + 50 remaining on Day 1
      expect(day1Csv, contains(',Skandham III,20 (Slokas 1–25),25,D (<30 slokas),'));
      expect(day1Csv, isNot(contains(',Skandham III,22,')));

      final day2Csv = service.buildDayCsv(
        book: bhagavatam,
        session: session,
        dayNumber: 2,
        dayReaders: const [],
        categories: categories,
        carryForwards: cfs,
      );
      final day2Lines = day2Csv.split('\r\n');
      expect(day2Lines.length, 54); // 1 header + 2 carried in + 51 canonical
      expect(
        day2Lines[1],
        contains(',2,2026-12-12,1,Skandham III,20 (Slokas 26–53) [From Day 1],28,D (<30 slokas),'),
      );
      expect(
        day2Lines[2],
        contains(',2,2026-12-12,2,Skandham III,22 [From Day 1],39,C (30–39 slokas),'),
      );
    });
  });
}

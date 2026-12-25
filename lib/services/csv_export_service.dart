import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../core/utils/app_logger.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/book.dart';
import '../models/carry_forward_record.dart';
import '../models/reader.dart';
import '../models/reader_category.dart';
import '../models/reading_session.dart';
import '../models/waitlist_entry.dart';

/// Platform file-saver callback used by [CsvExportService].
typedef CsvFileSaver = Future<Uri?> Function({
  required String fileName,
  required Uint8List bytes,
  String? dialogTitle,
});

/// Outcome of a CSV export request across mobile, desktop, and web platforms.
enum CsvExportStatus { saved, downloaded, cancelled }

/// Result returned by [CsvExportService.exportDayCsv] and
/// [CsvExportService.exportFullSessionCsv].
class CsvExportResult {
  final CsvExportStatus status;
  final Uri? uri;
  final String fileName;

  const CsvExportResult({
    required this.status,
    required this.fileName,
    this.uri,
  });

  /// Returns `true` if a file was saved or a browser download was triggered.
  bool get didExport => status != CsvExportStatus.cancelled;
}

/// Generates and exports RFC 4180 CSV schedules (UTF-8 with BOM) for
/// single Saptaham days and full multi-day reading sessions.
class CsvExportService {
  /// Ordered 13-column CSV schema.
  static const List<String> headers = [
    'Session Name',
    'Book',
    'Day',
    'Date',
    'Reading Order',
    'Skandham',
    'Adhyayam',
    'Slokas',
    'Adhyayam Category',
    'Assignment Status',
    'Reader Name',
    'Reader Category',
    'Assigned At',
  ];

  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _dateTimeFormat = DateFormat('yyyy-MM-dd HH:mm');
  static final RegExp _strictNumberPattern = RegExp(r'^-?\d+(\.\d+)?$');
  static final RegExp _formulaPrefixPattern = RegExp(r'^[\s]*[=+\-@|]');

  final CsvFileSaver _fileSaver;
  final bool _isWebPlatform;

  /// Creates a [CsvExportService] with optional overrides for tests.
  CsvExportService({
    CsvFileSaver? fileSaver,
    bool? isWebPlatform,
  })  : _fileSaver = fileSaver ?? _defaultFileSaver,
        _isWebPlatform = isWebPlatform ?? kIsWeb;

  static Future<Uri?> _defaultFileSaver({
    required String fileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) {
    return FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      bytes: bytes,
      mimeType: 'text/csv',
      darwinOptions: const DarwinOptions(saveExtensions: ['csv']),
      windowsOptions: const WindowsOptions(saveExtensions: ['csv']),
      linuxOptions: const LinuxOptions(saveExtensions: ['csv']),
    );
  }

  /// Escapes a CSV cell per RFC 4180 and neutralizes spreadsheet formula injection.
  static String escapeCsvField(String value) {
    String safe = value;
    final isSafeNumber = _strictNumberPattern.hasMatch(safe);
    final startsWithDangerousChar = safe.isNotEmpty &&
        !isSafeNumber &&
        (safe.startsWith('\t') ||
            safe.startsWith('\r') ||
            _formulaPrefixPattern.hasMatch(safe));
    if (startsWithDangerousChar) {
      safe = "'$safe";
    }
    if (safe.contains(',') ||
        safe.contains('"') ||
        safe.contains('\n') ||
        safe.contains('\r')) {
      return '"${safe.replaceAll('"', '""')}"';
    }
    return safe;
  }

  /// Encodes [csv] as UTF-8 bytes prefixed with a UTF-8 BOM (`0xEF, 0xBB, 0xBF`).
  static Uint8List encodeWithUtf8Bom(String csv) {
    final contentBytes = utf8.encode(csv);
    return Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, ...contentBytes]);
  }

  /// Converts an arbitrary session or book title into a safe lowercase filename stem.
  static String sanitizeFileNamePart(String input) {
    final cleaned = input
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'saptaham' : cleaned;
  }

  static String _formatDayDate(ReadingSession? session, int dayNumber) {
    if (session == null) return '';
    return _dateFormat.format(session.dateForDay(dayNumber));
  }

  /// Builds the default filename for a single-day CSV export.
  static String buildDayFileName({
    required Book book,
    ReadingSession? session,
    required int dayNumber,
  }) {
    final base = sanitizeFileNamePart(session?.name ?? book.displayName);
    final datePart = _formatDayDate(session, dayNumber);
    final daySlug =
        dayNumber == BhagavatamSchedule.mahatmyamDayNumber
            ? 'mahatmyam_eve'
            : 'day_$dayNumber';
    if (datePart.isNotEmpty) {
      return '${base}_${daySlug}_$datePart.csv';
    }
    return '${base}_$daySlug.csv';
  }

  /// Builds the default filename for a full-session CSV export.
  static String buildSessionFileName({
    required ReadingSession session,
  }) {
    final base = sanitizeFileNamePart(session.name);
    return '${base}_all_days.csv';
  }

  static String _formatRow(List<String> fields) {
    return fields.map(escapeCsvField).join(',');
  }

  List<String> _buildDayRows({
    required Book book,
    ReadingSession? session,
    required int dayNumber,
    required List<Reader> dayReaders,
    required List<ReaderCategory> categories,
    List<WaitlistEntry> dayWaitlist = const [],
    List<CarryForwardRecord> carryForwards = const [],
  }) {
    final sessionName = session?.name ?? book.displayName;
    final dateStr = _formatDayDate(session, dayNumber);
    final dayCell = dayNumber == BhagavatamSchedule.mahatmyamDayNumber
        ? 'Mahatmyam Eve'
        : dayNumber.toString();
    final rows = <String>[];

    if (BhagavatamSchedule.isCanonicalBook(book.id)) {
      final daySchedule = BhagavatamSchedule.resolveEffectiveDaySchedule(
        dayNumber,
        includeMahatmyam: session?.includeMahatmyam ?? false,
        separateMahatmyamDay: session?.separateMahatmyamDay ?? false,
        carryForwards: carryForwards,
      );
      final assignedByAdhyayamId = <String, Reader>{
        for (final reader in dayReaders)
          if (reader.adhyayamId != null) reader.adhyayamId!: reader,
      };
      final matchedReaderIds = <String>{};

      for (final entry in daySchedule.adhyayams) {
        final naturalCat = BhagavatamSchedule.matchCategoryForSlokas(
          entry.slokaCount,
          categories,
        );
        final adhyayamCatLabel = naturalCat != null
            ? '${naturalCat.id} (${naturalCat.rangeLabel})'
            : '';
        final assignedReader = assignedByAdhyayamId[entry.id];
        if (assignedReader != null) {
          matchedReaderIds.add(assignedReader.id);
        }

        final adhyayamCell = StringBuffer(entry.adhyayamNumber.toString());
        if (entry.isPartialRange) {
          adhyayamCell.write(' (${entry.slokaRangeLabel})');
        }
        if (entry.isCarriedForward) {
          adhyayamCell.write(
            ' [From ${BhagavatamSchedule.dayLabel(entry.carriedFromDay!)}]',
          );
        }

        rows.add(
          _formatRow([
            sessionName,
            book.displayName,
            dayCell,
            dateStr,
            entry.orderInDay.toString(),
            entry.skandhamName,
            adhyayamCell.toString(),
            entry.slokaCount.toString(),
            adhyayamCatLabel,
            assignedReader != null ? 'Assigned' : 'Unassigned',
            assignedReader?.name ?? '',
            assignedReader?.categoryId ?? '',
            assignedReader != null
                ? _dateTimeFormat.format(assignedReader.punchInTime)
                : '',
          ]),
        );
      }

      // Preserve any legacy or unmatched readers on this day instead of dropping them
      final unmatchedReaders =
          dayReaders.where((r) => !matchedReaderIds.contains(r.id)).toList();
      int extraOrder = daySchedule.adhyayams.length + 1;
      for (final reader in unmatchedReaders) {
        rows.add(
          _formatRow([
            sessionName,
            book.displayName,
            dayCell,
            dateStr,
            (extraOrder++).toString(),
            reader.skandhamName ?? '',
            reader.adhyayamNumber?.toString() ??
                '${reader.startChapter}-${reader.endChapter}',
            reader.effectiveLines.toString(),
            '',
            'Assigned',
            reader.name,
            reader.categoryId,
            _dateTimeFormat.format(reader.punchInTime),
          ]),
        );
      }
    } else {
      final sortedReaders = List<Reader>.from(dayReaders)
        ..sort((a, b) => a.startLine.compareTo(b.startLine));
      for (int i = 0; i < sortedReaders.length; i++) {
        final reader = sortedReaders[i];
        rows.add(
          _formatRow([
            sessionName,
            book.displayName,
            dayCell,
            dateStr,
            (i + 1).toString(),
            '',
            '${reader.startChapter}-${reader.endChapter}',
            reader.totalLines.toString(),
            '',
            'Assigned',
            reader.name,
            reader.categoryId,
            _dateTimeFormat.format(reader.punchInTime),
          ]),
        );
      }
    }

    // Append waitlisted readers for this day so nothing is lost on export
    for (int i = 0; i < dayWaitlist.length; i++) {
      final entry = dayWaitlist[i];
      rows.add(
        _formatRow([
          sessionName,
          book.displayName,
          dayCell,
          dateStr,
          'W${i + 1}',
          '',
          '',
          '',
          '',
          'Waitlisted',
          entry.name,
          entry.preferredCategoryId ?? '',
          _dateTimeFormat.format(entry.addedAt),
        ]),
      );
    }

    return rows;
  }

  /// Generates a CRLF-delimited CSV string for a single day (`0` for Mahatmyam Eve, or `1..totalDays`).
  String buildDayCsv({
    required Book book,
    ReadingSession? session,
    required int dayNumber,
    required List<Reader> dayReaders,
    required List<ReaderCategory> categories,
    List<WaitlistEntry> dayWaitlist = const [],
    List<CarryForwardRecord> carryForwards = const [],
  }) {
    final lines = <String>[
      _formatRow(headers),
      ..._buildDayRows(
        book: book,
        session: session,
        dayNumber: dayNumber,
        dayReaders: dayReaders,
        categories: categories,
        dayWaitlist: dayWaitlist,
        carryForwards: carryForwards,
      ),
    ];
    return lines.join('\r\n');
  }

  /// Generates a CRLF-delimited CSV string across all days of [session].
  String buildFullSessionCsv({
    required Book book,
    required ReadingSession session,
    required List<Reader> allReaders,
    required List<ReaderCategory> categories,
    List<WaitlistEntry> allWaitlist = const [],
    List<CarryForwardRecord> carryForwards = const [],
  }) {
    final lines = <String>[_formatRow(headers)];
    final startDayNum = session.hasSeparateMahatmyamDay
        ? BhagavatamSchedule.mahatmyamDayNumber
        : 1;

    for (int day = startDayNum; day <= book.totalDays; day++) {
      final dayReaders = allReaders.where((r) => r.dayNumber == day).toList();
      final dayWaitlist =
          allWaitlist.where((w) => w.dayNumber == day).toList();
      lines.addAll(
        _buildDayRows(
          book: book,
          session: session,
          dayNumber: day,
          dayReaders: dayReaders,
          categories: categories,
          dayWaitlist: dayWaitlist,
          carryForwards: carryForwards,
        ),
      );
    }

    return lines.join('\r\n');
  }

  Future<CsvExportResult> _saveCsv({
    required String csv,
    required String fileName,
    required String dialogTitle,
  }) async {
    AppLogger.data('Exporting', 'CSV', fileName);
    final bytes = encodeWithUtf8Bom(csv);
    final uri = await _fileSaver(
      fileName: fileName,
      bytes: bytes,
      dialogTitle: dialogTitle,
    );
    if (uri != null) {
      AppLogger.info('CSV exported', uri.toString());
      return CsvExportResult(
        status: CsvExportStatus.saved,
        uri: uri,
        fileName: fileName,
      );
    }
    if (_isWebPlatform) {
      AppLogger.info('CSV download triggered on web', fileName);
      return CsvExportResult(
        status: CsvExportStatus.downloaded,
        fileName: fileName,
      );
    }
    AppLogger.debug('CSV export cancelled by user', fileName);
    return CsvExportResult(
      status: CsvExportStatus.cancelled,
      fileName: fileName,
    );
  }

  /// Exports a single day's schedule to a CSV file.
  Future<CsvExportResult> exportDayCsv({
    required Book book,
    ReadingSession? session,
    required int dayNumber,
    required List<Reader> dayReaders,
    required List<ReaderCategory> categories,
    List<WaitlistEntry> dayWaitlist = const [],
    List<CarryForwardRecord> carryForwards = const [],
  }) {
    final csv = buildDayCsv(
      book: book,
      session: session,
      dayNumber: dayNumber,
      dayReaders: dayReaders,
      categories: categories,
      dayWaitlist: dayWaitlist,
      carryForwards: carryForwards,
    );
    final fileName = buildDayFileName(
      book: book,
      session: session,
      dayNumber: dayNumber,
    );
    return _saveCsv(
      csv: csv,
      fileName: fileName,
      dialogTitle:
          'Export ${BhagavatamSchedule.dayLabel(dayNumber)} Schedule CSV',
    );
  }

  /// Exports all days of [session] to a combined CSV file.
  Future<CsvExportResult> exportFullSessionCsv({
    required Book book,
    required ReadingSession session,
    required List<Reader> allReaders,
    required List<ReaderCategory> categories,
    List<WaitlistEntry> allWaitlist = const [],
    List<CarryForwardRecord> carryForwards = const [],
  }) {
    final csv = buildFullSessionCsv(
      book: book,
      session: session,
      allReaders: allReaders,
      categories: categories,
      allWaitlist: allWaitlist,
      carryForwards: carryForwards,
    );
    final fileName = buildSessionFileName(session: session);
    return _saveCsv(
      csv: csv,
      fileName: fileName,
      dialogTitle: 'Export ${session.name} All Days CSV',
    );
  }
}

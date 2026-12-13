// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/category_colors.dart';
import '../core/utils/app_logger.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/book.dart';
import '../models/day_configuration.dart';
import '../models/day_status.dart';
import '../models/reader.dart';
import '../models/reading_session.dart';
import '../models/user_profile.dart';
import '../services/csv_export_service.dart';
import '../services/data_service.dart';
import 'create_session_screen.dart';
import 'reader_assignment_screen.dart';

class DayPlanningScreen extends StatefulWidget {
  final ReadingSession session;
  final Book book;
  final UserProfile userProfile;
  final bool isReadOnly;
  final CsvExportService? csvExportService;

  const DayPlanningScreen({
    super.key,
    required this.session,
    required this.book,
    required this.userProfile,
    this.isReadOnly = false,
    this.csvExportService,
  });

  @override
  State<DayPlanningScreen> createState() => _DayPlanningScreenState();
}

class _DayPlanningScreenState extends State<DayPlanningScreen> {
  final DataService _dataService = DataService();
  late final CsvExportService _csvExportService =
      widget.csvExportService ?? CsvExportService();
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');

  late ReadingSession _session;
  List<DayStatus> _dayStatuses = [];
  List<DayConfiguration> _dayConfigs = [];
  List<Reader> _sessionReaders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _loadDayStatuses();
  }

  Future<void> _loadDayStatuses() async {
    try {
      final sessions = await _dataService.getAllReadingSessions();
      final latestSession =
          sessions.where((s) => s.id == _session.id).firstOrNull;
      final statuses = await _dataService.loadDayStatuses(
        _session.id,
        widget.book.totalDays,
      );
      final sessionReaders = await _dataService.loadSessionReaders(_session.id);

      // Ensure readersCount matches persisted session readers
      final syncedStatuses = statuses.map((status) {
        final count = sessionReaders
            .where((r) => r.dayNumber == status.dayNumber)
            .length;
        return status.readersCount == count
            ? status
            : status.copyWith(readersCount: count);
      }).toList();

      // Load session-specific day configurations (not book defaults)
      final configs = await _dataService.loadSessionDayConfig(_session.id) ??
          await _dataService.loadDayConfigurations(
            widget.book.id,
            widget.book.totalDays,
          );

      if (!mounted) return;
      setState(() {
        if (latestSession != null) {
          _session = latestSession;
        }
        _dayStatuses = syncedStatuses;
        _dayConfigs = configs;
        _sessionReaders = sessionReaders;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load day statuses', e, stackTrace);
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load day schedule: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _toggleDayStatus(DayStatus dayStatus) async {
    if (widget.isReadOnly) return;
    try {
      if (dayStatus.isDone) {
        final updated = dayStatus.copyWith(isDone: false);
        await _dataService.saveDayStatuses(
          _session.id,
          _updateStatus(updated),
        );
        await _loadDayStatuses();
      } else {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Mark Day as Done?'),
            content: Text(
              'Mark Day ${dayStatus.dayNumber} as completed?\n\nNo further reader assignments will be allowed for this day.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Mark as Done'),
              ),
            ],
          ),
        );

        if (confirmed == true) {
          final updated = dayStatus.copyWith(isDone: true);
          await _dataService.saveDayStatuses(
            _session.id,
            _updateStatus(updated),
          );
          await _loadDayStatuses();

          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Day ${dayStatus.dayNumber} marked as done'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      AppLogger.error('Failed to update day status', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update day status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  List<DayStatus> _updateStatus(DayStatus updated) {
    return _dayStatuses
        .map((s) => s.dayNumber == updated.dayNumber ? updated : s)
        .toList();
  }

  Future<void> _exportSingleDayCsv(DayStatus dayStatus) async {
    try {
      final categories =
          await _dataService.loadSessionCategories(_session.id) ??
              await _dataService.loadCategories(widget.book.id);
      final dayReaders = _sessionReaders
          .where((r) => r.dayNumber == dayStatus.dayNumber)
          .toList();

      final result = await _csvExportService.exportDayCsv(
        book: widget.book,
        session: _session,
        dayNumber: dayStatus.dayNumber,
        dayReaders: dayReaders,
        categories: categories,
      );

      if (!mounted || !result.didExport) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Day ${dayStatus.dayNumber} CSV exported'),
            backgroundColor: Colors.green,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to export Day ${dayStatus.dayNumber} CSV', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to export CSV: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _exportAllDaysCsv() async {
    try {
      final categories =
          await _dataService.loadSessionCategories(_session.id) ??
              await _dataService.loadCategories(widget.book.id);

      final result = await _csvExportService.exportFullSessionCsv(
        book: widget.book,
        session: _session,
        allReaders: _sessionReaders,
        categories: categories,
      );

      if (!mounted || !result.didExport) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('All ${widget.book.totalDays} days CSV exported'),
            backgroundColor: Colors.green,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to export full session CSV', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to export CSV: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _editSession() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreateSessionScreen(
          userProfile: widget.userProfile,
          selectedBook: widget.book,
          editSession: _session,
        ),
      ),
    );

    if (result == true && mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final sessionColor = CategoryColors.parseHex(_session.colorCode);
    final isCanonicalBook = BhagavatamSchedule.isCanonicalBook(widget.book.id);
    final schedule = isCanonicalBook
        ? BhagavatamSchedule.getSchedule(
            includeMahatmyam: _session.includeMahatmyam,
          )
        : const <SaptahamDaySchedule>[];
    final totalScheduleAdhyayams =
        schedule.fold<int>(0, (sum, d) => sum + d.totalAdhyayams);
    final totalScheduleSlokas =
        schedule.fold<int>(0, (sum, d) => sum + d.totalSlokas);
    final totalAssignedAdhyayams = _sessionReaders.length;
    final totalAssignedSlokas =
        _sessionReaders.fold<int>(0, (sum, r) => sum + r.effectiveLines);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _session.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18),
            ),
            Text(
              widget.book.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            key: const Key('export_all_days_csv_button'),
            icon: const Icon(Icons.download),
            onPressed: _exportAllDaysCsv,
            tooltip: 'Export All Days CSV',
          ),
          if (!widget.isReadOnly)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: _editSession,
              tooltip: 'Edit Session',
            ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: widget.book.backgroundImage != null
            ? BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(widget.book.backgroundImage!),
                  fit: BoxFit.cover,
                  opacity: 0.35,
                ),
              )
            : null,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              children: [
                // Session Info Header
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      sessionColor.withValues(alpha: 0.16),
                      Colors.white.withValues(alpha: 0.92),
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border(
                      bottom: BorderSide(
                        color: sessionColor,
                        width: 3,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 16,
                            color: Colors.grey.shade700,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${_dateFormat.format(_session.startDate)} - ${_dateFormat.format(_session.endDate)}',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (isCanonicalBook) ...[
                        Text(
                          'Total Progress: $totalAssignedAdhyayams / $totalScheduleAdhyayams Adhyayams ($totalAssignedSlokas / $totalScheduleSlokas slokas)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        if (_session.includeMahatmyam) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Includes Mahatmyam (Ch 1–6) on Day 1',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                      ],
                      Text(
                        widget.isReadOnly
                            ? 'Completed session (read-only) — select a day to view readers'
                            : 'Select a day to assign readers',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),

                // Days List
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _dayStatuses.length,
                    itemBuilder: (context, index) {
                      final dayStatus = _dayStatuses[index];
                      final dayConfig = index < _dayConfigs.length
                          ? _dayConfigs[index]
                          : DayConfiguration(
                              dayNumber: dayStatus.dayNumber,
                              maxLines: AppConstants.defaultMaxLinesPerDay,
                            );
                      final dayReadOnly = widget.isReadOnly || dayStatus.isDone;
                      final daySchedule =
                          isCanonicalBook && index < schedule.length
                              ? schedule[index]
                              : null;
                      final dayReaders = _sessionReaders
                          .where((r) => r.dayNumber == dayStatus.dayNumber)
                          .toList();
                      final dayAssignedSlokas = dayReaders.fold<int>(
                        0,
                        (sum, r) => sum + r.effectiveLines,
                      );

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: dayStatus.isDone ? 4 : 2,
                        color: dayStatus.isDone
                            ? Colors.green.shade50.withValues(alpha: 0.90)
                            : Colors.white.withValues(alpha: 0.90),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            border: Border(
                              left: BorderSide(
                                color: dayStatus.isDone
                                    ? Colors.green
                                    : sessionColor,
                                width: 4,
                              ),
                            ),
                          ),
                          child: InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ReaderAssignmentScreen(
                                    book: widget.book,
                                    userProfile: widget.userProfile,
                                    session: _session,
                                    selectedDay: dayStatus.dayNumber,
                                    isReadOnly: dayReadOnly,
                                    csvExportService: widget.csvExportService,
                                  ),
                                ),
                              ).then((_) => _loadDayStatuses());
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 56,
                                      minHeight: 56,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: dayStatus.isDone
                                          ? Colors.green
                                          : sessionColor.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (dayStatus.isDone)
                                          const Icon(
                                            Icons.check_circle,
                                            color: Colors.white,
                                            size: 22,
                                          )
                                        else
                                          const Text(
                                            'Day',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        Text(
                                          '${dayStatus.dayNumber}',
                                          style: TextStyle(
                                            fontSize:
                                                dayStatus.isDone ? 16 : 20,
                                            fontWeight: FontWeight.bold,
                                            color: dayStatus.isDone
                                                ? Colors.white
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Day ${dayStatus.dayNumber}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18,
                                            color: dayStatus.isDone
                                                ? Colors.green.shade900
                                                : null,
                                          ),
                                        ),
                                        if (daySchedule != null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            daySchedule.milestoneTitle,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.grey.shade800,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            daySchedule.skandhamSummary,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            '${dayReaders.length} / ${daySchedule.totalAdhyayams} Adhyayams assigned • $dayAssignedSlokas / ${daySchedule.totalSlokas} slokas',
                                            style:
                                                const TextStyle(fontSize: 12),
                                          ),
                                          const SizedBox(height: 4),
                                          LinearProgressIndicator(
                                            value: daySchedule.totalAdhyayams >
                                                    0
                                                ? (dayReaders.length /
                                                        daySchedule
                                                            .totalAdhyayams)
                                                    .clamp(0.0, 1.0)
                                                : 0.0,
                                            backgroundColor:
                                                Colors.grey.shade300,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                              dayStatus.isDone
                                                  ? Colors.green
                                                  : sessionColor,
                                            ),
                                          ),
                                        ] else ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            'Limits: ${dayConfig.maxLines} slokas, ${dayConfig.maxParagraphs} ¶, ${dayConfig.maxChapters} ch',
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${dayStatus.readersCount} reader${dayStatus.readersCount == 1 ? '' : 's'} assigned',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                        ],
                                        if (dayStatus.isDone) ...[
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.check_circle,
                                                size: 16,
                                                color: Colors.green.shade700,
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  'Completed',
                                                  style: TextStyle(
                                                    color:
                                                        Colors.green.shade700,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        key: Key(
                                          'export_day_${dayStatus.dayNumber}_csv_button',
                                        ),
                                        icon: const Icon(
                                          Icons.download_outlined,
                                          size: 22,
                                        ),
                                        constraints: const BoxConstraints(
                                          minWidth: 48,
                                          minHeight: 48,
                                        ),
                                        onPressed: () =>
                                            _exportSingleDayCsv(dayStatus),
                                        tooltip:
                                            'Export Day ${dayStatus.dayNumber} CSV',
                                      ),
                                      if (!widget.isReadOnly)
                                        IconButton(
                                          icon: Icon(
                                            dayStatus.isDone
                                                ? Icons.undo
                                                : Icons.check,
                                            size: 22,
                                            color: dayStatus.isDone
                                                ? Colors.orange
                                                : Colors.green,
                                          ),
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          onPressed: () =>
                                              _toggleDayStatus(dayStatus),
                                          tooltip: dayStatus.isDone
                                              ? 'Unmark as done'
                                              : 'Mark as done',
                                        ),
                                    ],
                                  ),
                                  const Icon(Icons.arrow_forward_ios, size: 16),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

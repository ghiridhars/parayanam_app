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
import '../models/waitlist_entry.dart';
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
  List<WaitlistEntry> _sessionWaitlist = [];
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
      final effectiveSession = latestSession ?? _session;
      final statuses = await _dataService.loadDayStatuses(
        effectiveSession.id,
        widget.book.totalDays,
        includeMahatmyamDay: effectiveSession.hasSeparateMahatmyamDay,
      );
      final sessionReaders =
          await _dataService.loadSessionReaders(effectiveSession.id);
      final sessionWaitlist =
          await _dataService.loadSessionWaitlist(effectiveSession.id);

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
      final configs =
          await _dataService.loadSessionDayConfig(effectiveSession.id) ??
              await _dataService.loadDayConfigurations(
                widget.book.id,
                widget.book.totalDays,
              );

      if (!mounted) return;
      setState(() {
        _session = effectiveSession;
        _dayStatuses = syncedStatuses;
        _dayConfigs = configs;
        _sessionReaders = sessionReaders;
        _sessionWaitlist = sessionWaitlist;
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
              'Mark ${BhagavatamSchedule.dayLabel(dayStatus.dayNumber)} as completed?\n\nNo further reader assignments will be allowed for this day.',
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
      final dayWaitlist = _sessionWaitlist
          .where((w) => w.dayNumber == dayStatus.dayNumber)
          .toList();

      final result = await _csvExportService.exportDayCsv(
        book: widget.book,
        session: _session,
        dayNumber: dayStatus.dayNumber,
        dayReaders: dayReaders,
        categories: categories,
        dayWaitlist: dayWaitlist,
      );

      if (!mounted || !result.didExport) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${BhagavatamSchedule.dayLabel(dayStatus.dayNumber)} CSV exported',
            ),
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
        allWaitlist: _sessionWaitlist,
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

  void _openDay(int dayNumber) {
    final dayStatus =
        _dayStatuses.where((s) => s.dayNumber == dayNumber).firstOrNull;
    final dayReadOnly = widget.isReadOnly || (dayStatus?.isDone ?? false);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReaderAssignmentScreen(
          book: widget.book,
          userProfile: widget.userProfile,
          session: _session,
          selectedDay: dayNumber,
          isReadOnly: dayReadOnly,
          csvExportService: widget.csvExportService,
        ),
      ),
    ).then((_) => _loadDayStatuses());
  }

  void _openSessionReaderSearch() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        String query = '';
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final q = query.trim().toLowerCase();
            final matchedReaders = q.isEmpty
                ? _sessionReaders
                : _sessionReaders.where((r) {
                    return r.name.toLowerCase().contains(q) ||
                        r.adhyayamLabel.toLowerCase().contains(q) ||
                        BhagavatamSchedule.dayLabel(r.dayNumber)
                            .toLowerCase()
                            .contains(q);
                  }).toList();
            final matchedWaitlist = q.isEmpty
                ? _sessionWaitlist
                : _sessionWaitlist.where((w) {
                    return w.name.toLowerCase().contains(q) ||
                        BhagavatamSchedule.dayLabel(w.dayNumber)
                            .toLowerCase()
                            .contains(q);
                  }).toList();

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Find Reader Across Session',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            tooltip: 'Close',
                            onPressed: () => Navigator.of(sheetContext).pop(),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: TextField(
                        key: const Key('session_search_field'),
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: 'Search by reader name or chapter...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () =>
                                      setSheetState(() => query = ''),
                                )
                              : null,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (val) => setSheetState(() => query = val),
                      ),
                    ),
                    const Divider(height: 1),
                    Flexible(
                      child: matchedReaders.isEmpty && matchedWaitlist.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'No matching readers found in this session.',
                                style: TextStyle(fontSize: 16),
                              ),
                            )
                          : ListView(
                              shrinkWrap: true,
                              padding: const EdgeInsets.all(12),
                              children: [
                                if (matchedReaders.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 4,
                                    ),
                                    child: Text(
                                      'Assigned (${matchedReaders.length})',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                  ...matchedReaders.map((r) {
                                    final dayText =
                                        BhagavatamSchedule.dayLabel(r.dayNumber);
                                    return Card(
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: r.isSponsorAssignment
                                              ? Colors.amber.shade800
                                              : CategoryColors.forId(
                                                  r.categoryId,
                                                ),
                                          child: Text(
                                            r.categoryId,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        title: Text(
                                          r.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '$dayText • ${r.adhyayamLabel} (${r.effectiveLines} slokas)',
                                        ),
                                        trailing: const Icon(
                                          Icons.arrow_forward_ios,
                                          size: 16,
                                        ),
                                        onTap: () {
                                          Navigator.of(sheetContext).pop();
                                          _openDay(r.dayNumber);
                                        },
                                      ),
                                    );
                                  }),
                                ],
                                if (matchedWaitlist.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      4,
                                      10,
                                      4,
                                      4,
                                    ),
                                    child: Text(
                                      'Waitlisted (${matchedWaitlist.length})',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.deepPurple.shade700,
                                      ),
                                    ),
                                  ),
                                  ...matchedWaitlist.map((w) {
                                    final dayText =
                                        BhagavatamSchedule.dayLabel(w.dayNumber);
                                    return Card(
                                      child: ListTile(
                                        leading: const CircleAvatar(
                                          backgroundColor: Colors.deepPurple,
                                          child: Icon(
                                            Icons.hourglass_top,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                        title: Text(
                                          w.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '$dayText • Waitlisted${w.preferredCategoryId != null ? ' (Prefers ${w.preferredCategoryId})' : ''}',
                                        ),
                                        trailing: const Icon(
                                          Icons.arrow_forward_ios,
                                          size: 16,
                                        ),
                                        onTap: () {
                                          Navigator.of(sheetContext).pop();
                                          _openDay(w.dayNumber);
                                        },
                                      ),
                                    );
                                  }),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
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
            separateMahatmyamDay: _session.separateMahatmyamDay,
          )
        : const <SaptahamDaySchedule>[];
    final scheduleByDay = {for (final d in schedule) d.dayNumber: d};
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
            key: const Key('session_search_button'),
            icon: const Icon(Icons.search),
            onPressed: _openSessionReaderSearch,
            tooltip: 'Find Reader',
          ),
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
            constraints: const BoxConstraints(maxWidth: 880),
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
                            _session.hasSeparateMahatmyamDay
                                ? 'Includes Mahatmyam Eve on ${_dateFormat.format(_session.dateForDay(0))} (Bulk assign enabled)'
                                : 'Includes Mahatmyam (Ch 1–6) on Day 1',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        if (_sessionWaitlist.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Waitlist: ${_sessionWaitlist.length} reader${_sessionWaitlist.length == 1 ? '' : 's'} queued across session',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.deepPurple.shade700,
                              fontWeight: FontWeight.w600,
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
                      final isMahatmyamEve = dayStatus.dayNumber ==
                          BhagavatamSchedule.mahatmyamDayNumber;
                      final dayConfig = _dayConfigs
                              .where((c) => c.dayNumber == dayStatus.dayNumber)
                              .firstOrNull ??
                          DayConfiguration(
                            dayNumber: dayStatus.dayNumber,
                            maxLines: AppConstants.defaultMaxLinesPerDay,
                          );
                      final daySchedule = isCanonicalBook
                          ? scheduleByDay[dayStatus.dayNumber]
                          : null;
                      final dayReaders = _sessionReaders
                          .where((r) => r.dayNumber == dayStatus.dayNumber)
                          .toList();
                      final dayWaitlistCount = _sessionWaitlist
                          .where((w) => w.dayNumber == dayStatus.dayNumber)
                          .length;
                      final dayAssignedSlokas = dayReaders.fold<int>(
                        0,
                        (sum, r) => sum + r.effectiveLines,
                      );
                      final accentColor = isMahatmyamEve
                          ? Colors.amber.shade800
                          : sessionColor;

                      return Card(
                        key: ValueKey('day_card_${dayStatus.dayNumber}'),
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: dayStatus.isDone ? 4 : 2,
                        color: dayStatus.isDone
                            ? Colors.green.shade50.withValues(alpha: 0.90)
                            : (isMahatmyamEve
                                ? Colors.amber.shade50.withValues(alpha: 0.94)
                                : Colors.white.withValues(alpha: 0.90)),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            border: Border(
                              left: BorderSide(
                                color: dayStatus.isDone
                                    ? Colors.green
                                    : accentColor,
                                width: 4,
                              ),
                            ),
                          ),
                          child: InkWell(
                            onTap: () => _openDay(dayStatus.dayNumber),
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
                                          : accentColor.withValues(alpha: 0.2),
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
                                          Text(
                                            isMahatmyamEve ? 'Prev' : 'Day',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        Text(
                                          isMahatmyamEve
                                              ? 'Eve'
                                              : '${dayStatus.dayNumber}',
                                          style: TextStyle(
                                            fontSize: isMahatmyamEve
                                                ? 15
                                                : (dayStatus.isDone ? 16 : 20),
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
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              BhagavatamSchedule.dayLabel(
                                                dayStatus.dayNumber,
                                              ),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 18,
                                                color: dayStatus.isDone
                                                    ? Colors.green.shade900
                                                    : null,
                                              ),
                                            ),
                                            Text(
                                              _dateFormat.format(
                                                _session.dateForDay(
                                                  dayStatus.dayNumber,
                                                ),
                                              ),
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                            if (dayWaitlistCount > 0)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.deepPurple
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  '$dayWaitlistCount waiting',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors
                                                        .deepPurple.shade800,
                                                  ),
                                                ),
                                              ),
                                          ],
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
                                            'Export ${BhagavatamSchedule.dayLabel(dayStatus.dayNumber)} CSV',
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

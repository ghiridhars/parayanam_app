// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/theme/category_colors.dart';
import '../core/utils/app_logger.dart';
import '../core/utils/validators.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/book.dart';
import '../models/carry_forward_record.dart';
import '../models/day_configuration.dart';
import '../models/reader.dart';
import '../models/reader_category.dart';
import '../models/reading_session.dart';
import '../models/saved_reader.dart';
import '../models/user_profile.dart';
import '../models/waitlist_entry.dart';
import '../services/csv_export_service.dart';
import '../services/data_service.dart';
import '../widgets/adhyayam_tile.dart';
import '../widgets/assign_reader_form.dart';
import '../widgets/carry_forward_dialog.dart';
import '../widgets/legacy_assignment_view.dart';
import '../widgets/mahatmyam_bulk_assign_form.dart';
import '../widgets/quick_assign_dialog.dart';
import '../widgets/waitlist_panel.dart';

class ReaderAssignmentScreen extends StatefulWidget {
  final Book book;
  final UserProfile userProfile;
  final ReadingSession? session;
  final int selectedDay;
  final bool isReadOnly;
  final CsvExportService? csvExportService;

  const ReaderAssignmentScreen({
    super.key,
    required this.book,
    required this.userProfile,
    this.session,
    required this.selectedDay,
    this.isReadOnly = false,
    this.csvExportService,
  });

  @override
  State<ReaderAssignmentScreen> createState() => _ReaderAssignmentScreenState();
}

enum _AdhyayamFilter { all, open, assigned, important }

enum _DayViewTab { schedule, waitlist }

class _ReaderAssignmentScreenState extends State<ReaderAssignmentScreen> {
  static const double _wideBreakpoint = 1080;
  static const double _wideMaxWidth = 1380;
  static const double _narrowMaxWidth = 920;
  static const double _wideLeftPaneWidth = 420;

  final DataService _dataService = DataService();
  late final CsvExportService _csvExportService =
      widget.csvExportService ?? CsvExportService();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey<FormFieldState<String>> _categoryFieldKey =
      GlobalKey<FormFieldState<String>>();

  ReadingSession? _session;
  List<Reader> _allReaders = [];
  List<Reader> _readers = [];
  List<WaitlistEntry> _dayWaitlist = [];
  List<SavedReader> _savedReaders = [];
  List<CarryForwardRecord> _carryForwards = [];
  List<ReaderCategory> _categories = [];
  List<DayConfiguration> _dayConfigs = [];
  int _currentLine = 1;
  int _currentParagraph = 1;
  int _currentChapter = 1;
  late int _currentDay;
  bool _isCurrentDayDone = false;
  String? _selectedCategoryId;
  String? _suggestedAdhyayamId;
  _AdhyayamFilter _filter = _AdhyayamFilter.all;
  _DayViewTab _activeTab = _DayViewTab.schedule;
  bool _showSearchBar = false;
  String _searchQuery = '';
  Set<String> _bulkSelectedIds = {};
  bool _isLoading = true;

  // Cached per-day canonical schedule lookup (updated only when data changes)
  SaptahamDaySchedule? _cachedDaySchedule;
  Map<String, Reader> _assignedByAdhyayamId = const {};
  List<AdhyayamEntry> _unassignedAdhyayams = const [];
  Map<String, TimelineRulerSlot> _timelineRulerSlots = const {};

  Map<String, TimelineRulerSlot> get _effectiveRulerSlots =>
      _cachedDaySchedule != null
          ? _timelineRulerSlots
          : _daySchedule.buildTimelineRulerSlots();

  bool get _isCanonicalBook =>
      BhagavatamSchedule.isCanonicalBook(widget.book.id);

  bool get _isMahatmyamDay =>
      _isCanonicalBook &&
      _currentDay == BhagavatamSchedule.mahatmyamDayNumber;

  bool get _effectiveReadOnly => widget.isReadOnly || _isCurrentDayDone;

  int? get _nextDayNumber => _session == null || !_isCanonicalBook
      ? null
      : BhagavatamSchedule.nextDayInSession(
          _currentDay,
          totalDays: widget.book.totalDays,
          hasSeparateMahatmyamDay: _session!.hasSeparateMahatmyamDay,
        );

  SaptahamDaySchedule get _daySchedule =>
      _cachedDaySchedule ??
      BhagavatamSchedule.resolveEffectiveDaySchedule(
        _currentDay,
        includeMahatmyam: _session?.includeMahatmyam ?? false,
        separateMahatmyamDay: _session?.separateMahatmyamDay ?? false,
        carryForwards: _carryForwards,
      );

  int get _openCount => _unassignedAdhyayams.length;
  int get _assignedCount => _daySchedule.totalAdhyayams - _openCount;
  int get _importantCount =>
      _daySchedule.adhyayams.where((a) => a.isImportant).length;
  bool get _hasSponsorOnDay =>
      _readers.any((r) => r.isSponsorAssignment);

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _currentDay = widget.selectedDay.clamp(0, widget.book.totalDays);
    _loadData();
  }

  ({int line, int paragraph, int chapter}) _computeNextStartingPositions(
    List<Reader> allReaders,
    int dayNumber,
  ) {
    final readersUpToDay =
        allReaders.where((r) => r.dayNumber <= dayNumber).toList();
    if (readersUpToDay.isEmpty) {
      return (line: 1, paragraph: 1, chapter: 1);
    }

    final maxLine =
        readersUpToDay.map((r) => r.endLine).reduce((a, b) => a > b ? a : b);
    final maxParagraph = readersUpToDay
        .map((r) => r.endParagraph)
        .reduce((a, b) => a > b ? a : b);
    final maxChapter = readersUpToDay
        .map((r) => r.endChapter)
        .reduce((a, b) => a > b ? a : b);

    return (
      line: maxLine + 1,
      paragraph: maxParagraph + 1,
      chapter: maxChapter + 1,
    );
  }

  void _rebuildCanonicalCaches(List<Reader> readersForDay) {
    if (!_isCanonicalBook) return;
    final schedule = BhagavatamSchedule.resolveEffectiveDaySchedule(
      _currentDay,
      includeMahatmyam: _session?.includeMahatmyam ?? false,
      separateMahatmyamDay: _session?.separateMahatmyamDay ?? false,
      carryForwards: _carryForwards,
    );
    final assigned = <String, Reader>{
      for (final r in readersForDay)
        if (r.adhyayamId != null) r.adhyayamId!: r,
    };
    final unassigned = schedule.adhyayams
        .where((a) => !assigned.containsKey(a.id))
        .toList(growable: false);

    _cachedDaySchedule = schedule;
    _assignedByAdhyayamId = assigned;
    _unassignedAdhyayams = unassigned;
    _timelineRulerSlots = schedule.buildTimelineRulerSlots();
    final openIds = unassigned.map((e) => e.id).toSet();
    _bulkSelectedIds = _bulkSelectedIds.intersection(openIds);
  }

  Future<void> _loadData() async {
    try {
      ReadingSession? latestSession = _session;
      if (_session != null) {
        final sessions = await _dataService.getAllReadingSessions();
        latestSession = sessions
                .where((s) => s.id == _session!.id)
                .firstOrNull ??
            _session;
      }

      final allReaders = latestSession != null
          ? await _dataService.loadSessionReaders(latestSession.id)
          : await _dataService.loadReaders(widget.book.id);

      final List<ReaderCategory> categories;
      if (latestSession != null) {
        categories = await _dataService.loadSessionCategories(latestSession.id) ??
            await _dataService.loadCategories(widget.book.id);
      } else {
        categories = await _dataService.loadCategories(widget.book.id);
      }

      bool isDayDone = false;
      List<WaitlistEntry> dayWaitlist = const [];
      List<CarryForwardRecord> carryForwards = const [];
      if (latestSession != null) {
        final statuses = await _dataService.loadDayStatuses(
          latestSession.id,
          widget.book.totalDays,
          includeMahatmyamDay: latestSession.hasSeparateMahatmyamDay,
        );
        isDayDone = statuses
                .where((s) => s.dayNumber == _currentDay)
                .firstOrNull
                ?.isDone ??
            false;
        final allWaitlist =
            await _dataService.loadSessionWaitlist(latestSession.id);
        dayWaitlist = allWaitlist
            .where((w) => w.dayNumber == _currentDay)
            .toList(growable: false);
        carryForwards =
            await _dataService.loadSessionCarryForwards(latestSession.id);
      }
      final savedReaders = await _dataService.loadSavedReaders(
        sessionId: latestSession?.id,
        bookId: widget.book.id,
      );

      List<DayConfiguration> dayConfigs = const [];
      ({int line, int paragraph, int chapter}) next =
          (line: 1, paragraph: 1, chapter: 1);
      if (!_isCanonicalBook) {
        dayConfigs = latestSession != null
            ? (await _dataService.loadSessionDayConfig(latestSession.id) ??
                await _dataService.loadDayConfigurations(
                  widget.book.id,
                  widget.book.totalDays,
                ))
            : await _dataService.loadDayConfigurations(
                widget.book.id,
                widget.book.totalDays,
              );
        next = _computeNextStartingPositions(allReaders, _currentDay);
      }

      final readersForDay =
          allReaders.where((r) => r.dayNumber == _currentDay).toList();

      if (!mounted) return;
      setState(() {
        _session = latestSession;
        _allReaders = allReaders;
        _readers = readersForDay;
        _dayWaitlist = dayWaitlist;
        _savedReaders = savedReaders;
        _carryForwards = carryForwards;
        _categories = categories;
        _isCurrentDayDone = isDayDone;
        _dayConfigs = dayConfigs;
        _currentLine = next.line;
        _currentParagraph = next.paragraph;
        _currentChapter = next.chapter;
        _rebuildCanonicalCaches(readersForDay);
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load reader assignment data', e, stackTrace);
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load readers: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _addLegacyReader() async {
    if (_effectiveReadOnly) return;

    final trimmedName = _nameController.text.trim();
    final nameError = Validators.readerName(trimmedName);
    if (nameError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(nameError)),
      );
      return;
    }

    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category')),
      );
      return;
    }

    final category = _categories.firstWhere(
      (c) => c.id == _selectedCategoryId,
      orElse: () => _categories.first,
    );

    while (_currentDay <= _dayConfigs.length) {
      final dayConfig = _dayConfigs[_currentDay - 1];

      int totalLines = 0;
      int totalParagraphs = 0;
      int totalChapters = 0;
      for (final reader
          in _allReaders.where((r) => r.dayNumber == _currentDay)) {
        totalLines += reader.totalLines;
        totalParagraphs += reader.totalParagraphs;
        totalChapters += reader.totalChapters;
      }

      final exceedsLimit = (totalLines + category.lineCount) > dayConfig.maxLines ||
          (totalParagraphs + category.paragraphCount) > dayConfig.maxParagraphs ||
          (totalChapters + category.chapterCount) > dayConfig.maxChapters;

      if (!exceedsLimit) break;
      if (!mounted) return;

      if (_currentDay >= widget.book.totalDays) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Final Day Limit Reached'),
            content: Text(
              'Adding this reader would exceed Day $_currentDay limits:\n'
              'Slokas: ${dayConfig.maxLines}\n'
              'Paragraphs: ${dayConfig.maxParagraphs}\n'
              'Chapters: ${dayConfig.maxChapters}\n\n'
              'This is the final day (${widget.book.totalDays}) of ${widget.book.displayName}.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }

      final shouldContinue = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Day Limit Reached'),
          content: Text(
            'Adding this reader would exceed Day $_currentDay limits:\n'
            'Slokas: ${dayConfig.maxLines}\n'
            'Paragraphs: ${dayConfig.maxParagraphs}\n'
            'Chapters: ${dayConfig.maxChapters}\n\n'
            'Do you want to move to Day ${_currentDay + 1}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Next Day'),
            ),
          ],
        ),
      );

      if (shouldContinue != true) return;

      final nextDay = _currentDay + 1;
      if (_session != null) {
        final statuses = await _dataService.loadDayStatuses(
          _session!.id,
          widget.book.totalDays,
        );
        final nextDone = statuses
                .where((s) => s.dayNumber == nextDay)
                .firstOrNull
                ?.isDone ??
            false;
        if (nextDone) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Day $nextDay is already marked as completed.'),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }
      }

      final nextPos = _computeNextStartingPositions(_allReaders, nextDay);
      if (!mounted) return;
      setState(() {
        _currentDay = nextDay;
        _readers = _allReaders.where((r) => r.dayNumber == _currentDay).toList();
        _currentLine = nextPos.line;
        _currentParagraph = nextPos.paragraph;
        _currentChapter = nextPos.chapter;
      });
      await _dataService.setCurrentDay(widget.book.id, _currentDay);
    }

    try {
      final reader = Reader(
        id: '${DateTime.now().microsecondsSinceEpoch}-${_allReaders.length}',
        name: trimmedName,
        categoryId: category.id,
        punchInTime: DateTime.now(),
        startLine: _currentLine,
        endLine: _currentLine + category.lineCount - 1,
        startParagraph: _currentParagraph,
        endParagraph: _currentParagraph + category.paragraphCount - 1,
        startChapter: _currentChapter,
        endChapter: _currentChapter + category.chapterCount - 1,
        bookId: widget.book.id,
        dayNumber: _currentDay,
        sessionId: _session?.id,
      );

      if (_session != null) {
        _session = await _dataService.addReaderToSession(
          _session!,
          reader,
          totalDays: widget.book.totalDays,
        );
      } else {
        await _dataService.addReader(reader);
      }

      if (!mounted) return;
      _nameController.clear();
      _selectedCategoryId = null;
      _categoryFieldKey.currentState?.reset();

      await _loadData();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${reader.name} assigned (Day ${reader.dayNumber}):\n'
            'Slokas ${reader.startLine}-${reader.endLine}\n'
            'Paragraphs ${reader.startParagraph}-${reader.endParagraph}\n'
            'Chapters ${reader.startChapter}-${reader.endChapter}',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to add legacy reader', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add reader: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _clearAllReaders() async {
    if (_effectiveReadOnly) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Readers?'),
        content: Text(
          _isCanonicalBook
              ? 'This will remove all reader assignments in "${_session?.name ?? widget.book.displayName}" and return all Adhyayams to the unassigned pool. Are you sure?'
              : (_session != null
                  ? 'This will remove all reader assignments in "${_session!.name}" and reset positions to Sloka 1, Paragraph 1, Chapter 1. Are you sure?'
                  : 'This will remove all reader assignments and reset to Day 1, Sloka 1, Paragraph 1, Chapter 1. Are you sure?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear All', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      if (_session != null) {
        _session = await _dataService.clearSessionReaders(
          _session!,
          totalDays: widget.book.totalDays,
        );
      } else {
        await _dataService.clearReaders(widget.book.id);
        await _dataService.setCurrentDay(widget.book.id, 1);
        _currentDay = 1;
      }

      _selectedCategoryId = null;
      _suggestedAdhyayamId = null;
      _categoryFieldKey.currentState?.reset();
      await _loadData();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All readers cleared'),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to clear readers', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to clear readers: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _editReader(AdhyayamEntry entry, Reader currentReader) async {
    if (_effectiveReadOnly || _categories.isEmpty) return;

    final result = await showEditAssignedReaderDialog(
      context,
      entry: entry,
      currentReader: currentReader,
      categories: _categories,
      dayWaitlist: _dayWaitlist,
      savedReaders: _savedReaders,
      onCarryForward: _nextDayNumber != null
          ? () => _openCarryForwardDialog(
                initialSelectedIds: {entry.id},
                initialPartialEntryId: entry.slokaCount >= 2 ? entry.id : null,
              )
          : null,
    );
    if (result == null || !mounted) return;

    try {
      if (result.swappedWaitlistEntryId != null && _session != null) {
        final replacement = Reader.forAdhyayam(
          id: '${DateTime.now().microsecondsSinceEpoch}-${_allReaders.length}',
          name: result.name,
          categoryId: result.category.id,
          punchInTime: DateTime.now(),
          bookId: widget.book.id,
          dayNumber: _currentDay,
          sessionId: _session!.id,
          entry: entry,
          isSponsorAssignment: result.isSponsorAssignment,
        );
        _session = await _dataService.swapReaderWithWaitlistEntry(
          session: _session!,
          existingReaderId: currentReader.id,
          waitlistEntryId: result.swappedWaitlistEntryId!,
          replacementReader: replacement,
          totalDays: widget.book.totalDays,
        );
        if (!result.isSponsorAssignment) {
          await _dataService.upsertSavedReader(
            sessionId: _session?.id,
            bookId: widget.book.id,
            name: replacement.name,
            categoryId: replacement.categoryId,
          );
        }
        await _loadData();
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '${replacement.name} swapped into ${entry.fullTitle} (${entry.slokaCount} slokas)',
              ),
              backgroundColor: Colors.green,
            ),
          );
        return;
      }

      final updated = currentReader.copyWith(
        name: result.name,
        categoryId: result.category.id,
        isSponsorAssignment: result.isSponsorAssignment,
      );
      if (_session != null) {
        _session = await _dataService.updateReaderInSession(
          _session!,
          updated,
          totalDays: widget.book.totalDays,
        );
      } else {
        await _dataService.updateReader(updated);
      }
      if (!result.isSponsorAssignment) {
        await _dataService.upsertSavedReader(
          sessionId: _session?.id,
          bookId: widget.book.id,
          name: updated.name,
          categoryId: updated.categoryId,
        );
      }
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Updated ${entry.fullTitle} to ${updated.name} (${updated.categoryId})',
            ),
            backgroundColor: Colors.green,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to update reader', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update reader: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<String?> _submitWaitlistFromForm(
    String name,
    String? preferredCategoryId,
  ) async {
    if (_effectiveReadOnly) return 'This day is read-only.';
    if (_session == null) return 'Waitlist is only available inside a session.';

    try {
      final entry = WaitlistEntry(
        id: 'wl-${DateTime.now().microsecondsSinceEpoch}-${_dayWaitlist.length}',
        name: name,
        dayNumber: _currentDay,
        preferredCategoryId: preferredCategoryId,
        addedAt: DateTime.now(),
      );
      await _dataService.addSessionWaitlistEntry(_session!.id, entry);
      if (preferredCategoryId != null) {
        await _dataService.upsertSavedReader(
          sessionId: _session?.id,
          bookId: widget.book.id,
          name: name,
          categoryId: preferredCategoryId,
        );
      }
      await _loadData();
      if (!mounted) return null;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${entry.name} added to waitlist'),
            backgroundColor: Colors.deepPurple,
          ),
        );
      return null;
    } catch (e, stackTrace) {
      AppLogger.error('Failed to add to waitlist', e, stackTrace);
      return 'Failed to add to waitlist: $e';
    }
  }

  Future<void> _openCarryForwardDialog({
    Set<String>? initialSelectedIds,
    String? initialPartialEntryId,
    CarryForwardMode initialMode = CarryForwardMode.whole,
  }) async {
    final nextDay = _nextDayNumber;
    if (_effectiveReadOnly || _session == null || nextDay == null) return;

    final result = await showCarryForwardDialog(
      context,
      fromDay: _currentDay,
      toDay: nextDay,
      activeEntries: _daySchedule.adhyayams,
      assignedByAdhyayamId: _assignedByAdhyayamId,
      initialSelectedIds: initialSelectedIds ??
          _unassignedAdhyayams.map((e) => e.id).toSet(),
      initialPartialEntryId: initialPartialEntryId,
      initialMode: initialMode,
    );
    if (result == null || !mounted) return;

    try {
      _session = await _dataService.applyCarryForward(
        session: _session!,
        fromDay: _currentDay,
        toDay: nextDay,
        wholeEntries: result.wholeEntries,
        partialEntry: result.partialEntry,
        lastCompletedSlokaOnFromDay: result.lastCompletedSloka,
        totalDays: widget.book.totalDays,
      );
      await _loadData();
      if (!mounted) return;

      final movedCount =
          result.wholeEntries.length + (result.partialEntry != null ? 1 : 0);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Carried forward $movedCount item${movedCount == 1 ? '' : 's'} to ${BhagavatamSchedule.dayLabel(nextDay)}',
            ),
            backgroundColor: Colors.deepOrange.shade700,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to carry forward', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: Colors.red,
          ),
        );
    }
  }

  Future<void> _undoCarryForward(CarryForwardRecord record) async {
    if (_effectiveReadOnly || _session == null) return;
    try {
      _session = await _dataService.undoCarryForward(
        session: _session!,
        carryForwardId: record.id,
        fromDay: record.fromDay,
        totalDays: widget.book.totalDays,
      );
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Returned carried-forward item back to ${BhagavatamSchedule.dayLabel(_currentDay)}',
            ),
            backgroundColor: Colors.green,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to undo carry-forward', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: Colors.red,
          ),
        );
    }
  }

  Future<void> _openManageSavedReadersDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text('Saved Readers (${_savedReaders.length})'),
            content: SizedBox(
              width: 380,
              child: _savedReaders.isEmpty
                  ? const Text(
                      'No saved readers yet. Readers are automatically saved here as you assign them.',
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _savedReaders.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final saved = _savedReaders[index];
                          final color = CategoryColors.forId(saved.categoryId);
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: color,
                              child: Text(
                                saved.categoryId,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(saved.name),
                            subtitle: Text('Category ${saved.categoryId}'),
                            trailing: IconButton(
                              key: ValueKey(
                                'dialog_delete_saved_${saved.normalizedKey}',
                              ),
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                              tooltip: 'Remove saved reader',
                              onPressed: () async {
                                final updated =
                                    await _dataService.deleteSavedReader(
                                  sessionId: _session?.id,
                                  bookId: widget.book.id,
                                  name: saved.name,
                                );
                                if (!mounted) return;
                                setState(() => _savedReaders = updated);
                                setDialogState(() {});
                              },
                            ),
                          );
                        },
                      ),
                    ),
            ),
            actions: [
              if (_savedReaders.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    await _dataService.clearSavedReaders(
                      sessionId: _session?.id,
                      bookId: widget.book.id,
                    );
                    if (!mounted) return;
                    setState(() => _savedReaders = []);
                    setDialogState(() {});
                  },
                  child: const Text(
                    'Clear All',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteReader(Reader reader) async {
    if (_effectiveReadOnly) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Reader?'),
        content: Text(
          reader.hasAdhyayamAssignment
              ? 'Remove ${reader.name} from the assignment list?\n\n'
                  '${reader.adhyayamLabel} (${reader.effectiveLines} slokas) will be returned to the unassigned pool. Other readers will not be affected.'
              : 'Remove ${reader.name} from the assignment list?\n\n'
                  'Slokas ${reader.startLine}-${reader.endLine}\n'
                  'Paragraphs ${reader.startParagraph}-${reader.endParagraph}\n'
                  'Chapters ${reader.startChapter}-${reader.endChapter}\n\n'
                  'Subsequent readers will be recalculated automatically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      if (_session != null) {
        _session = await _dataService.deleteReaderFromSession(
          _session!,
          reader.id,
          totalDays: widget.book.totalDays,
        );
      } else {
        await _dataService.deleteReader(widget.book.id, reader.id);
      }
      await _loadData();

      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${reader.name} removed'),
            backgroundColor: Colors.red,
          ),
        );

      // 1-tap Waitlist promotion prompt when an Adhyayam is freed and waitlist has readers
      if (_session != null &&
          reader.hasAdhyayamAssignment &&
          _dayWaitlist.isNotEmpty) {
        final freedEntry = _daySchedule.adhyayams
            .where((a) => a.id == reader.adhyayamId)
            .firstOrNull;
        if (freedEntry != null && mounted) {
          final chosenWaitlist = await showPromoteFromWaitlistDialog(
            context,
            entry: freedEntry,
            waitlist: _dayWaitlist,
          );
          if (chosenWaitlist != null && mounted) {
            await _promoteWaitlistToEntry(chosenWaitlist, freedEntry);
          }
        }
      }
    } catch (e, stackTrace) {
      AppLogger.error('Failed to delete reader', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to remove reader: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _exportCurrentDayCsv() async {
    try {
      final result = await _csvExportService.exportDayCsv(
        book: widget.book,
        session: _session,
        dayNumber: _currentDay,
        dayReaders: _readers,
        categories: _categories,
        dayWaitlist: _dayWaitlist,
        carryForwards: _carryForwards,
      );

      if (!mounted || !result.didExport) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${BhagavatamSchedule.dayLabel(_currentDay)} CSV exported'),
            backgroundColor: Colors.green,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to export Day $_currentDay CSV', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to export CSV: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _addToWaitlist() async {
    if (_effectiveReadOnly || _session == null) return;
    final result = await showAddToWaitlistDialog(
      context,
      categories: _categories,
      savedReaders: _savedReaders,
    );
    if (result == null || !mounted) return;

    try {
      final entry = WaitlistEntry(
        id: 'wl-${DateTime.now().microsecondsSinceEpoch}-${_dayWaitlist.length}',
        name: result.name,
        dayNumber: _currentDay,
        preferredCategoryId: result.preferredCategoryId,
        addedAt: DateTime.now(),
      );
      await _dataService.addSessionWaitlistEntry(_session!.id, entry);
      if (result.preferredCategoryId != null) {
        await _dataService.upsertSavedReader(
          sessionId: _session?.id,
          bookId: widget.book.id,
          name: entry.name,
          categoryId: result.preferredCategoryId!,
        );
      }
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${entry.name} added to waitlist'),
            backgroundColor: Colors.deepPurple,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to add to waitlist', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add to waitlist: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _removeFromWaitlist(WaitlistEntry entry) async {
    if (_effectiveReadOnly || _session == null) return;
    try {
      await _dataService.removeSessionWaitlistEntry(_session!.id, entry.id);
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${entry.name} removed from waitlist'),
            backgroundColor: Colors.orange,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to remove waitlist entry', e, stackTrace);
    }
  }

  Future<void> _promoteWaitlistEntryManually(WaitlistEntry entry) async {
    if (_effectiveReadOnly || _session == null || _unassignedAdhyayams.isEmpty) {
      return;
    }
    final chosen = await showPickAdhyayamForWaitlistDialog(
      context,
      entry: entry,
      unassigned: _unassignedAdhyayams,
      categories: _categories,
    );
    if (chosen == null || !mounted) return;
    await _promoteWaitlistToEntry(entry, chosen);
  }

  Future<void> _promoteWaitlistToEntry(
    WaitlistEntry waitlistEntry,
    AdhyayamEntry targetEntry,
  ) async {
    if (_session == null) return;
    try {
      final matchedCat = waitlistEntry.preferredCategoryId != null
          ? _categories
              .where((c) => c.id == waitlistEntry.preferredCategoryId)
              .firstOrNull
          : BhagavatamSchedule.matchCategoryForSlokas(
              targetEntry.slokaCount,
              _categories,
            );
      final categoryId = matchedCat?.id ??
          (_categories.isNotEmpty ? _categories.first.id : 'A');

      final reader = Reader.forAdhyayam(
        id: '${DateTime.now().microsecondsSinceEpoch}-${_allReaders.length}',
        name: waitlistEntry.name,
        categoryId: categoryId,
        punchInTime: DateTime.now(),
        bookId: widget.book.id,
        dayNumber: _currentDay,
        sessionId: _session!.id,
        entry: targetEntry,
      );

      _session = await _dataService.promoteWaitlistEntry(
        session: _session!,
        waitlistEntryId: waitlistEntry.id,
        reader: reader,
        totalDays: widget.book.totalDays,
      );
      await _dataService.upsertSavedReader(
        sessionId: _session?.id,
        bookId: widget.book.id,
        name: reader.name,
        categoryId: reader.categoryId,
      );
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${reader.name} promoted to ${targetEntry.fullTitle} (${targetEntry.slokaCount} slokas)',
            ),
            backgroundColor: Colors.green,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to promote waitlist entry', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to promote reader: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _changeDaySponsor() async {
    if (_effectiveReadOnly || _session == null) return;
    final currentSponsor = _readers
            .where((r) => r.isSponsorAssignment)
            .map((r) => r.name)
            .firstOrNull ??
        _session!.sponsorName ??
        'Sponsor';

    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _ChangeSponsorDialog(
        dayLabel: BhagavatamSchedule.dayLabel(_currentDay),
        initialName: currentSponsor,
      ),
    );

    if (newName == null || !mounted) return;
    final updatedCount = await _dataService.renameDaySponsorReaders(
      _session!,
      dayNumber: _currentDay,
      newSponsorName: newName,
    );
    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Updated $updatedCount sponsor Adhyayam${updatedCount == 1 ? '' : 's'} to $newName',
          ),
          backgroundColor: Colors.green,
        ),
      );
  }

  Future<String?> _bulkAssignAdhyayams({
    required String name,
    required ReaderCategory category,
    required List<AdhyayamEntry> entries,
  }) async {
    if (_effectiveReadOnly) return 'This day is read-only.';
    if (entries.isEmpty) return 'Select at least one Adhyayam.';

    try {
      final now = DateTime.now();
      final newReaders = [
        for (int i = 0; i < entries.length; i++)
          Reader.forAdhyayam(
            id: '${now.microsecondsSinceEpoch}-${_allReaders.length}-$i',
            name: name,
            categoryId: category.id,
            punchInTime: now,
            bookId: widget.book.id,
            dayNumber: _currentDay,
            sessionId: _session?.id,
            entry: entries[i],
          ),
      ];

      if (_session != null) {
        _session = await _dataService.addReadersToSession(
          _session!,
          newReaders,
          totalDays: widget.book.totalDays,
        );
      } else {
        for (final r in newReaders) {
          await _dataService.addReader(r);
        }
      }
      await _dataService.upsertSavedReader(
        sessionId: _session?.id,
        bookId: widget.book.id,
        name: name,
        categoryId: category.id,
      );

      if (!mounted) return null;
      _bulkSelectedIds.clear();
      await _loadData();

      if (!mounted) return null;
      final totalSlokas = entries.fold<int>(0, (s, e) => s + e.slokaCount);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '$name assigned ${entries.length} Adhyayam${entries.length == 1 ? '' : 's'} ($totalSlokas slokas)',
              style: const TextStyle(fontSize: 16),
            ),
            backgroundColor: Colors.green,
          ),
        );
      return null;
    } catch (e, stackTrace) {
      AppLogger.error('Failed to bulk assign Adhyayams', e, stackTrace);
      return 'Failed to assign: $e';
    }
  }

  Future<void> _openBulkAssignSheet() async {
    if (_effectiveReadOnly) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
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
                        'Bulk Assign • Mahatmyam Eve',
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
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: MahatmyamBulkAssignForm(
                    categories: _categories,
                    unassigned: _unassignedAdhyayams,
                    initialSelectedIds: _bulkSelectedIds,
                    savedReaders: _savedReaders,
                    onSubmit: (name, category, entries) async {
                      final err = await _bulkAssignAdhyayams(
                        name: name,
                        category: category,
                        entries: entries,
                      );
                      if (err == null && sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                      return err;
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  double _safeProgress(int used, int max) {
    if (max <= 0) return 1.0;
    return (used / max).clamp(0.0, 1.0);
  }

  void _onSuggestedChanged(String? id) {
    if (!mounted || _suggestedAdhyayamId == id) return;
    setState(() => _suggestedAdhyayamId = id);
  }

  Future<void> _goToNextDay() async {
    if (_currentDay >= widget.book.totalDays) return;
    final nextDay = _currentDay + 1;
    setState(() {
      _currentDay = nextDay;
      _suggestedAdhyayamId = null;
      _filter = _AdhyayamFilter.all;
      _activeTab = _DayViewTab.schedule;
      _bulkSelectedIds.clear();
    });
    if (_session == null) {
      await _dataService.setCurrentDay(widget.book.id, nextDay);
    }
    await _loadData();
  }

  /// Saves a reader against a whole Adhyayam.
  ///
  /// Returns `null` on success, or an error message on failure.
  Future<String?> _assignAdhyayam({
    required String name,
    required ReaderCategory category,
    required AdhyayamEntry entry,
    bool showErrorSnackBar = false,
  }) async {
    if (_effectiveReadOnly) {
      return 'This day is read-only.';
    }

    try {
      final reader = Reader.forAdhyayam(
        id: '${DateTime.now().microsecondsSinceEpoch}-${_allReaders.length}',
        name: name,
        categoryId: category.id,
        punchInTime: DateTime.now(),
        bookId: widget.book.id,
        dayNumber: _currentDay,
        sessionId: _session?.id,
        entry: entry,
      );

      if (_session != null) {
        _session = await _dataService.addReaderToSession(
          _session!,
          reader,
          totalDays: widget.book.totalDays,
        );
      } else {
        await _dataService.addReader(reader);
      }
      await _dataService.upsertSavedReader(
        sessionId: _session?.id,
        bookId: widget.book.id,
        name: name,
        categoryId: category.id,
      );

      if (!mounted) return null;
      _suggestedAdhyayamId = null;
      await _loadData();

      if (!mounted) return null;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${reader.name} assigned (${BhagavatamSchedule.dayLabel(reader.dayNumber)}): '
              '${entry.fullTitle} (${entry.slokaCount} slokas)',
              style: const TextStyle(fontSize: 16),
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      return null;
    } catch (e, stackTrace) {
      AppLogger.error('Failed to assign Adhyayam', e, stackTrace);
      final message = 'Failed to add reader: $e';
      if (showErrorSnackBar && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red,
          ),
        );
      }
      return message;
    }
  }

  Future<void> _onTapOpenAdhyayam(AdhyayamEntry entry) async {
    if (_effectiveReadOnly || _categories.isEmpty) return;

    final derived = BhagavatamSchedule.matchCategoryForSlokas(
      entry.slokaCount,
      _categories,
    );
    final result = await showQuickAssignDialog(
      context,
      entry: entry,
      categories: _categories,
      derivedCategory: derived,
      savedReaders: _savedReaders,
      onCarryForward: _nextDayNumber != null
          ? () => _openCarryForwardDialog(
                initialSelectedIds: {entry.id},
                initialPartialEntryId: entry.slokaCount >= 2 ? entry.id : null,
              )
          : null,
    );
    if (result == null || !mounted) return;

    await _assignAdhyayam(
      name: result.name,
      category: result.category,
      entry: entry,
      showErrorSnackBar: true,
    );
  }

  Future<void> _openAddReaderSheet({bool initialWaitlistMode = false}) async {
    if (_effectiveReadOnly) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        initialWaitlistMode
                            ? 'Add to Waitlist • ${BhagavatamSchedule.dayLabel(_currentDay)}'
                            : 'Add Reader • ${BhagavatamSchedule.dayLabel(_currentDay)}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      iconSize: 28,
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: AssignReaderForm(
                    categories: _categories,
                    unassigned: _unassignedAdhyayams,
                    currentDay: _currentDay,
                    totalDays: widget.book.totalDays,
                    initialWaitlistMode: initialWaitlistMode,
                    savedReaders: _savedReaders,
                    onSelectedAdhyayamChanged: _onSuggestedChanged,
                    onGoToNextDay: () {
                      Navigator.of(sheetContext).pop();
                      _goToNextDay();
                    },
                    onSubmit: (name, category, entry) async {
                      final error = await _assignAdhyayam(
                        name: name,
                        category: category,
                        entry: entry,
                      );
                      if (error == null && sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                      return error;
                    },
                    onSubmitWaitlist: _session == null
                        ? null
                        : (name, preferredCategoryId) async {
                            final error = await _submitWaitlistFromForm(
                              name,
                              preferredCategoryId,
                            );
                            if (error == null && sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                            return error;
                          },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (mounted) {
      setState(() => _suggestedAdhyayamId = null);
    }
  }

  Widget _buildReadOnlyBanner() {
    final dayText = BhagavatamSchedule.dayLabel(_currentDay);
    final message = _isCurrentDayDone
        ? '$dayText is marked as completed (read-only).'
        : 'Viewing $dayText in read-only mode.';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 22, color: Colors.amber.shade900),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 16,
                color: Colors.amber.shade900,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<AdhyayamEntry> _filteredAdhyayams() {
    final all = _daySchedule.adhyayams;
    List<AdhyayamEntry> base;
    switch (_filter) {
      case _AdhyayamFilter.all:
        base = all;
      case _AdhyayamFilter.open:
        base = _unassignedAdhyayams;
      case _AdhyayamFilter.assigned:
        base = all
            .where((a) => _assignedByAdhyayamId.containsKey(a.id))
            .toList(growable: false);
      case _AdhyayamFilter.important:
        base = all.where((a) => a.isImportant).toList(growable: false);
    }

    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return base;

    return base.where((entry) {
      final reader = _assignedByAdhyayamId[entry.id];
      return entry.fullTitle.toLowerCase().contains(q) ||
          (entry.importantTitle?.toLowerCase().contains(q) ?? false) ||
          (reader != null && reader.name.toLowerCase().contains(q)) ||
          '#${entry.orderInDay}'.contains(q);
    }).toList(growable: false);
  }

  List<WaitlistEntry> _filteredWaitlist() {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _dayWaitlist;
    return _dayWaitlist.where((w) {
      return w.name.toLowerCase().contains(q) ||
          (w.preferredCategoryId?.toLowerCase().contains(q) ?? false);
    }).toList(growable: false);
  }

  Widget _buildInlineSearchBar() {
    if (!_showSearchBar) return const SizedBox.shrink();
    return Container(
      color: Colors.white.withValues(alpha: 0.96),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: TextField(
        key: const Key('day_search_field'),
        controller: _searchController,
        autofocus: true,
        decoration: InputDecoration(
          hintText: _activeTab == _DayViewTab.waitlist
              ? 'Search waitlisted readers...'
              : 'Search reader name, chapter, or important title...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  tooltip: 'Clear search',
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (value) => setState(() => _searchQuery = value),
      ),
    );
  }

  Widget _buildTabSwitcher() {
    if (_session == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SegmentedButton<_DayViewTab>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment<_DayViewTab>(
            value: _DayViewTab.schedule,
            label: Text(
              'Schedule (${_daySchedule.totalAdhyayams})',
              key: const Key('tab_schedule'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            icon: const Icon(Icons.menu_book, size: 18),
          ),
          ButtonSegment<_DayViewTab>(
            value: _DayViewTab.waitlist,
            label: Text(
              'Waitlist (${_dayWaitlist.length})',
              key: const Key('tab_waitlist'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            icon: const Icon(Icons.hourglass_top, size: 18),
          ),
        ],
        selected: {_activeTab},
        onSelectionChanged: (selection) {
          setState(() => _activeTab = selection.first);
        },
      ),
    );
  }

  Widget _buildDayHeaderCard({required bool showProgressBar}) {
    final schedule = _daySchedule;
    final usedSlokas =
        _readers.fold<int>(0, (sum, r) => sum + r.effectiveLines);
    final dayPillText = _isMahatmyamDay
        ? 'Mahatmyam Eve'
        : 'Day $_currentDay of ${widget.book.totalDays}';

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      elevation: 3,
      color: _isMahatmyamDay
          ? Colors.amber.shade50.withValues(alpha: 0.96)
          : Colors.white.withValues(alpha: 0.96),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  schedule.milestoneTitle,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _isMahatmyamDay
                        ? Colors.amber.shade800
                        : Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    dayPillText,
                    style: const TextStyle(
                      fontSize: 15,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              schedule.skandhamSummary,
              style: TextStyle(fontSize: 15, color: Colors.grey.shade800),
            ),
            const SizedBox(height: 10),
            Text(
              'Assigned $_assignedCount / ${schedule.totalAdhyayams} Adhyayams • $usedSlokas / ${schedule.totalSlokas} slokas',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            if (showProgressBar) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  minHeight: 10,
                  value: _safeProgress(_assignedCount, schedule.totalAdhyayams),
                  backgroundColor: Colors.grey.shade300,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _openCount == 0 ? Colors.green : Colors.blue,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categories.map((cat) {
                final left = _unassignedAdhyayams
                    .where((a) => cat.matchesSlokaCount(a.slokaCount))
                    .length;
                final color = CategoryColors.forId(cat.id);
                return Container(
                  key: Key('inventory_chip_${cat.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: color.withValues(alpha: 0.47)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Text(
                              cat.id,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${cat.rangeLabel}: $left left',
                          softWrap: true,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileDayCompleteBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green.shade700, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'All Adhyayams for ${BhagavatamSchedule.dayLabel(_currentDay)} have been assigned!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade900,
                  ),
                ),
              ),
            ],
          ),
          if (_currentDay < widget.book.totalDays) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('go_to_next_day_button'),
              onPressed: _goToNextDay,
              icon: const Icon(Icons.arrow_forward),
              label: Text(
                'Go to Day ${_currentDay + 1}',
                style: const TextStyle(fontSize: 18),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    final total = _daySchedule.totalAdhyayams;

    Widget chip(Key key, String label, _AdhyayamFilter value) {
      return ChoiceChip(
        key: key,
        selected: _filter == value,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        labelPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        label: Text(
          label,
          softWrap: true,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        onSelected: (_) => setState(() => _filter = value),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          chip(const Key('filter_all'), 'All ($total)', _AdhyayamFilter.all),
          chip(
            const Key('filter_open'),
            'Open ($_openCount)',
            _AdhyayamFilter.open,
          ),
          chip(
            const Key('filter_assigned'),
            'Assigned ($_assignedCount)',
            _AdhyayamFilter.assigned,
          ),
          if (_importantCount > 0)
            chip(
              const Key('filter_important'),
              '★ Important ($_importantCount)',
              _AdhyayamFilter.important,
            ),
          if (!_effectiveReadOnly &&
              _nextDayNumber != null &&
              _daySchedule.adhyayams.isNotEmpty)
            ActionChip(
              key: const Key('day_carry_forward_button'),
              avatar: Icon(
                Icons.redo_rounded,
                size: 18,
                color: Colors.deepOrange.shade800,
              ),
              label: Text(
                'Carry Forward',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.deepOrange.shade900,
                ),
              ),
              backgroundColor: Colors.deepOrange.shade50,
              side: BorderSide(color: Colors.deepOrange.shade300),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onPressed: () => _openCarryForwardDialog(),
            ),
        ],
      ),
    );
  }

  Widget _buildCarriedOutSummaryCard() {
    final carriedOut = _daySchedule.carriedOutRecords;
    if (carriedOut.isEmpty) return const SizedBox.shrink();

    return Card(
      key: const Key('carried_out_summary_card'),
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      color: Colors.deepOrange.shade50.withValues(alpha: 0.96),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.deepOrange.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.redo_rounded,
                  size: 20,
                  color: Colors.deepOrange.shade800,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Carried Forward (${carriedOut.length})',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.deepOrange.shade900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final rec in carriedOut)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _describeCarryForwardRecord(rec),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (!_effectiveReadOnly)
                      TextButton(
                        key: ValueKey('undo_carry_forward_${rec.id}'),
                        onPressed: () => _undoCarryForward(rec),
                        child: const Text('Undo'),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _describeCarryForwardRecord(CarryForwardRecord rec) {
    final canonical = BhagavatamSchedule.findCanonicalEntry(rec.baseAdhyayamId);
    final title = canonical != null
        ? '${canonical.compactTitle}${rec.isPartial ? ' (${rec.slokaRangeLabel})' : ''}'
        : rec.baseAdhyayamId;
    return '$title (${rec.slokaCount} slokas) → ${BhagavatamSchedule.dayLabel(rec.toDay)}';
  }

  Widget _buildAdhyayamTile(List<AdhyayamEntry> visibleEntries, int index) {
    final entry = visibleEntries[index];
    final reader = _assignedByAdhyayamId[entry.id];
    final allowBulkCheck = _isMahatmyamDay && !_effectiveReadOnly;
    final rulerSlot = _effectiveRulerSlots[entry.id];
    final connectTop = rulerSlot != null &&
        index > 0 &&
        visibleEntries[index - 1].orderInDay == entry.orderInDay - 1;
    final connectBottom = rulerSlot != null &&
        index + 1 < visibleEntries.length &&
        visibleEntries[index + 1].orderInDay == entry.orderInDay + 1;
    final showBandFallback = rulerSlot != null &&
        !connectTop &&
        !connectBottom &&
        visibleEntries.length < _daySchedule.totalAdhyayams;

    return AdhyayamTile(
      key: ValueKey('adhyayam_tile_${entry.id}'),
      entry: entry,
      naturalCategory: BhagavatamSchedule.matchCategoryForSlokas(
        entry.slokaCount,
        _categories,
      ),
      assignedReader: reader,
      isSuggested: reader == null && _suggestedAdhyayamId == entry.id,
      isReadOnly: _effectiveReadOnly,
      selectable: allowBulkCheck,
      selected: _bulkSelectedIds.contains(entry.id),
      timelineRuler: rulerSlot,
      rulerConnectTop: connectTop,
      rulerConnectBottom: connectBottom,
      rulerShowBandFallback: showBandFallback,
      onSelectionChanged: allowBulkCheck
          ? (checked) {
              setState(() {
                final next = Set<String>.from(_bulkSelectedIds);
                if (checked) {
                  next.add(entry.id);
                } else {
                  next.remove(entry.id);
                }
                _bulkSelectedIds = next;
              });
            }
          : null,
      onTap: () => _onTapOpenAdhyayam(entry),
      onEdit: reader == null ? null : () => _editReader(entry, reader),
      onDelete: reader == null ? null : () => _deleteReader(reader),
    );
  }

  Widget _buildEmptyFilterMessage() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Center(
        child: Text(
          _searchQuery.trim().isNotEmpty
              ? 'No matching Adhyayams for "${_searchQuery.trim()}"'
              : 'No Adhyayams in this filter',
          style: const TextStyle(fontSize: 18, color: Colors.black87),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildTopActionBar(BuildContext context) {
    if (_effectiveReadOnly) return const SizedBox.shrink();

    final primary = Theme.of(context).colorScheme.primary;

    if (_isMahatmyamDay) {
      final count = _bulkSelectedIds.length;
      if (_openCount == 0 && _session == null) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(
          children: [
            if (_openCount > 0)
              Expanded(
                flex: 3,
                child: OutlinedButton.icon(
                  key: const Key('top_bulk_assign_button'),
                  onPressed: _openBulkAssignSheet,
                  icon: const Icon(Icons.playlist_add_check, size: 22),
                  label: Text(
                    count > 0 ? 'Assign Selected ($count)' : 'Bulk Assign',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: Colors.amber.shade50,
                    foregroundColor: Colors.amber.shade900,
                    side: BorderSide(color: Colors.amber.shade700, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            if (_openCount > 0 && _session != null) const SizedBox(width: 10),
            if (_session != null)
              Expanded(
                flex: _openCount > 0 ? 2 : 1,
                child: OutlinedButton.icon(
                  key: const Key('top_add_waitlist_button'),
                  onPressed: _addToWaitlist,
                  icon: const Icon(Icons.hourglass_top, size: 20),
                  label: const Text(
                    'Waitlist',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: Colors.deepPurple.shade50,
                    foregroundColor: Colors.deepPurple.shade800,
                    side: const BorderSide(color: Colors.deepPurple, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final waitlistDefault =
        _session != null && (_openCount == 0 || _activeTab == _DayViewTab.waitlist);
    if (_openCount == 0 && _session == null) {
      return const SizedBox.shrink();
    }

    final accentColor = waitlistDefault ? Colors.deepPurple : primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const Key('top_add_reader_button'),
          onPressed: () =>
              _openAddReaderSheet(initialWaitlistMode: waitlistDefault),
          icon: Icon(
            waitlistDefault ? Icons.person_add_alt_1 : Icons.person_add,
            size: 22,
          ),
          label: Text(
            waitlistDefault ? 'Add to Waitlist' : 'Add Reader',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: waitlistDefault
                ? Colors.deepPurple.shade50
                : Colors.white.withValues(alpha: 0.96),
            foregroundColor: accentColor,
            side: BorderSide(color: accentColor, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNarrowCanonical(BuildContext context) {
    final schedule = _daySchedule;
    final entries = _filteredAdhyayams();
    final filteredWaitlist = _filteredWaitlist();
    final extent = 44 + MediaQuery.textScalerOf(context).scale(18) * 1.45;

    return Column(
      children: [
        _buildInlineSearchBar(),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _narrowMaxWidth),
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        if (_effectiveReadOnly) _buildReadOnlyBanner(),
                        _buildTopActionBar(context),
                        _buildDayHeaderCard(showProgressBar: false),
                        if (!_effectiveReadOnly && _openCount == 0)
                          _buildMobileDayCompleteBanner(),
                      ],
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _PinnedSummaryDelegate(
                      extent: extent,
                      title:
                          '${BhagavatamSchedule.dayLabel(_currentDay)} • $_assignedCount / ${schedule.totalAdhyayams} assigned',
                      progress:
                          _safeProgress(_assignedCount, schedule.totalAdhyayams),
                      complete: _openCount == 0,
                    ),
                  ),
                  SliverToBoxAdapter(child: _buildTabSwitcher()),
                  if (_activeTab == _DayViewTab.waitlist)
                    SliverPadding(
                      padding: const EdgeInsets.only(top: 8, bottom: 24),
                      sliver: SliverToBoxAdapter(
                        child: WaitlistListView(
                          entries: filteredWaitlist,
                          hasOpenAdhyayams: _openCount > 0,
                          isReadOnly: _effectiveReadOnly,
                          onAddToWaitlist: () =>
                              _openAddReaderSheet(initialWaitlistMode: true),
                          onPromote: _promoteWaitlistEntryManually,
                          onRemove: _removeFromWaitlist,
                        ),
                      ),
                    )
                  else ...[
                    SliverToBoxAdapter(child: _buildFilterChips()),
                    if (entries.isEmpty)
                      SliverToBoxAdapter(child: _buildEmptyFilterMessage())
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          _daySchedule.carriedOutRecords.isNotEmpty ? 8 : 24,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _buildAdhyayamTile(entries, index),
                            childCount: entries.length,
                          ),
                        ),
                      ),
                    if (_daySchedule.carriedOutRecords.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _buildCarriedOutSummaryCard(),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWideCanonical(BuildContext context) {
    final entries = _filteredAdhyayams();
    final filteredWaitlist = _filteredWaitlist();

    return Column(
      children: [
        _buildInlineSearchBar(),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _wideMaxWidth),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: _wideLeftPaneWidth,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        children: [
                          if (_effectiveReadOnly) _buildReadOnlyBanner(),
                          _buildDayHeaderCard(showProgressBar: true),
                          if (!_effectiveReadOnly)
                            Card(
                              margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                              elevation: 3,
                              color: Colors.white.withValues(alpha: 0.96),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      _isMahatmyamDay
                                          ? 'Bulk Assign (Mahatmyam)'
                                          : 'Add New Reader',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    if (_isMahatmyamDay)
                                      MahatmyamBulkAssignForm(
                                        key: const ValueKey(
                                          'inline_bulk_mahatmyam_form',
                                        ),
                                        categories: _categories,
                                        unassigned: _unassignedAdhyayams,
                                        initialSelectedIds:
                                            Set<String>.unmodifiable(
                                          _bulkSelectedIds,
                                        ),
                                        savedReaders: _savedReaders,
                                        onSubmit: (name, category, entries) =>
                                            _bulkAssignAdhyayams(
                                          name: name,
                                          category: category,
                                          entries: entries,
                                        ),
                                      )
                                    else
                                        AssignReaderForm(
                                          key: ValueKey(
                                            'inline_form_$_currentDay',
                                          ),
                                          categories: _categories,
                                          unassigned: _unassignedAdhyayams,
                                          currentDay: _currentDay,
                                          totalDays: widget.book.totalDays,
                                          savedReaders: _savedReaders,
                                          onSelectedAdhyayamChanged:
                                              _onSuggestedChanged,
                                          onGoToNextDay: _goToNextDay,
                                          onSubmit: (name, category, entry) =>
                                              _assignAdhyayam(
                                            name: name,
                                            category: category,
                                            entry: entry,
                                          ),
                                          onSubmitWaitlist: _session == null
                                              ? null
                                              : _submitWaitlistFromForm,
                                        ),
                                      if (_session != null && _isMahatmyamDay) ...[
                                        const SizedBox(height: 12),
                                        OutlinedButton.icon(
                                          key: const Key(
                                            'desktop_add_waitlist_button',
                                          ),
                                          onPressed: _addToWaitlist,
                                          icon: const Icon(
                                            Icons.person_add_alt_1,
                                          ),
                                          label: Text(
                                            'Add to Waitlist (${_dayWaitlist.length})',
                                            style: const TextStyle(fontSize: 16),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize:
                                                const Size.fromHeight(44),
                                          ),
                                        ),
                                      ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        _buildTabSwitcher(),
                        if (_activeTab == _DayViewTab.waitlist)
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.only(top: 8, bottom: 24),
                              child: WaitlistListView(
                                entries: filteredWaitlist,
                                hasOpenAdhyayams: _openCount > 0,
                                isReadOnly: _effectiveReadOnly,
                                onAddToWaitlist: _addToWaitlist,
                                onPromote: _promoteWaitlistEntryManually,
                                onRemove: _removeFromWaitlist,
                              ),
                            ),
                          )
                        else ...[
                          _buildFilterChips(),
                          Expanded(
                            child: entries.isEmpty &&
                                    _daySchedule.carriedOutRecords.isEmpty
                                ? _buildEmptyFilterMessage()
                                : ListView.builder(
                                    padding:
                                        const EdgeInsets.fromLTRB(0, 0, 16, 24),
                                    itemCount: entries.length +
                                        (_daySchedule.carriedOutRecords
                                                .isNotEmpty
                                            ? 1
                                            : 0),
                                    itemBuilder: (context, index) {
                                      if (index < entries.length) {
                                        return _buildAdhyayamTile(
                                          entries,
                                          index,
                                        );
                                      }
                                      return _buildCarriedOutSummaryCard();
                                    },
                                  ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isWide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    final dayLabel = BhagavatamSchedule.dayLabel(_currentDay);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _session != null
                  ? _session!.name
                  : '${widget.book.displayName} - Readers',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18),
            ),
            if (_session != null)
              Text(
                '${widget.book.displayName} • $dayLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          if (_isCanonicalBook)
            IconButton(
              key: const Key('day_search_toggle'),
              icon: Icon(_showSearchBar ? Icons.search_off : Icons.search),
              tooltip: _showSearchBar ? 'Close Search' : 'Search Readers',
              onPressed: () {
                setState(() {
                  _showSearchBar = !_showSearchBar;
                  if (!_showSearchBar) {
                    _searchController.clear();
                    _searchQuery = '';
                  }
                });
              },
            ),
          PopupMenuButton<String>(
            key: const Key('day_more_menu'),
            tooltip: 'More Options',
            onSelected: (value) {
              switch (value) {
                case 'export_csv':
                  _exportCurrentDayCsv();
                case 'change_sponsor':
                  _changeDaySponsor();
                case 'carry_forward':
                  _openCarryForwardDialog();
                case 'saved_readers':
                  _openManageSavedReadersDialog();
                case 'add_waitlist':
                  _addToWaitlist();
                case 'clear_all':
                  _clearAllReaders();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                key: const Key('export_day_csv_button'),
                value: 'export_csv',
                child: ListTile(
                  leading: const Icon(Icons.download),
                  title: Text('Export $dayLabel CSV'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              if (!_effectiveReadOnly && _session != null && _hasSponsorOnDay)
                const PopupMenuItem<String>(
                  value: 'change_sponsor',
                  child: ListTile(
                    leading: Icon(Icons.star_outline),
                    title: Text('Change Day Sponsor'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              if (!_effectiveReadOnly &&
                  _session != null &&
                  _nextDayNumber != null &&
                  _daySchedule.adhyayams.isNotEmpty)
                const PopupMenuItem<String>(
                  value: 'carry_forward',
                  child: ListTile(
                    leading: Icon(Icons.redo_rounded),
                    title: Text('Carry Forward Unfinished...'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              if (!_effectiveReadOnly && _isCanonicalBook)
                PopupMenuItem<String>(
                  value: 'saved_readers',
                  child: ListTile(
                    leading: const Icon(Icons.people_outline),
                    title: Text('Saved Readers (${_savedReaders.length})'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              if (!_effectiveReadOnly && _session != null)
                const PopupMenuItem<String>(
                  value: 'add_waitlist',
                  child: ListTile(
                    leading: Icon(Icons.person_add_alt_1),
                    title: Text('Add to Waitlist'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              if (!_effectiveReadOnly)
                PopupMenuItem<String>(
                  value: 'clear_all',
                  enabled: _allReaders.isNotEmpty,
                  child: const ListTile(
                    leading: Icon(Icons.delete_sweep, color: Colors.red),
                    title: Text('Clear All Readers'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
            ],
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
        child: _isCanonicalBook
            ? (isWide
                ? _buildWideCanonical(context)
                : _buildNarrowCanonical(context))
            : LegacyAssignmentView(
                book: widget.book,
                currentDay: _currentDay,
                readers: _readers,
                categories: _categories,
                dayConfigs: _dayConfigs,
                currentLine: _currentLine,
                currentParagraph: _currentParagraph,
                currentChapter: _currentChapter,
                isReadOnly: _effectiveReadOnly,
                readOnlyBanner: _buildReadOnlyBanner(),
                nameController: _nameController,
                categoryFieldKey: _categoryFieldKey,
                selectedCategoryId: _selectedCategoryId,
                onCategoryChanged: (value) {
                  setState(() => _selectedCategoryId = value);
                },
                onAddReader: _addLegacyReader,
                onDeleteReader: _deleteReader,
              ),
      ),
    );
  }
}

class _ChangeSponsorDialog extends StatefulWidget {
  final String dayLabel;
  final String initialName;

  const _ChangeSponsorDialog({
    required this.dayLabel,
    required this.initialName,
  });

  @override
  State<_ChangeSponsorDialog> createState() => _ChangeSponsorDialogState();
}

class _ChangeSponsorDialogState extends State<_ChangeSponsorDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final err = Validators.readerName(_controller.text);
    if (err != null) {
      setState(() => _errorText = err);
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Change ${widget.dayLabel} Sponsor'),
      content: TextField(
        key: const Key('day_sponsor_name_field'),
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: 'Sponsor Name',
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.star_outline),
          errorText: _errorText,
        ),
        onChanged: (_) {
          if (_errorText != null) setState(() => _errorText = null);
        },
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('day_sponsor_save_button'),
          onPressed: _save,
          child: const Text('Update'),
        ),
      ],
    );
  }
}

class _PinnedSummaryDelegate extends SliverPersistentHeaderDelegate {
  final double extent;
  final String title;
  final double progress;
  final bool complete;

  _PinnedSummaryDelegate({
    required this.extent,
    required this.title,
    required this.progress,
    required this.complete,
  });

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: Colors.white.withValues(alpha: 0.97),
      elevation: overlapsContent ? 3 : 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                height: 1.2,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: progress,
                backgroundColor: Colors.grey.shade300,
                valueColor: AlwaysStoppedAnimation<Color>(
                  complete ? Colors.green : Colors.blue,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedSummaryDelegate oldDelegate) {
    return oldDelegate.extent != extent ||
        oldDelegate.title != title ||
        oldDelegate.progress != progress ||
        oldDelegate.complete != complete;
  }
}

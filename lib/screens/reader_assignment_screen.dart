// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/theme/category_colors.dart';
import '../core/utils/app_logger.dart';
import '../core/utils/validators.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/book.dart';
import '../models/day_configuration.dart';
import '../models/reader.dart';
import '../models/reader_category.dart';
import '../models/reading_session.dart';
import '../models/user_profile.dart';
import '../services/csv_export_service.dart';
import '../services/data_service.dart';
import '../widgets/adhyayam_tile.dart';
import '../widgets/assign_reader_form.dart';
import '../widgets/legacy_assignment_view.dart';
import '../widgets/quick_assign_dialog.dart';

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

enum _AdhyayamFilter { all, open, assigned }

class _ReaderAssignmentScreenState extends State<ReaderAssignmentScreen> {
  static const double _wideBreakpoint = 900;
  static const double _wideMaxWidth = 1200;
  static const double _wideLeftPaneWidth = 420;

  final DataService _dataService = DataService();
  late final CsvExportService _csvExportService =
      widget.csvExportService ?? CsvExportService();
  final TextEditingController _nameController = TextEditingController();
  final GlobalKey<FormFieldState<String>> _categoryFieldKey =
      GlobalKey<FormFieldState<String>>();

  ReadingSession? _session;
  List<Reader> _allReaders = [];
  List<Reader> _readers = [];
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
  bool _isLoading = true;

  // Cached per-day canonical schedule lookup (updated only when data changes)
  SaptahamDaySchedule? _cachedDaySchedule;
  Map<String, Reader> _assignedByAdhyayamId = const {};
  List<AdhyayamEntry> _unassignedAdhyayams = const [];

  bool get _isCanonicalBook =>
      BhagavatamSchedule.isCanonicalBook(widget.book.id);

  bool get _effectiveReadOnly => widget.isReadOnly || _isCurrentDayDone;

  SaptahamDaySchedule get _daySchedule =>
      _cachedDaySchedule ??
      BhagavatamSchedule.getDaySchedule(
        _currentDay,
        includeMahatmyam: _session?.includeMahatmyam ?? false,
      );

  int get _openCount => _unassignedAdhyayams.length;
  int get _assignedCount => _daySchedule.totalAdhyayams - _openCount;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _currentDay = widget.selectedDay.clamp(1, widget.book.totalDays);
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
    final schedule = BhagavatamSchedule.getDaySchedule(
      _currentDay,
      includeMahatmyam: _session?.includeMahatmyam ?? false,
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
      if (latestSession != null) {
        final statuses = await _dataService.loadDayStatuses(
          latestSession.id,
          widget.book.totalDays,
        );
        isDayDone = statuses
                .where((s) => s.dayNumber == _currentDay)
                .firstOrNull
                ?.isDone ??
            false;
      }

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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${reader.name} removed'),
          backgroundColor: Colors.red,
        ),
      );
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
      );

      if (!mounted || !result.didExport) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Day $_currentDay CSV exported'),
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

  @override
  void dispose() {
    _nameController.dispose();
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
      final reader = Reader(
        id: '${DateTime.now().microsecondsSinceEpoch}-${_allReaders.length}',
        name: name,
        categoryId: category.id,
        punchInTime: DateTime.now(),
        startLine: 1,
        endLine: entry.slokaCount,
        startParagraph: 1,
        endParagraph: 1,
        startChapter: entry.adhyayamNumber,
        endChapter: entry.adhyayamNumber,
        bookId: widget.book.id,
        dayNumber: _currentDay,
        sessionId: _session?.id,
        adhyayamId: entry.id,
        skandhamName: entry.skandhamName,
        adhyayamNumber: entry.adhyayamNumber,
        slokaCount: entry.slokaCount,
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

      if (!mounted) return null;
      _suggestedAdhyayamId = null;
      await _loadData();

      if (!mounted) return null;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${reader.name} assigned (Day ${reader.dayNumber}): '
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
    );
    if (result == null || !mounted) return;

    await _assignAdhyayam(
      name: result.name,
      category: result.category,
      entry: entry,
      showErrorSnackBar: true,
    );
  }

  Future<void> _openAddReaderSheet() async {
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
                        'Add Reader • Day $_currentDay',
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
    final message = _isCurrentDayDone
        ? 'Day $_currentDay is marked as completed (read-only).'
        : 'Viewing Day $_currentDay in read-only mode.';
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
    switch (_filter) {
      case _AdhyayamFilter.all:
        return all;
      case _AdhyayamFilter.open:
        return _unassignedAdhyayams;
      case _AdhyayamFilter.assigned:
        return all
            .where((a) => _assignedByAdhyayamId.containsKey(a.id))
            .toList(growable: false);
    }
  }

  Widget _buildDayHeaderCard({required bool showProgressBar}) {
    final schedule = _daySchedule;
    final usedSlokas =
        _readers.fold<int>(0, (sum, r) => sum + r.effectiveLines);

    return Card(
      margin: const EdgeInsets.all(16),
      elevation: 3,
      color: Colors.white.withValues(alpha: 0.96),
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Day $_currentDay of ${widget.book.totalDays}',
                    style: const TextStyle(
                      fontSize: 16,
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
              style: TextStyle(fontSize: 16, color: Colors.grey.shade800),
            ),
            const SizedBox(height: 12),
            Text(
              'Assigned $_assignedCount / ${schedule.totalAdhyayams} Adhyayams • $usedSlokas / ${schedule.totalSlokas} slokas',
              style: const TextStyle(
                fontSize: 18,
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
            const SizedBox(height: 12),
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
                    vertical: 6,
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
                        width: 24,
                        height: 24,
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
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${cat.rangeLabel}: $left left',
                          softWrap: true,
                          style: const TextStyle(
                            fontSize: 15,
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
                  'All Adhyayams for Day $_currentDay have been assigned!',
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
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        onSelected: (_) => setState(() => _filter = value),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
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
        ],
      ),
    );
  }

  Widget _buildAdhyayamTile(AdhyayamEntry entry) {
    final reader = _assignedByAdhyayamId[entry.id];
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
      onTap: () => _onTapOpenAdhyayam(entry),
      onDelete: reader == null ? null : () => _deleteReader(reader),
    );
  }

  Widget _buildEmptyFilterMessage() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Center(
        child: Text(
          'No Adhyayams in this filter',
          style: TextStyle(fontSize: 18, color: Colors.black87),
        ),
      ),
    );
  }

  Widget _buildNarrowCanonical(BuildContext context) {
    final schedule = _daySchedule;
    final entries = _filteredAdhyayams();
    final extent = 44 + MediaQuery.textScalerOf(context).scale(18) * 1.45;
    final showFab = !_effectiveReadOnly && _openCount > 0;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              if (_effectiveReadOnly) _buildReadOnlyBanner(),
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
                'Day $_currentDay • $_assignedCount / ${schedule.totalAdhyayams} assigned',
            progress: _safeProgress(_assignedCount, schedule.totalAdhyayams),
            complete: _openCount == 0,
          ),
        ),
        SliverToBoxAdapter(child: _buildFilterChips()),
        if (entries.isEmpty)
          SliverToBoxAdapter(child: _buildEmptyFilterMessage())
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, showFab ? 96 : 24),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildAdhyayamTile(entries[index]),
                childCount: entries.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildWideCanonical(BuildContext context) {
    final entries = _filteredAdhyayams();

    return Center(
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
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Add New Reader',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              AssignReaderForm(
                                key: ValueKey('inline_form_$_currentDay'),
                                categories: _categories,
                                unassigned: _unassignedAdhyayams,
                                currentDay: _currentDay,
                                totalDays: widget.book.totalDays,
                                onSelectedAdhyayamChanged: _onSuggestedChanged,
                                onGoToNextDay: _goToNextDay,
                                onSubmit: (name, category, entry) =>
                                    _assignAdhyayam(
                                  name: name,
                                  category: category,
                                  entry: entry,
                                ),
                              ),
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
                  const SizedBox(height: 16),
                  _buildFilterChips(),
                  Expanded(
                    child: entries.isEmpty
                        ? _buildEmptyFilterMessage()
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(0, 0, 16, 24),
                            itemCount: entries.length,
                            itemBuilder: (context, index) =>
                                _buildAdhyayamTile(entries[index]),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
    final showMobileFab =
        _isCanonicalBook && !_effectiveReadOnly && !isWide && _openCount > 0;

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
                '${widget.book.displayName} • Day $_currentDay',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            key: const Key('export_day_csv_button'),
            icon: const Icon(Icons.download),
            onPressed: _exportCurrentDayCsv,
            tooltip: 'Export Day $_currentDay CSV',
          ),
          if (!_effectiveReadOnly)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: _allReaders.isEmpty ? null : _clearAllReaders,
              tooltip: 'Clear All Readers',
            ),
        ],
      ),
      floatingActionButton: showMobileFab
          ? FloatingActionButton.extended(
              key: const Key('add_reader_fab'),
              onPressed: _openAddReaderSheet,
              icon: const Icon(Icons.add),
              label: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: (MediaQuery.sizeOf(context).width - 104)
                      .clamp(100.0, 320.0),
                ),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Add Reader', style: TextStyle(fontSize: 18)),
                ),
              ),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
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

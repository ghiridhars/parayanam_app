// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/category_colors.dart';
import '../core/utils/app_logger.dart';
import '../models/reading_session.dart';
import '../models/book.dart';
import '../models/user_profile.dart';
import '../models/reader.dart';
import '../models/reader_category.dart';
import '../models/day_configuration.dart';
import '../models/bhagavatam_schedule.dart';
import '../services/data_service.dart';

class CreateSessionScreen extends StatefulWidget {
  final UserProfile userProfile;
  final Book? selectedBook;
  final ReadingSession? editSession;
  final DateTime? initialStartDate;

  const CreateSessionScreen({
    super.key,
    required this.userProfile,
    this.selectedBook,
    this.editSession,
    this.initialStartDate,
  });

  @override
  State<CreateSessionScreen> createState() => _CreateSessionScreenState();
}

class _CreateSessionScreenState extends State<CreateSessionScreen> {
  final DataService _dataService = DataService();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _sponsorNameController = TextEditingController();
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');
  
  String? _selectedBookId;
  DateTime? _startDate;
  DateTime? _endDate;
  String _selectedColor = ReadingSession.availableColors[0];
  bool _includeMahatmyam = false;
  bool _separateMahatmyamDay = true;
  bool _autoAssignImportant = true;
  bool _hasAssignedMahatmyamReaders = false;

  List<ReaderCategory> _categories = [];
  List<DayConfiguration> _dayConfigs = [];
  final Map<int, TextEditingController> _dayConfigLineControllers = {};
  final Map<int, TextEditingController> _dayConfigParagraphControllers = {};
  final Map<int, TextEditingController> _dayConfigChapterControllers = {};

  bool _isLoading = false;

  bool get _isCanonicalBook =>
      _selectedBookId != null &&
      BhagavatamSchedule.isCanonicalBook(_selectedBookId!);

  @override
  void initState() {
    super.initState();
    if (widget.editSession != null) {
      // Load session for editing
      _nameController.text = widget.editSession!.name;
      _selectedBookId = widget.editSession!.bookId;
      _startDate = _dateOnlyLocal(widget.editSession!.startDate);
      _endDate = _dateOnlyLocal(widget.editSession!.endDate);
      _selectedColor = widget.editSession!.colorCode;
      _includeMahatmyam = widget.editSession!.includeMahatmyam;
      _separateMahatmyamDay = widget.editSession!.separateMahatmyamDay;
      _autoAssignImportant = widget.editSession!.autoAssignImportantToSponsor;
      _sponsorNameController.text = widget.editSession!.sponsorName ?? '';
      _isLoading = true;
      _loadDefaults();
    } else {
      if (widget.initialStartDate != null) {
        _startDate = _dateOnlyLocal(widget.initialStartDate!);
      }
      if (widget.selectedBook != null) {
        _selectedBookId = widget.selectedBook!.id;
        if (_startDate != null) {
          _endDate = DateTime(
            _startDate!.year,
            _startDate!.month,
            _startDate!.day + widget.selectedBook!.totalDays - 1,
          );
        }
        _isLoading = true;
        _loadDefaults();
      }
    }
  }

  DateTime _dateOnlyLocal(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  Book _resolveBook(String bookId) => Book.resolveById(bookId);

  Color _parseColor(String colorCode) => CategoryColors.parseHex(colorCode);

  void _disposeConfigControllers() {
    for (var controller in _dayConfigLineControllers.values) {
      controller.dispose();
    }
    for (var controller in _dayConfigParagraphControllers.values) {
      controller.dispose();
    }
    for (var controller in _dayConfigChapterControllers.values) {
      controller.dispose();
    }
    _dayConfigLineControllers.clear();
    _dayConfigParagraphControllers.clear();
    _dayConfigChapterControllers.clear();
  }

  Future<void> _loadDefaults() async {
    if (_selectedBookId == null) return;

    if (!_isLoading && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final book = _resolveBook(_selectedBookId!);

      // Load session-specific config if editing, otherwise load book defaults
      List<ReaderCategory> categories;
      List<DayConfiguration> dayConfigs;

      bool hasMahatmyamReaders = false;
      if (widget.editSession != null) {
        // Editing existing session - load session-specific config
        categories =
            await _dataService.loadSessionCategories(widget.editSession!.id) ??
                await _dataService.loadCategories(_selectedBookId!);
        dayConfigs =
            await _dataService.loadSessionDayConfig(widget.editSession!.id) ??
                await _dataService.loadDayConfigurations(
                  _selectedBookId!,
                  book.totalDays,
                );
        final existingReaders =
            await _dataService.loadSessionReaders(widget.editSession!.id);
        final existingCarryForwards = await _dataService
            .loadSessionCarryForwards(widget.editSession!.id);
        hasMahatmyamReaders = existingReaders.any(
              (r) => BhagavatamSchedule.isMahatmyamAdhyayamId(r.adhyayamId),
            ) ||
            existingCarryForwards.any(
              (c) => BhagavatamSchedule.isMahatmyamAdhyayamId(c.baseAdhyayamId),
            );
      } else {
        // Creating new session - load book defaults
        categories = await _dataService.loadCategories(_selectedBookId!);
        dayConfigs = await _dataService.loadDayConfigurations(
          _selectedBookId!,
          book.totalDays,
        );
      }

      if (!mounted) return;

      _disposeConfigControllers();

      for (var dayConfig in dayConfigs) {
        _dayConfigLineControllers[dayConfig.dayNumber] = TextEditingController(
          text: dayConfig.maxLines.toString(),
        );
        _dayConfigParagraphControllers[dayConfig.dayNumber] =
            TextEditingController(
          text: dayConfig.maxParagraphs.toString(),
        );
        _dayConfigChapterControllers[dayConfig.dayNumber] =
            TextEditingController(
          text: dayConfig.maxChapters.toString(),
        );
      }

      setState(() {
        _categories = categories;
        _dayConfigs = dayConfigs;
        _hasAssignedMahatmyamReaders = hasMahatmyamReaders;
        if (widget.editSession == null && _startDate != null) {
          _endDate = DateTime(
            _startDate!.year,
            _startDate!.month,
            _startDate!.day + book.totalDays - 1,
          );
        }
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load session defaults', e, stackTrace);
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load defaults: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _createSession() async {
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter session name')),
      );
      return;
    }

    if (trimmedName.length < AppConstants.minSessionNameLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Session name must be at least ${AppConstants.minSessionNameLength} characters',
          ),
        ),
      );
      return;
    }

    if (trimmedName.length > AppConstants.maxSessionNameLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Session name must be at most ${AppConstants.maxSessionNameLength} characters',
          ),
        ),
      );
      return;
    }

    if (_selectedBookId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a book')),
      );
      return;
    }

    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select start and end dates')),
      );
      return;
    }

    final startDay = DateTime.utc(_startDate!.year, _startDate!.month, _startDate!.day);
    final endDay = DateTime.utc(_endDate!.year, _endDate!.month, _endDate!.day);

    if (endDay.isBefore(startDay)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End date must be on or after start date')),
      );
      return;
    }

    // Validate date range matches the number of days configured (DST-safe UTC calendar difference)
    final book = _resolveBook(_selectedBookId!);
    final daysDifference = endDay.difference(startDay).inDays + 1;

    if (daysDifference != book.totalDays) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Date range must be exactly ${book.totalDays} days.\n'
            'Current selection: $daysDifference days.\n'
            'Please adjust the end date.',
          ),
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    // Validate day configs atomically; reader categories are snapshotted read-only from Profile & Settings
    final List<DayConfiguration> validatedDayConfigs;

    if (_isCanonicalBook) {
      final schedule = BhagavatamSchedule.getSchedule(
        includeMahatmyam: _includeMahatmyam,
      );
      validatedDayConfigs = schedule
          .map(
            (day) => DayConfiguration(
              dayNumber: day.dayNumber,
              maxLines: day.totalSlokas,
              maxParagraphs: day.totalAdhyayams,
              maxChapters: day.totalAdhyayams,
            ),
          )
          .toList();
    } else {
      validatedDayConfigs = [];
      for (var dayConfig in _dayConfigs) {
        final maxLines = int.tryParse(
          _dayConfigLineControllers[dayConfig.dayNumber]?.text ?? '',
        );
        final maxParagraphs = int.tryParse(
          _dayConfigParagraphControllers[dayConfig.dayNumber]?.text ?? '',
        );
        final maxChapters = int.tryParse(
          _dayConfigChapterControllers[dayConfig.dayNumber]?.text ?? '',
        );
        if (maxLines == null ||
            maxLines < 1 ||
            maxParagraphs == null ||
            maxParagraphs < 1 ||
            maxChapters == null ||
            maxChapters < 1) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Day ${dayConfig.dayNumber} limits must be at least 1'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        validatedDayConfigs.add(
          DayConfiguration(
            dayNumber: dayConfig.dayNumber,
            maxLines: maxLines,
            maxParagraphs: maxParagraphs,
            maxChapters: maxChapters,
          ),
        );
      }
    }

    _dayConfigs = validatedDayConfigs;

    setState(() => _isLoading = true);

    try {
      final rawSponsor = _sponsorNameController.text.trim();
      final effectiveSponsor = rawSponsor.isEmpty ? 'Sponsor' : rawSponsor;
      final isLegacyDay1Mahatmyam = widget.editSession != null &&
          widget.editSession!.includeMahatmyam &&
          !widget.editSession!.separateMahatmyamDay;
      final useSeparateMahatmyam =
          _isCanonicalBook && _includeMahatmyam && !isLegacyDay1Mahatmyam;

      var session = ReadingSession(
        id: widget.editSession?.id ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        name: trimmedName,
        bookId: _selectedBookId!,
        startDate: _dateOnlyLocal(_startDate!),
        endDate: _dateOnlyLocal(_endDate!),
        userProfileId: widget.userProfile.id,
        readerIds: widget.editSession?.readerIds ?? [],
        colorCode: _selectedColor,
        includeMahatmyam: _isCanonicalBook ? _includeMahatmyam : false,
        separateMahatmyamDay: useSeparateMahatmyam,
        sponsorName: _isCanonicalBook && _autoAssignImportant
            ? effectiveSponsor
            : (rawSponsor.isEmpty ? null : rawSponsor),
        autoAssignImportantToSponsor:
            _isCanonicalBook ? _autoAssignImportant : false,
      );

      await _dataService.saveReadingSession(session);
      await _dataService.saveSessionCategories(session.id, _categories);
      await _dataService.saveSessionDayConfig(session.id, _dayConfigs);

      // On new Bhagavatam sessions, auto-assign the 45 important Adhyayams to Sponsor
      if (widget.editSession == null &&
          _isCanonicalBook &&
          _autoAssignImportant) {
        final now = DateTime.now();
        final sponsorReaders = <Reader>[];
        int seq = 0;
        for (final entry in BhagavatamSchedule.importantEntries) {
          final naturalCat = BhagavatamSchedule.matchCategoryForSlokas(
            entry.slokaCount,
            _categories,
          );
          sponsorReaders.add(
            Reader.forAdhyayam(
              id: 'sponsor-${session.id}-${seq++}',
              name: effectiveSponsor,
              categoryId: naturalCat?.id ??
                  (_categories.isNotEmpty ? _categories.first.id : 'A'),
              punchInTime: now,
              bookId: _selectedBookId!,
              dayNumber: entry.dayNumber,
              sessionId: session.id,
              entry: entry,
              isSponsorAssignment: true,
            ),
          );
        }
        session = await _dataService.addReadersToSession(
          session,
          sponsorReaders,
          totalDays: book.totalDays,
        );
      }

      if (!mounted) return;

      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.editSession != null
              ? 'Session "${session.name}" updated'
              : 'Session "${session.name}" created'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save session: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _sponsorNameController.dispose();
    _disposeConfigControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editSession != null ? 'Edit Reading Session' : 'Create Reading Session'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  // Session Name
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Session Name',
                      hintText: 'e.g., Bhagavatam December 2025',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.label),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Book Selection (locked when editing an existing session)
                  Builder(
                    builder: (context) {
                      final selectableBooks = List<Book>.from(
                        Book.getActiveBooks(),
                      );
                      if (_selectedBookId != null &&
                          !selectableBooks.any((b) => b.id == _selectedBookId)) {
                        selectableBooks.add(_resolveBook(_selectedBookId!));
                      }
                      return DropdownButtonFormField<String>(
                        initialValue: _selectedBookId,
                        decoration: InputDecoration(
                          labelText: widget.editSession != null
                              ? 'Book (locked while editing)'
                              : 'Select Book',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.book),
                        ),
                        items: selectableBooks.map((book) {
                          return DropdownMenuItem(
                            value: book.id,
                            child: Text(book.displayName),
                          );
                        }).toList(),
                        onChanged: widget.editSession != null
                            ? null
                            : (value) {
                                setState(() {
                                  _selectedBookId = value;
                                });
                                _loadDefaults();
                              },
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  
                  // Date Range
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final today = _dateOnlyLocal(DateTime.now());
                            final defaultFirst = DateTime(today.year - 1, today.month, today.day);
                            final defaultLast = DateTime(today.year + 2, today.month, today.day);
                            final initial = _startDate ?? today;
                            final firstDate = initial.isBefore(defaultFirst) ? initial : defaultFirst;
                            final lastDate = initial.isAfter(defaultLast) ? initial : defaultLast;

                            final date = await showDatePicker(
                              context: context,
                              initialDate: initial,
                              firstDate: firstDate,
                              lastDate: lastDate,
                            );
                            if (date != null) {
                              final normalized = _dateOnlyLocal(date);
                              setState(() {
                                _startDate = normalized;
                                // Auto-calculate end date using calendar arithmetic (DST-safe)
                                if (_selectedBookId != null) {
                                  final book = _resolveBook(_selectedBookId!);
                                  _endDate = DateTime(
                                    normalized.year,
                                    normalized.month,
                                    normalized.day + book.totalDays - 1,
                                  );
                                }
                              });
                            }
                          },
                          icon: const Icon(Icons.calendar_today),
                          label: Text(
                            _startDate == null
                                ? 'Start Date'
                                : _dateFormat.format(_startDate!),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final today = _dateOnlyLocal(DateTime.now());
                            final firstDate = _startDate ?? DateTime(today.year - 1, today.month, today.day);
                            final defaultLast = DateTime(today.year + 2, today.month, today.day);
                            var initial = _endDate ?? (_startDate ?? today);
                            if (initial.isBefore(firstDate)) {
                              initial = firstDate;
                            }
                            final lastDate = initial.isAfter(defaultLast) ? initial : defaultLast;

                            final date = await showDatePicker(
                              context: context,
                              initialDate: initial,
                              firstDate: firstDate,
                              lastDate: lastDate,
                            );
                            if (date != null) {
                              setState(() => _endDate = _dateOnlyLocal(date));
                            }
                          },
                          icon: const Icon(Icons.event),
                          label: Text(
                            _endDate == null
                                ? 'End Date'
                                : _dateFormat.format(_endDate!),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_selectedBookId != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Note: Date range must be exactly ${_resolveBook(_selectedBookId!).totalDays} days',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  
                  // Color Selection
                  const Text(
                    'Session Color',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: ReadingSession.availableColors.map((colorCode) {
                      final isSelected = _selectedColor == colorCode;
                      return GestureDetector(
                        onTap: () {
                          setState(() => _selectedColor = colorCode);
                        },
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _parseColor(colorCode),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? Colors.black : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: isSelected
                              ? const Icon(Icons.check, color: Colors.white)
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  
                  if (_selectedBookId != null && _dayConfigs.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),

                    if (_isCanonicalBook) ...[
                      Card(
                        elevation: 1,
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            children: [
                              SwitchListTile(
                                key: const Key('auto_assign_important_switch'),
                                title: const Text(
                                  'Auto-assign 45 Important Adhyayams to Sponsor',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  widget.editSession != null
                                      ? 'Important Adhyayams can be renamed per day or reassigned in Day Planning.'
                                      : 'Reserves the 45 important stuthis & avatars across Days 1–7 for the Sponsor (editable anytime).',
                                ),
                                value: _autoAssignImportant,
                                onChanged: widget.editSession != null
                                    ? null
                                    : (value) => setState(
                                          () => _autoAssignImportant = value,
                                        ),
                              ),
                              if (_autoAssignImportant &&
                                  widget.editSession == null)
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 4, 16, 8),
                                  child: TextField(
                                    key: const Key('sponsor_name_field'),
                                    controller: _sponsorNameController,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    decoration: const InputDecoration(
                                      labelText: 'Default Sponsor Name',
                                      hintText: 'Sponsor (or family / yajamana name)',
                                      border: OutlineInputBorder(),
                                      prefixIcon: Icon(Icons.star_outline),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Card(
                        elevation: 1,
                        margin: const EdgeInsets.only(bottom: 16),
                        child: SwitchListTile(
                          key: const Key('include_mahatmyam_switch'),
                          title: const Text(
                            'Include Mahatmyam',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            _separateMahatmyamDay
                                ? (_startDate != null
                                    ? 'Adds separate Mahatmyam Eve on ${_dateFormat.format(DateTime(_startDate!.year, _startDate!.month, _startDate!.day - 1))} (${BhagavatamSchedule.mahatmyamAdhyayamCount} Adhyayams • ${BhagavatamSchedule.mahatmyamSlokaCount} slokas, bulk assign enabled)'
                                    : 'Adds a separate Mahatmyam Eve day on the evening before Day 1 (${BhagavatamSchedule.mahatmyamAdhyayamCount} Adhyayams • ${BhagavatamSchedule.mahatmyamSlokaCount} slokas)')
                                : 'Prepends ${BhagavatamSchedule.mahatmyamAdhyayamCount} Mahatmyam Adhyayams (${BhagavatamSchedule.mahatmyamSlokaCount} slokas) to Day 1',
                          ),
                          value: _includeMahatmyam,
                          onChanged: (value) {
                            if (!value && _hasAssignedMahatmyamReaders) {
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Cannot disable Mahatmyam while Mahatmyam readers are assigned.',
                                    ),
                                    backgroundColor: Colors.orange,
                                  ),
                                );
                              return;
                            }
                            setState(() {
                              _includeMahatmyam = value;
                              final isLegacyDay1 = widget.editSession != null &&
                                  widget.editSession!.includeMahatmyam &&
                                  !widget.editSession!.separateMahatmyamDay;
                              if (value && !isLegacyDay1) {
                                _separateMahatmyamDay = true;
                              } else if (!value) {
                                _separateMahatmyamDay = false;
                              }
                            });
                          },
                        ),
                      ),
                      Text(
                        _includeMahatmyam && _separateMahatmyamDay
                            ? 'Saptaham Schedule (Mahatmyam Eve + 7 Days)'
                            : 'Saptaham 7-Day Schedule',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${BhagavatamSchedule.totalAdhyayams(includeMahatmyam: _includeMahatmyam, separateMahatmyamDay: _separateMahatmyamDay)} Adhyayams • '
                        '${NumberFormat('#,###').format(BhagavatamSchedule.totalSlokas(includeMahatmyam: _includeMahatmyam, separateMahatmyamDay: _separateMahatmyamDay))} slokas '
                        '${_includeMahatmyam ? (_separateMahatmyamDay ? '(Mahatmyam Eve + Days 1–7)' : '(includes Mahatmyam on Day 1)') : 'across 7 days (1 Reader = 1 Adhyayam)'}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...BhagavatamSchedule.getSchedule(
                        includeMahatmyam: _includeMahatmyam,
                        separateMahatmyamDay: _separateMahatmyamDay,
                      ).map((day) {
                        final isEve = day.dayNumber ==
                            BhagavatamSchedule.mahatmyamDayNumber;
                        final importantCount =
                            day.adhyayams.where((a) => a.isImportant).length;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          elevation: 1,
                          color: isEve ? Colors.amber.shade50 : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 52,
                                    minHeight: 52,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isEve
                                        ? Colors.amber.shade200
                                        : _parseColor(_selectedColor)
                                            .withAlpha(51),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        isEve ? 'Prev' : 'Day',
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                      Text(
                                        isEve ? 'Eve' : '${day.dayNumber}',
                                        style: TextStyle(
                                          fontSize: isEve ? 15 : 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        day.milestoneTitle,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        day.skandhamSummary,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${day.totalAdhyayams} Adhyayams • ${day.totalSlokas} slokas'
                                        '${importantCount > 0 ? ' • ★ $importantCount important' : ''}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ] else ...[
                      // Day Configuration (generic books)
                      const Text(
                        'Day Configuration',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Set maximum slokas, paragraphs, and chapters for each day',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._dayConfigs.map((dayConfig) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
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
                                  color: _parseColor(_selectedColor).withAlpha(51),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'Day',
                                      style: TextStyle(fontSize: 10),
                                    ),
                                    Text(
                                      '${dayConfig.dayNumber}',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller:
                                      _dayConfigLineControllers[dayConfig.dayNumber],
                                  decoration: const InputDecoration(
                                    labelText: 'Max Slokas',
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller:
                                      _dayConfigParagraphControllers[dayConfig.dayNumber],
                                  decoration: const InputDecoration(
                                    labelText: 'Max ¶',
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller:
                                      _dayConfigChapterControllers[dayConfig.dayNumber],
                                  decoration: const InputDecoration(
                                    labelText: 'Max Ch',
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],

                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),

                    // Reader Categories (read-only snapshot from Profile & Settings)
                    const Text(
                      'Reader Categories',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.editSession != null
                          ? 'Session categories are fixed from when the session was created. Edit defaults for new sessions in Profile & Settings (top-right user icon).'
                          : 'Reader categories are configured from Profile & Settings (top-right user icon) and saved with this session.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      key: const Key('readonly_categories_summary'),
                      elevation: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _categories.map((category) {
                            final color = _getCategoryColor(category.id);
                            final label = _isCanonicalBook
                                ? category.rangeLabel
                                : '${category.lineCount} slokas, ${category.paragraphCount}¶, ${category.chapterCount}Ch';
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: color.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 12,
                                    backgroundColor: color,
                                    child: Text(
                                      category.id,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      label,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                  
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _createSession,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      widget.editSession != null ? 'Update Session' : 'Create Session',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Color _getCategoryColor(String categoryId) =>
      CategoryColors.forId(categoryId);
}

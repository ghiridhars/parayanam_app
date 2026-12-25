// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_config.dart';
import '../core/theme/category_colors.dart';
import '../core/utils/app_logger.dart';
import '../core/utils/validators.dart';
import '../models/user_profile.dart';
import '../models/book.dart';
import '../models/reader_category.dart';
import '../models/reading_session.dart';
import '../models/saved_reader.dart';
import '../models/day_configuration.dart';
import '../models/bhagavatam_schedule.dart';
import '../services/data_service.dart';
import '../services/pin_auth_service.dart';
import 'pin_lock_screen.dart';

class ProfileScreen extends StatefulWidget {
  final UserProfile userProfile;
  final String? selectedBookId;

  const ProfileScreen({
    super.key,
    required this.userProfile,
    this.selectedBookId,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final DataService _dataService = DataService();
  final PinAuthService _pinAuthService = PinAuthService();
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');
  final Map<String, List<ReaderCategory>> _bookCategories = {};
  final Map<String, List<DayConfiguration>> _bookDayConfigs = {};
  final Map<String, TextEditingController> _dayLineControllers = {};
  final Map<String, TextEditingController> _dayParagraphControllers = {};
  final Map<String, TextEditingController> _dayChapterControllers = {};
  final Map<String, TextEditingController> _catLineControllers = {};
  final Map<String, TextEditingController> _catParagraphControllers = {};
  final Map<String, TextEditingController> _catChapterControllers = {};
  final Map<String, TextEditingController> _catMinLineControllers = {};
  final Map<String, TextEditingController> _catMaxLineControllers = {};
  List<ReadingSession> _userSessions = [];
  String? _selectedSavedReadersSessionId;
  List<SavedReader> _sessionSavedReaders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAllCategories();
  }

  String _dayKey(String bookId, int dayNumber) => '${bookId}_$dayNumber';
  String _catKey(String bookId, String categoryId) => '${bookId}_$categoryId';

  void _disposeControllers() {
    for (final c in _dayLineControllers.values) {
      c.dispose();
    }
    for (final c in _dayParagraphControllers.values) {
      c.dispose();
    }
    for (final c in _dayChapterControllers.values) {
      c.dispose();
    }
    for (final c in _catLineControllers.values) {
      c.dispose();
    }
    for (final c in _catParagraphControllers.values) {
      c.dispose();
    }
    for (final c in _catChapterControllers.values) {
      c.dispose();
    }
    for (final c in _catMinLineControllers.values) {
      c.dispose();
    }
    for (final c in _catMaxLineControllers.values) {
      c.dispose();
    }
    _dayLineControllers.clear();
    _dayParagraphControllers.clear();
    _dayChapterControllers.clear();
    _catLineControllers.clear();
    _catParagraphControllers.clear();
    _catChapterControllers.clear();
    _catMinLineControllers.clear();
    _catMaxLineControllers.clear();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  Future<void> _loadAllCategories() async {
    final loadedCategories = <String, List<ReaderCategory>>{};
    final loadedDayConfigs = <String, List<DayConfiguration>>{};

    for (var book in Book.availableBooks) {
      final categories = await _dataService.loadCategories(book.id);
      final dayConfigs = await _dataService.loadDayConfigurations(book.id, book.totalDays);
      loadedCategories[book.id] = categories;
      loadedDayConfigs[book.id] = dayConfigs;
    }

    final userSessions = await _dataService.getAllReadingSessions()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    final selectedSession = userSessions.isNotEmpty
        ? (userSessions
                .where((s) => s.id == _selectedSavedReadersSessionId)
                .firstOrNull ??
            userSessions.first)
        : null;
    final savedReaders = selectedSession != null
        ? await _dataService.loadSavedReaders(
            sessionId: selectedSession.id,
            bookId: selectedSession.bookId,
          )
        : const <SavedReader>[];

    if (!mounted) return;
    _disposeControllers();

    for (final entry in loadedDayConfigs.entries) {
      final bookId = entry.key;
      for (final dayConfig in entry.value) {
        final key = _dayKey(bookId, dayConfig.dayNumber);
        _dayLineControllers[key] =
            TextEditingController(text: dayConfig.maxLines.toString());
        _dayParagraphControllers[key] =
            TextEditingController(text: dayConfig.maxParagraphs.toString());
        _dayChapterControllers[key] =
            TextEditingController(text: dayConfig.maxChapters.toString());
      }
    }

    for (final entry in loadedCategories.entries) {
      final bookId = entry.key;
      for (final category in entry.value) {
        final key = _catKey(bookId, category.id);
        _catLineControllers[key] =
            TextEditingController(text: category.lineCount.toString());
        _catParagraphControllers[key] =
            TextEditingController(text: category.paragraphCount.toString());
        _catChapterControllers[key] =
            TextEditingController(text: category.chapterCount.toString());
        _catMinLineControllers[key] =
            TextEditingController(text: category.minLines.toString());
        _catMaxLineControllers[key] =
            TextEditingController(text: category.maxLines?.toString() ?? '');
      }
    }

    setState(() {
      _bookCategories
        ..clear()
        ..addAll(loadedCategories);
      _bookDayConfigs
        ..clear()
        ..addAll(loadedDayConfigs);
      _userSessions = userSessions;
      _selectedSavedReadersSessionId = selectedSession?.id;
      _sessionSavedReaders = savedReaders;
      _isLoading = false;
    });
  }

  Future<void> _selectSavedReadersSession(String? sessionId) async {
    if (sessionId == null) return;
    final session =
        _userSessions.where((s) => s.id == sessionId).firstOrNull;
    if (session == null) return;
    final loaded = await _dataService.loadSavedReaders(
      sessionId: session.id,
      bookId: session.bookId,
    );
    if (!mounted) return;
    setState(() {
      _selectedSavedReadersSessionId = session.id;
      _sessionSavedReaders = loaded;
    });
  }

  Future<void> _deleteSavedReader(SavedReader reader) async {
    final session = _userSessions
        .where((s) => s.id == _selectedSavedReadersSessionId)
        .firstOrNull;
    if (session == null) return;
    final updated = await _dataService.deleteSavedReader(
      sessionId: session.id,
      bookId: session.bookId,
      name: reader.name,
    );
    if (!mounted) return;
    setState(() => _sessionSavedReaders = updated);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Removed "${reader.name}" from saved readers'),
          backgroundColor: Colors.orange,
        ),
      );
  }

  Future<void> _clearSavedReadersForSession() async {
    final session = _userSessions
        .where((s) => s.id == _selectedSavedReadersSessionId)
        .firstOrNull;
    if (session == null) return;
    await _dataService.clearSavedReaders(
      sessionId: session.id,
      bookId: session.bookId,
    );
    if (!mounted) return;
    setState(() => _sessionSavedReaders = []);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Cleared saved readers for this session'),
          backgroundColor: Colors.orange,
        ),
      );
  }

  Future<void> _saveCategories(String bookId) async {
    final categories = _bookCategories[bookId];
    if (categories == null) return;

    final isCanonical = BhagavatamSchedule.isCanonicalBook(bookId);
    final List<ReaderCategory> validated;

    if (isCanonical) {
      final rangeResult = Validators.validateCanonicalCategoryRanges(
        categories
            .map(
              (c) => (
                id: c.id,
                minText: _catMinLineControllers[_catKey(bookId, c.id)]?.text ?? '',
                maxText: _catMaxLineControllers[_catKey(bookId, c.id)]?.text ?? '',
              ),
            )
            .toList(),
      );
      if (rangeResult.error != null || rangeResult.ranges == null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(rangeResult.error ?? 'Invalid category ranges'),
              backgroundColor: Colors.red,
            ),
          );
        return;
      }

      final rangeById = {for (final r in rangeResult.ranges!) r.id: r};
      validated = categories.map((category) {
        final r = rangeById[category.id]!;
        final updated = category.copyWith(
          minLines: r.minLines,
          maxLines: r.maxLines,
          clearMaxLines: r.maxLines == null,
          lineCount: ReaderCategory.representativeLineCount(
            minLines: r.minLines,
            maxLines: r.maxLines,
            current: category.lineCount,
          ),
          chapterCount: 1,
        );
        return updated.copyWith(
          description: 'Reader who reads ${updated.rangeLabel}',
        );
      }).toList();
    } else {
      validated = [];
      for (final category in categories) {
        final key = _catKey(bookId, category.id);
        final lines = int.tryParse(_catLineControllers[key]?.text ?? '');
        final paragraphs =
            int.tryParse(_catParagraphControllers[key]?.text ?? '');
        final chapters = int.tryParse(_catChapterControllers[key]?.text ?? '');
        if (lines == null ||
            lines < 1 ||
            paragraphs == null ||
            paragraphs < 1 ||
            chapters == null ||
            chapters < 1) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text('Category ${category.id} values must be at least 1'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        validated.add(
          category.copyWith(
            lineCount: lines,
            paragraphCount: paragraphs,
            chapterCount: chapters,
          ),
        );
      }
    }

    try {
      await _dataService.saveCategories(bookId, validated);
      if (!mounted) return;
      setState(() {
        _bookCategories[bookId] = validated;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Category settings saved'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save categories for $bookId', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save category settings: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _resetCanonicalCategories(String bookId) async {
    try {
      final defaults = ReaderCategory.getDefaultCategories();
      await _dataService.saveCategories(bookId, defaults);
      if (!mounted) return;
      for (final cat in defaults) {
        final key = _catKey(bookId, cat.id);
        final minController = _catMinLineControllers[key];
        if (minController != null) {
          minController.text = cat.minLines.toString();
        } else {
          _catMinLineControllers[key] =
              TextEditingController(text: cat.minLines.toString());
        }
        final maxController = _catMaxLineControllers[key];
        final maxStr = cat.maxLines?.toString() ?? '';
        if (maxController != null) {
          maxController.text = maxStr;
        } else {
          _catMaxLineControllers[key] = TextEditingController(text: maxStr);
        }
      }
      setState(() {
        _bookCategories[bookId] = defaults;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Category ranges reset to Saptaham defaults'),
            backgroundColor: Colors.blue,
          ),
        );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to reset categories for $bookId', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to reset categories: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _saveDayConfigurations(String bookId) async {
    final dayConfigs = _bookDayConfigs[bookId];
    if (dayConfigs == null) return;

    final validated = <DayConfiguration>[];
    for (final dayConfig in dayConfigs) {
      final key = _dayKey(bookId, dayConfig.dayNumber);
      final maxLines = int.tryParse(_dayLineControllers[key]?.text ?? '');
      final maxParagraphs =
          int.tryParse(_dayParagraphControllers[key]?.text ?? '');
      final maxChapters = int.tryParse(_dayChapterControllers[key]?.text ?? '');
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
      validated.add(
        DayConfiguration(
          dayNumber: dayConfig.dayNumber,
          maxLines: maxLines,
          maxParagraphs: maxParagraphs,
          maxChapters: maxChapters,
        ),
      );
    }

    try {
      await _dataService.saveDayConfigurations(bookId, validated);
      if (!mounted) return;
      setState(() {
        _bookDayConfigs[bookId] = validated;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Day configuration saved'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save day configurations', e, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save day configuration: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showChangePinDialog() async {
    final hasPin = await _pinAuthService.hasPin();
    if (!mounted) return;

    final updated = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _ChangePinDialog(
        hasPin: hasPin,
        pinAuthService: _pinAuthService,
      ),
    );

    if (updated == true && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('4-digit PIN updated'),
            backgroundColor: Colors.green,
          ),
        );
    }
  }

  void _lockAppNow() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const PinLockScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & Settings'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Profile Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.secondary,
                  ],
                ),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.white,
                    child: Text(
                      widget.userProfile.name.trim().isNotEmpty
                          ? widget.userProfile.name.trim()[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.userProfile.name,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.userProfile.email,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Member since ${_dateFormat.format(widget.userProfile.createdAt)}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.white60,
                    ),
                  ),
                ],
              ),
            ),

            // Security & Number Lock Card
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (AppConfig.requirePinLock)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: Card(
                          elevation: 2,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.lock_outline, size: 22),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Security & Number Lock',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Protect coordinator access with a 4-digit PIN.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  key: const Key('activation_status_badge'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _pinAuthService.requiresActivation
                                        ? Colors.green.shade50
                                        : Colors.amber.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: _pinAuthService.requiresActivation
                                          ? Colors.green.shade400
                                          : Colors.amber.shade400,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _pinAuthService.requiresActivation
                                            ? Icons.verified_user
                                            : Icons.info_outline,
                                        size: 16,
                                        color: _pinAuthService.requiresActivation
                                            ? Colors.green.shade800
                                            : Colors.amber.shade900,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          _pinAuthService.requiresActivation
                                              ? 'Organizer Secret: Active (APK Protected)'
                                              : 'Organizer Secret: Disabled in this build',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: _pinAuthService
                                                    .requiresActivation
                                                ? Colors.green.shade900
                                                : Colors.amber.shade900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 8,
                                  children: [
                                    ElevatedButton.icon(
                                      key: const Key('change_pin_button'),
                                      onPressed: _showChangePinDialog,
                                      icon: const Icon(Icons.pin_outlined),
                                      label: const Text('Change 4-Digit PIN'),
                                    ),
                                    OutlinedButton.icon(
                                      key: const Key('lock_app_button'),
                                      onPressed: _lockAppNow,
                                      icon: const Icon(Icons.lock),
                                      label: const Text('Lock App Now'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Saved Readers Directory (Session-scoped autocomplete list)
                    _buildSavedReadersCard(),

                    // Category Settings for Each Book
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Book Settings',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Configure reader categories and day limits for each book',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ...Book.availableBooks.map((book) {
                            return _buildBookSettings(book);
                          }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSavedReadersCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        key: const Key('settings_saved_readers_card'),
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.people_outline, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Saved Readers (Autocomplete)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (_sessionSavedReaders.isNotEmpty)
                    TextButton(
                      key: const Key('clear_saved_readers_button'),
                      onPressed: _clearSavedReadersForSession,
                      child: const Text(
                        'Clear All',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Readers assigned in a session are saved automatically so typing their name on later days suggests them with their category.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              if (_userSessions.isEmpty)
                Text(
                  'No reading sessions yet. Create a session to manage its saved readers.',
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                )
              else ...[
                KeyedSubtree(
                  key: ValueKey(
                    'saved_readers_session_${_selectedSavedReadersSessionId ?? ''}',
                  ),
                  child: DropdownButtonFormField<String>(
                    key: const Key('settings_saved_readers_session_dropdown'),
                    initialValue: _selectedSavedReadersSessionId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Session',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: _userSessions.map((s) {
                      return DropdownMenuItem<String>(
                        value: s.id,
                        child: Text(s.name, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: _selectSavedReadersSession,
                  ),
                ),
                const SizedBox(height: 12),
                if (_sessionSavedReaders.isEmpty)
                  Text(
                    'No saved readers for this session yet.',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 168),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _sessionSavedReaders.map((saved) {
                          final color = CategoryColors.forId(saved.categoryId);
                          return InputChip(
                            key: ValueKey(
                              'saved_reader_chip_${saved.normalizedKey}',
                            ),
                            avatar: CircleAvatar(
                              backgroundColor: color,
                              child: Text(
                                saved.categoryId,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            label: Text(saved.name),
                            deleteIcon: Icon(
                              Icons.close,
                              size: 18,
                              key: ValueKey(
                                'delete_saved_reader_${saved.normalizedKey}',
                              ),
                            ),
                            deleteButtonTooltipMessage: 'Remove ${saved.name}',
                            onDeleted: () => _deleteSavedReader(saved),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBookSettings(Book book) {
    final categories = _bookCategories[book.id] ?? [];
    final dayConfigs = _bookDayConfigs[book.id] ?? [];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 4,
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: book.isActive ? Theme.of(context).colorScheme.primary : Colors.grey,
          child: Text(
            book.displayName[0],
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              book.displayName,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: book.isActive ? Colors.black : Colors.grey,
              ),
            ),
            if (!book.isActive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.orange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Coming Soon',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          '${book.totalDays} days',
          style: const TextStyle(fontSize: 12),
        ),
        initiallyExpanded: book.id == widget.selectedBookId && book.isActive,
        children: [
          if (book.isActive) ...[
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (BhagavatamSchedule.isCanonicalBook(book.id)) ...[
                    const Text(
                      'Canonical Saptaham Schedule',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade100),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '7 Days • ${BhagavatamSchedule.totalAdhyayams()} Adhyayams • ${NumberFormat('#,###').format(BhagavatamSchedule.totalSlokas())} slokas',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Days 1–5: 51 Adhyayams/day • Day 6: 49 • Day 7: 31',
                            style: TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Optional +${BhagavatamSchedule.mahatmyamAdhyayamCount} Mahatmyam Adhyayams (${BhagavatamSchedule.mahatmyamSlokaCount} slokas) toggle available per session.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 32),
                  ] else ...[
                    // Day Configuration Section
                    const Text(
                      'Day Configuration',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Set maximum slokas, paragraphs, and chapters that can be read each day',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...dayConfigs.map((dayConfig) {
                      return _buildDayConfigInput(book.id, dayConfig);
                    }),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => _saveDayConfigurations(book.id),
                      icon: const Icon(Icons.save),
                      label: const Text('Save Day Configuration'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 24,
                        ),
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    const Divider(height: 32),
                  ],

                  // Reader Categories Section
                  const Text(
                    'Reader Categories',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...categories.map((category) {
                    return _buildCategoryInput(book.id, category);
                  }),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _saveCategories(book.id),
                        icon: const Icon(Icons.save),
                        label: const Text('Save Categories'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 24,
                          ),
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      if (BhagavatamSchedule.isCanonicalBook(book.id))
                        OutlinedButton.icon(
                          onPressed: () => _resetCanonicalCategories(book.id),
                          icon: const Icon(Icons.restore),
                          label: const Text('Reset to Default Ranges'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ] else ...[
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                'This book is not yet available. Stay tuned!',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDayConfigInput(String bookId, DayConfiguration dayConfig) {
    final key = _dayKey(bookId, dayConfig.dayNumber);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(
              minWidth: 56,
              minHeight: 56,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withAlpha(25),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Day',
                  style: TextStyle(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                Text(
                  '${dayConfig.dayNumber}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _dayLineControllers[key],
              decoration: const InputDecoration(
                labelText: 'Max Slokas',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                suffixIcon: Icon(Icons.numbers),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _dayParagraphControllers[key],
              decoration: const InputDecoration(
                labelText: 'Max ¶',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                suffixIcon: Icon(Icons.format_list_numbered),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _dayChapterControllers[key],
              decoration: const InputDecoration(
                labelText: 'Max Ch',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                suffixIcon: Icon(Icons.book),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryInput(String bookId, ReaderCategory category) {
    final key = _catKey(bookId, category.id);
    final isCanonical = BhagavatamSchedule.isCanonicalBook(bookId);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: _getCategoryColor(category.id),
                  radius: 20,
                  child: Text(
                    category.id,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        isCanonical
                            ? 'Capacity: ${category.rangeLabel}'
                            : category.description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (isCanonical)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _catMinLineControllers[key],
                      decoration: const InputDecoration(
                        labelText: 'Min Slokas',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _catMaxLineControllers[key],
                      decoration: const InputDecoration(
                        labelText: 'Max Slokas',
                        hintText: 'No max',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _catLineControllers[key],
                      decoration: const InputDecoration(
                        labelText: 'Slokas',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _catParagraphControllers[key],
                      decoration: const InputDecoration(
                        labelText: '¶',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _catChapterControllers[key],
                      decoration: const InputDecoration(
                        labelText: 'Ch',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Color _getCategoryColor(String categoryId) =>
      CategoryColors.forId(categoryId);
}

class _ChangePinDialog extends StatefulWidget {
  final bool hasPin;
  final PinAuthService pinAuthService;

  const _ChangePinDialog({
    required this.hasPin,
    required this.pinAuthService,
  });

  @override
  State<_ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends State<_ChangePinDialog> {
  final TextEditingController _currentController = TextEditingController();
  final TextEditingController _newController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_newController.text != _confirmController.text) {
      setState(() => _errorText = 'New PINs do not match');
      return;
    }
    if (widget.hasPin) {
      final res = await widget.pinAuthService.changePin(
        currentPin: _currentController.text,
        newPin: _newController.text,
      );
      if (!mounted) return;
      if (!res.success) {
        setState(() => _errorText = res.error);
        return;
      }
    } else {
      final err = await widget.pinAuthService.setPin(_newController.text);
      if (!mounted) return;
      if (err != null) {
        setState(() => _errorText = err);
        return;
      }
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.hasPin ? 'Change 4-Digit PIN' : 'Set 4-Digit PIN'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.hasPin) ...[
              TextField(
                key: const Key('current_pin_field'),
                controller: _currentController,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Current 4-Digit PIN',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              key: const Key('new_pin_field'),
              controller: _newController,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'New 4-Digit PIN',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('confirm_pin_field'),
              controller: _confirmController,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Confirm New 4-Digit PIN',
                border: OutlineInputBorder(),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: TextStyle(
                  color: Colors.red.shade800,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('save_pin_button'),
          onPressed: _save,
          child: const Text('Save PIN'),
        ),
      ],
    );
  }
}

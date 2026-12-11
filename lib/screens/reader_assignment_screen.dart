// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../models/book.dart';
import '../models/user_profile.dart';
import '../models/reader_category.dart';
import '../models/reader.dart';
import '../models/day_configuration.dart';
import '../models/reading_session.dart';
import '../services/data_service.dart';
import 'profile_screen.dart';

class ReaderAssignmentScreen extends StatefulWidget {
  final Book book;
  final UserProfile userProfile;
  final ReadingSession? session;
  final int selectedDay;
  final bool isReadOnly;

  const ReaderAssignmentScreen({
    super.key,
    required this.book,
    required this.userProfile,
    this.session,
    required this.selectedDay,
    this.isReadOnly = false,
  });

  @override
  State<ReaderAssignmentScreen> createState() => _ReaderAssignmentScreenState();
}

class _ReaderAssignmentScreenState extends State<ReaderAssignmentScreen> {
  final DataService _dataService = DataService();
  final TextEditingController _nameController = TextEditingController();
  final GlobalKey<FormFieldState<String>> _categoryFieldKey =
      GlobalKey<FormFieldState<String>>();
  final DateFormat _timeFormat = DateFormat('hh:mm a');
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');

  ReadingSession? _session;
  List<Reader> _allReaders = [];
  List<Reader> _readers = [];
  List<ReaderCategory> _categories = [];
  List<DayConfiguration> _dayConfigs = [];
  int _currentLine = 1;
  int _currentParagraph = 1;
  int _currentChapter = 1;
  late int _currentDay;
  String? _selectedCategoryId;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _currentDay = widget.selectedDay;
    _loadData();
  }

  ({int line, int paragraph, int chapter}) _computeNextStartingPositions(
    List<Reader> allReaders,
    int dayNumber,
  ) {
    final readersUpToDay = allReaders.where((r) => r.dayNumber <= dayNumber).toList();
    if (readersUpToDay.isEmpty) {
      return (line: 1, paragraph: 1, chapter: 1);
    }

    final maxLine = readersUpToDay.map((r) => r.endLine).reduce((a, b) => a > b ? a : b);
    final maxParagraph =
        readersUpToDay.map((r) => r.endParagraph).reduce((a, b) => a > b ? a : b);
    final maxChapter =
        readersUpToDay.map((r) => r.endChapter).reduce((a, b) => a > b ? a : b);

    return (
      line: maxLine + 1,
      paragraph: maxParagraph + 1,
      chapter: maxChapter + 1,
    );
  }

  Future<void> _loadData() async {
    final allReaders = _session != null
        ? await _dataService.loadSessionReaders(_session!.id)
        : await _dataService.loadReaders(widget.book.id);

    // Load session-specific config if session exists, otherwise load book defaults
    List<ReaderCategory> categories;
    List<DayConfiguration> dayConfigs;

    if (_session != null) {
      categories = await _dataService.loadSessionCategories(_session!.id)
          ?? await _dataService.loadCategories(widget.book.id);
      dayConfigs = await _dataService.loadSessionDayConfig(_session!.id)
          ?? await _dataService.loadDayConfigurations(widget.book.id, widget.book.totalDays);
    } else {
      categories = await _dataService.loadCategories(widget.book.id);
      dayConfigs = await _dataService.loadDayConfigurations(widget.book.id, widget.book.totalDays);
    }

    final readersForDay = allReaders.where((r) => r.dayNumber == _currentDay).toList();
    final next = _computeNextStartingPositions(allReaders, _currentDay);

    if (!mounted) return;
    setState(() {
      _allReaders = allReaders;
      _readers = readersForDay;
      _currentLine = next.line;
      _currentParagraph = next.paragraph;
      _currentChapter = next.chapter;
      _categories = categories;
      _dayConfigs = dayConfigs;
      _isLoading = false;
    });
  }

  Future<void> _addReader() async {
    if (widget.isReadOnly) return;

    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter reader name')),
      );
      return;
    }

    if (trimmedName.length < AppConstants.minReaderNameLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Reader name must be at least ${AppConstants.minReaderNameLength} characters',
          ),
        ),
      );
      return;
    }

    if (trimmedName.length > AppConstants.maxReaderNameLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Reader name must be at most ${AppConstants.maxReaderNameLength} characters',
          ),
        ),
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

    // Check if adding this reader would exceed day limit (cumulative for _currentDay)
    while (_currentDay <= _dayConfigs.length) {
      final dayConfig = _dayConfigs[_currentDay - 1];

      int totalLines = 0;
      int totalParagraphs = 0;
      int totalChapters = 0;
      for (final reader in _allReaders.where((r) => r.dayNumber == _currentDay)) {
        totalLines += reader.totalLines;
        totalParagraphs += reader.totalParagraphs;
        totalChapters += reader.totalChapters;
      }

      final newTotalLines = totalLines + category.lineCount;
      final newTotalParagraphs = totalParagraphs + category.paragraphCount;
      final newTotalChapters = totalChapters + category.chapterCount;

      final exceedsLimit = newTotalLines > dayConfig.maxLines ||
          newTotalParagraphs > dayConfig.maxParagraphs ||
          newTotalChapters > dayConfig.maxChapters;

      if (!exceedsLimit) {
        break;
      }

      if (!mounted) return;

      if (_currentDay >= widget.book.totalDays) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Final Day Limit Reached'),
            content: Text(
              'Adding this reader would exceed Day $_currentDay limits:\n'
              'Lines: ${dayConfig.maxLines}\n'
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
            'Lines: ${dayConfig.maxLines}\n'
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

      if (shouldContinue != true) {
        return;
      }

      final nextDay = _currentDay + 1;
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
            'Lines ${reader.startLine}-${reader.endLine}\n'
            'Paragraphs ${reader.startParagraph}-${reader.endParagraph}\n'
            'Chapters ${reader.startChapter}-${reader.endChapter}',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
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
    if (widget.isReadOnly) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Readers?'),
        content: Text(
          _session != null
              ? 'This will remove all reader assignments in "${_session!.name}" and reset positions to Line 1, Paragraph 1, Chapter 1. Are you sure?'
              : 'This will remove all reader assignments and reset to Day 1, Line 1, Paragraph 1, Chapter 1. Are you sure?',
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

    if (confirmed == true) {
      if (_session != null) {
        _session = await _dataService.clearSessionReaders(
          _session!,
          totalDays: widget.book.totalDays,
        );
      } else {
        await _dataService.clearReaders(widget.book.id);
        await _dataService.setCurrentDay(widget.book.id, 1);
      }
      await _loadData();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All readers cleared'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _deleteReader(Reader reader) async {
    if (widget.isReadOnly) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Reader?'),
        content: Text(
          'Remove ${reader.name} from the assignment list?\n\n'
          'Lines ${reader.startLine}-${reader.endLine}\n'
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

    if (confirmed == true) {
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    int usedLinesForDay = 0;
    int usedParagraphsForDay = 0;
    int usedChaptersForDay = 0;
    for (final reader in _readers) {
      usedLinesForDay += reader.totalLines;
      usedParagraphsForDay += reader.totalParagraphs;
      usedChaptersForDay += reader.totalChapters;
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _session != null ? _session!.name : '${widget.book.displayName} - Readers',
              style: const TextStyle(fontSize: 18),
            ),
            if (_session != null)
              Text(
                '${widget.book.displayName} • Day $_currentDay',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          if (!widget.isReadOnly) ...[
            IconButton(
              icon: const Icon(Icons.settings),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ProfileScreen(
                      userProfile: widget.userProfile,
                      selectedBookId: widget.book.id,
                    ),
                  ),
                ).then((_) => _loadData());
              },
              tooltip: 'Category Settings',
            ),
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: _allReaders.isEmpty ? null : _clearAllReaders,
              tooltip: 'Clear All Readers',
            ),
          ],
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                children: [
                  if (widget.isReadOnly)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.lock_outline, size: 18, color: Colors.amber.shade900),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Viewing Day $_currentDay in read-only mode.',
                              style: TextStyle(
                                color: Colors.amber.shade900,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Add Reader Form
                  if (!widget.isReadOnly)
                    Card(
                  margin: const EdgeInsets.all(16),
                  elevation: 4,
                  color: Colors.white.withValues(alpha: 0.90),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Add New Reader',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            'Day $_currentDay of ${widget.book.totalDays}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Reader Name',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: _categoryFieldKey,
                      initialValue: _selectedCategoryId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Category',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.category),
                      ),
                      items: _categories.map((category) {
                        return DropdownMenuItem(
                          value: category.id,
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 12,
                                backgroundColor: _getCategoryColor(category.id),
                                child: Text(
                                  category.id,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '${category.name} (${category.lineCount}L, ${category.paragraphCount}¶, ${category.chapterCount}Ch)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedCategoryId = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Next Starting:',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Line $_currentLine | ¶ $_currentParagraph | Ch $_currentChapter',
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_currentDay >= 1 && _currentDay <= _dayConfigs.length) ...[
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Day Usage:',
                                  style: TextStyle(fontSize: 12, color: Colors.grey),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '$usedLinesForDay/${_dayConfigs[_currentDay - 1].maxLines} L | '
                                    '$usedParagraphsForDay/${_dayConfigs[_currentDay - 1].maxParagraphs} ¶ | '
                                    '$usedChaptersForDay/${_dayConfigs[_currentDay - 1].maxChapters} Ch',
                                    textAlign: TextAlign.end,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 4),
                          Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Lines', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                        LinearProgressIndicator(
                                          value: _safeProgress(usedLinesForDay, _dayConfigs[_currentDay - 1].maxLines),
                                          backgroundColor: Colors.grey.shade300,
                                          valueColor: AlwaysStoppedAnimation<Color>(
                                            _safeProgress(usedLinesForDay, _dayConfigs[_currentDay - 1].maxLines) > 0.8
                                                ? Colors.orange
                                                : Colors.blue,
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
                                        const Text('Paragraphs', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                        LinearProgressIndicator(
                                          value: _safeProgress(usedParagraphsForDay, _dayConfigs[_currentDay - 1].maxParagraphs),
                                          backgroundColor: Colors.grey.shade300,
                                          valueColor: AlwaysStoppedAnimation<Color>(
                                            _safeProgress(usedParagraphsForDay, _dayConfigs[_currentDay - 1].maxParagraphs) > 0.8
                                                ? Colors.orange
                                                : Colors.green,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Chapters', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                        LinearProgressIndicator(
                                          value: _safeProgress(usedChaptersForDay, _dayConfigs[_currentDay - 1].maxChapters),
                                          backgroundColor: Colors.grey.shade300,
                                          valueColor: AlwaysStoppedAnimation<Color>(
                                            _safeProgress(usedChaptersForDay, _dayConfigs[_currentDay - 1].maxChapters) > 0.8
                                                ? Colors.orange
                                                : Colors.purple,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _addReader,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Reader'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),

            // Readers List
            if (_readers.isEmpty)
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                elevation: 2,
                color: Colors.white.withValues(alpha: 0.90),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32, horizontal: 16),
                  child: Center(
                    child: Text(
                      'No readers assigned yet',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _readers.length,
                itemBuilder: (context, index) {
                  final reader = _readers[_readers.length - 1 - index]; // Reverse order
                  final category = _categories.firstWhere(
                    (c) => c.id == reader.categoryId,
                    orElse: () => ReaderCategory(
                      id: reader.categoryId,
                      name: 'Category ${reader.categoryId}',
                      description: '',
                      lineCount: reader.totalLines,
                      paragraphCount: reader.totalParagraphs,
                      chapterCount: reader.totalChapters,
                    ),
                  );

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 2,
                    color: Colors.white.withValues(alpha: 0.90),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: _getCategoryColor(category.id),
                        child: Text(
                          category.id,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        reader.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text('Lines: ${reader.startLine}-${reader.endLine} (${reader.totalLines} lines)'),
                          Text('Paragraphs: ${reader.startParagraph}-${reader.endParagraph} (${reader.totalParagraphs} ¶)'),
                          Text('Chapters: ${reader.startChapter}-${reader.endChapter} (${reader.totalChapters} ch)'),
                          Text(
                            'Punch In: ${_timeFormat.format(reader.punchInTime)} - ${_dateFormat.format(reader.punchInTime)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                      isThreeLine: true,
                      trailing: widget.isReadOnly
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _deleteReader(reader),
                              tooltip: 'Delete reader',
                            ),
                    ),
                  );
                },
              ),
          ],
        ),
            ),
          ),
        ),
      ),
    );
  }

  Color _getCategoryColor(String categoryId) {
    switch (categoryId) {
      case 'A':
        return Colors.green;
      case 'B':
        return Colors.blue;
      case 'C':
        return Colors.orange;
      case 'D':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

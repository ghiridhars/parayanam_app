// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../models/reading_session.dart';
import '../models/book.dart';
import '../models/user_profile.dart';
import '../models/reader_category.dart';
import '../models/day_configuration.dart';
import '../services/data_service.dart';

class CreateSessionScreen extends StatefulWidget {
  final UserProfile userProfile;
  final Book? selectedBook;
  final ReadingSession? editSession;

  const CreateSessionScreen({
    super.key,
    required this.userProfile,
    this.selectedBook,
    this.editSession,
  });

  @override
  State<CreateSessionScreen> createState() => _CreateSessionScreenState();
}

class _CreateSessionScreenState extends State<CreateSessionScreen> {
  final DataService _dataService = DataService();
  final TextEditingController _nameController = TextEditingController();
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');
  
  String? _selectedBookId;
  DateTime? _startDate;
  DateTime? _endDate;
  String _selectedColor = ReadingSession.availableColors[0];
  
  List<ReaderCategory> _categories = [];
  List<DayConfiguration> _dayConfigs = [];
  final Map<String, TextEditingController> _categoryLineControllers = {};
  final Map<String, TextEditingController> _categoryParagraphControllers = {};
  final Map<String, TextEditingController> _categoryChapterControllers = {};
  final Map<int, TextEditingController> _dayConfigLineControllers = {};
  final Map<int, TextEditingController> _dayConfigParagraphControllers = {};
  final Map<int, TextEditingController> _dayConfigChapterControllers = {};
  
  bool _isLoading = false;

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
      _loadDefaults();
    } else if (widget.selectedBook != null) {
      _selectedBookId = widget.selectedBook!.id;
      _loadDefaults();
    }
  }

  DateTime _dateOnlyLocal(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  Book _resolveBook(String bookId) {
    return Book.availableBooks.firstWhere(
      (b) => b.id == bookId,
      orElse: () => Book(
        id: bookId,
        name: bookId,
        displayName: bookId,
        totalDays: 7,
        isActive: false,
      ),
    );
  }

  Color _parseColor(String colorCode) {
    final normalized = colorCode.trim().replaceFirst('#', '');
    final hex = normalized.length == 6 ? 'FF$normalized' : normalized;
    final parsed = int.tryParse(hex, radix: 16);
    return parsed != null ? Color(parsed) : Colors.deepPurple;
  }

  void _disposeConfigControllers() {
    for (var controller in _categoryLineControllers.values) {
      controller.dispose();
    }
    for (var controller in _categoryParagraphControllers.values) {
      controller.dispose();
    }
    for (var controller in _categoryChapterControllers.values) {
      controller.dispose();
    }
    for (var controller in _dayConfigLineControllers.values) {
      controller.dispose();
    }
    for (var controller in _dayConfigParagraphControllers.values) {
      controller.dispose();
    }
    for (var controller in _dayConfigChapterControllers.values) {
      controller.dispose();
    }
    _categoryLineControllers.clear();
    _categoryParagraphControllers.clear();
    _categoryChapterControllers.clear();
    _dayConfigLineControllers.clear();
    _dayConfigParagraphControllers.clear();
    _dayConfigChapterControllers.clear();
  }

  Future<void> _loadDefaults() async {
    if (_selectedBookId == null) return;

    final book = _resolveBook(_selectedBookId!);

    // Load session-specific config if editing, otherwise load book defaults
    List<ReaderCategory> categories;
    List<DayConfiguration> dayConfigs;

    if (widget.editSession != null) {
      // Editing existing session - load session-specific config
      categories = await _dataService.loadSessionCategories(widget.editSession!.id)
          ?? await _dataService.loadCategories(_selectedBookId!);
      dayConfigs = await _dataService.loadSessionDayConfig(widget.editSession!.id)
          ?? await _dataService.loadDayConfigurations(_selectedBookId!, book.totalDays);
    } else {
      // Creating new session - load book defaults
      categories = await _dataService.loadCategories(_selectedBookId!);
      dayConfigs = await _dataService.loadDayConfigurations(_selectedBookId!, book.totalDays);
    }

    if (!mounted) return;

    _disposeConfigControllers();

    // Initialize controllers
    for (var category in categories) {
      _categoryLineControllers[category.id] = TextEditingController(
        text: category.lineCount.toString(),
      );
      _categoryParagraphControllers[category.id] = TextEditingController(
        text: category.paragraphCount.toString(),
      );
      _categoryChapterControllers[category.id] = TextEditingController(
        text: category.chapterCount.toString(),
      );
    }

    for (var dayConfig in dayConfigs) {
      _dayConfigLineControllers[dayConfig.dayNumber] = TextEditingController(
        text: dayConfig.maxLines.toString(),
      );
      _dayConfigParagraphControllers[dayConfig.dayNumber] = TextEditingController(
        text: dayConfig.maxParagraphs.toString(),
      );
      _dayConfigChapterControllers[dayConfig.dayNumber] = TextEditingController(
        text: dayConfig.maxChapters.toString(),
      );
    }

    setState(() {
      _categories = categories;
      _dayConfigs = dayConfigs;
      if (widget.editSession == null && _startDate != null) {
        _endDate = DateTime(
          _startDate!.year,
          _startDate!.month,
          _startDate!.day + book.totalDays - 1,
        );
      }
    });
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

    // Validate and update categories with positive integers
    for (var category in _categories) {
      final lines = int.tryParse(_categoryLineControllers[category.id]?.text ?? '');
      final paragraphs = int.tryParse(_categoryParagraphControllers[category.id]?.text ?? '');
      final chapters = int.tryParse(_categoryChapterControllers[category.id]?.text ?? '');
      if (lines == null || lines < 1 ||
          paragraphs == null || paragraphs < 1 ||
          chapters == null || chapters < 1) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Category ${category.id} values must be at least 1'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      category.lineCount = lines;
      category.paragraphCount = paragraphs;
      category.chapterCount = chapters;
    }

    // Validate and update day configs with positive integers
    for (var dayConfig in _dayConfigs) {
      final maxLines = int.tryParse(_dayConfigLineControllers[dayConfig.dayNumber]?.text ?? '');
      final maxParagraphs = int.tryParse(_dayConfigParagraphControllers[dayConfig.dayNumber]?.text ?? '');
      final maxChapters = int.tryParse(_dayConfigChapterControllers[dayConfig.dayNumber]?.text ?? '');
      if (maxLines == null || maxLines < 1 ||
          maxParagraphs == null || maxParagraphs < 1 ||
          maxChapters == null || maxChapters < 1) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Day ${dayConfig.dayNumber} limits must be at least 1'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      dayConfig.maxLines = maxLines;
      dayConfig.maxParagraphs = maxParagraphs;
      dayConfig.maxChapters = maxChapters;
    }

    setState(() => _isLoading = true);

    try {
      final session = ReadingSession(
        id: widget.editSession?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        name: trimmedName,
        bookId: _selectedBookId!,
        startDate: _dateOnlyLocal(_startDate!),
        endDate: _dateOnlyLocal(_endDate!),
        userProfileId: widget.userProfile.id,
        readerIds: widget.editSession?.readerIds ?? [],
        colorCode: _selectedColor,
      );

      await _dataService.saveReadingSession(session);
      await _dataService.saveSessionCategories(session.id, _categories);
      await _dataService.saveSessionDayConfig(session.id, _dayConfigs);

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
                  
                  // Book Selection
                  DropdownButtonFormField<String>(
                    initialValue: _selectedBookId,
                    decoration: const InputDecoration(
                      labelText: 'Select Book',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.book),
                    ),
                    items: Book.getActiveBooks().map((book) {
                      return DropdownMenuItem(
                        value: book.id,
                        child: Text(book.displayName),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedBookId = value;
                      });
                      _loadDefaults();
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
                    
                    // Day Configuration
                    const Text(
                      'Day Configuration',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Set maximum lines, paragraphs, and chapters for each day',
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
                                controller: _dayConfigLineControllers[dayConfig.dayNumber],
                                decoration: const InputDecoration(
                                  labelText: 'Max Lines',
                                  border: OutlineInputBorder(),
                                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _dayConfigParagraphControllers[dayConfig.dayNumber],
                                decoration: const InputDecoration(
                                  labelText: 'Max ¶',
                                  border: OutlineInputBorder(),
                                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _dayConfigChapterControllers[dayConfig.dayNumber],
                                decoration: const InputDecoration(
                                  labelText: 'Max Ch',
                                  border: OutlineInputBorder(),
                                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),
                    
                    // Reader Categories
                    const Text(
                      'Reader Categories',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Set lines, paragraphs, and chapters for each category',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ..._categories.map((category) {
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
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          category.description,
                                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _categoryLineControllers[category.id],
                                      decoration: const InputDecoration(
                                        labelText: 'Lines',
                                        border: OutlineInputBorder(),
                                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                      ),
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _categoryParagraphControllers[category.id],
                                      decoration: const InputDecoration(
                                        labelText: '¶',
                                        border: OutlineInputBorder(),
                                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                      ),
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _categoryChapterControllers[category.id],
                                      decoration: const InputDecoration(
                                        labelText: 'Ch',
                                        border: OutlineInputBorder(),
                                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
                    }),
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

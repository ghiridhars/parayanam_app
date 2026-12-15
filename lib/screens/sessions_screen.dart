// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import '../models/reading_session.dart';
import '../models/book.dart';
import '../models/user_profile.dart';
import '../services/data_service.dart';
import 'create_session_screen.dart';
import 'day_planning_screen.dart';

class SessionsScreen extends StatefulWidget {
  final UserProfile userProfile;
  final Book? selectedBook;

  const SessionsScreen({
    super.key,
    required this.userProfile,
    this.selectedBook,
  });

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  final DataService _dataService = DataService();
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');
  final DateFormat _monthFormat = DateFormat('MMMM yyyy');
  
  List<ReadingSession> _allSessions = [];
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  bool _isLoading = true;
  bool _filterByDay = false; // Track if filtering by specific day or showing month view

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    final sessions = await _dataService.getAllReadingSessions();
    if (!mounted) return;
    setState(() {
      _allSessions = sessions;
      _isLoading = false;
    });
  }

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

  List<ReadingSession> _getSessionsForDay(DateTime day) {
    final sessions = _allSessions.where((session) {
      return session.coversDay(day);
    }).toList();

    // Filter by selected book if specified
    if (widget.selectedBook != null) {
      sessions.retainWhere((s) => s.bookId == widget.selectedBook!.id);
    }

    sessions.sort((a, b) => a.startDay.compareTo(b.startDay));
    return sessions;
  }

  List<ReadingSession> _getSessionsForMonth(DateTime month) {
    final firstDayOfMonth = DateTime(month.year, month.month, 1);
    final lastDayOfMonth = DateTime(month.year, month.month + 1, 0);

    final sessions = _allSessions.where((session) {
      return session.overlapsRange(firstDayOfMonth, lastDayOfMonth);
    }).toList();

    // Filter by selected book if specified
    if (widget.selectedBook != null) {
      sessions.retainWhere((s) => s.bookId == widget.selectedBook!.id);
    }

    // Sort by start date
    sessions.sort((a, b) => a.startDay.compareTo(b.startDay));

    return sessions;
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
        title: Text(widget.selectedBook != null 
            ? '${widget.selectedBook!.displayName} Sessions'
            : 'Reading Sessions'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: widget.selectedBook?.backgroundImage != null
            ? BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(widget.selectedBook!.backgroundImage!),
                  fit: BoxFit.cover,
                  opacity: 0.35,
                ),
              )
            : null,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 88),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                children: [
                  // Info message when coming from book selection
                  if (widget.selectedBook != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.shade100),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.blue.shade700),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Select a session to plan days or assign readers. Create a new session if none exists.',
                              style: TextStyle(
                                color: Colors.blue.shade700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Calendar View
                  Card(
                    margin: const EdgeInsets.all(16),
                    elevation: 4,
                    color: Colors.white.withValues(alpha: 0.90),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
                      child: TableCalendar(
                        firstDay: DateTime.utc(2020, 1, 1),
                        lastDay: DateTime.utc(2050, 12, 31),
                        focusedDay: _focusedDay,
                        selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                        calendarFormat: CalendarFormat.month,
                        startingDayOfWeek: StartingDayOfWeek.monday,
                        daysOfWeekHeight: 24,
                        headerStyle: const HeaderStyle(
                          formatButtonVisible: false,
                          titleCentered: true,
                        ),
                        calendarStyle: CalendarStyle(
                          markersMaxCount: 3,
                          markerDecoration: const BoxDecoration(
                            color: Colors.blue,
                            shape: BoxShape.circle,
                          ),
                          todayDecoration: BoxDecoration(
                            color: Colors.orange.withAlpha(128),
                            shape: BoxShape.circle,
                          ),
                          selectedDecoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        eventLoader: _getSessionsForDay,
                        onDaySelected: (selectedDay, focusedDay) {
                          setState(() {
                            _selectedDay = selectedDay;
                            _focusedDay = focusedDay;
                            _filterByDay = true;
                          });
                        },
                        onPageChanged: (focusedDay) {
                          setState(() {
                            _focusedDay = focusedDay;
                            _filterByDay = false;
                            _selectedDay = null;
                          });
                        },
                        calendarBuilders: CalendarBuilders(
                          markerBuilder: (context, date, sessions) {
                            if (sessions.isEmpty) return null;

                            final typedSessions = sessions.cast<ReadingSession>();

                            return Positioned(
                              bottom: 3,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: typedSessions.take(3).map((session) {
                                  return Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 1),
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _parseColor(session.colorCode),
                                    ),
                                  );
                                }).toList(),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  // Header with view toggle
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _filterByDay && _selectedDay != null
                                ? 'Sessions on ${_dateFormat.format(_selectedDay!)}'
                                : 'All Sessions in ${_monthFormat.format(_focusedDay)}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (_filterByDay && _selectedDay != null)
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                _filterByDay = false;
                                _selectedDay = null;
                              });
                            },
                            icon: const Icon(Icons.view_list, size: 18),
                            label: const Text('Show All Month'),
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Sessions list
                  _buildSessionsList(),
                ],
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CreateSessionScreen(
                userProfile: widget.userProfile,
                selectedBook: widget.selectedBook,
                initialStartDate: _selectedDay,
              ),
            ),
          );
          
          if (result == true) {
            _loadSessions();
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('New Session'),
      ),
    );
  }

  Widget _buildSessionsList() {
    // Get sessions based on filter mode
    final List<ReadingSession> sessionsToShow;
    
    if (_filterByDay && _selectedDay != null) {
      // Day view: show only sessions for the selected day
      sessionsToShow = _getSessionsForDay(_selectedDay!);
    } else {
      // Month view: show all sessions in the current month
      sessionsToShow = _getSessionsForMonth(_focusedDay);
    }
    
    // Filter by selected book if specified (already done in helper methods)
    final filteredSessions = sessionsToShow;
    
    if (filteredSessions.isEmpty) {
      return Card(
        margin: const EdgeInsets.all(16),
        elevation: 2,
        color: Colors.white.withValues(alpha: 0.90),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.event_busy,
                  size: 56,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  _filterByDay && _selectedDay != null
                      ? (widget.selectedBook != null
                          ? 'No ${widget.selectedBook!.displayName} sessions on ${_dateFormat.format(_selectedDay!)}'
                          : 'No sessions on ${_dateFormat.format(_selectedDay!)}')
                      : (widget.selectedBook != null
                          ? 'No ${widget.selectedBook!.displayName} sessions in ${_monthFormat.format(_focusedDay)}'
                          : 'No sessions in ${_monthFormat.format(_focusedDay)}'),
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey.shade700,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: filteredSessions.length,
      itemBuilder: (context, index) {
        final session = filteredSessions[index];
        final book = _resolveBook(session.bookId);
        final sessionColor = _parseColor(session.colorCode);
        
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          color: Colors.white.withValues(alpha: 0.90),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border(
                left: BorderSide(
                  color: sessionColor,
                  width: 4,
                ),
              ),
            ),
            child: InkWell(
              onTap: () => _showSessionDetails(session, book),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            session.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildStatusChip(session),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.book, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Expanded(child: Text(book.displayName)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.calendar_today, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${_dateFormat.format(session.startDate)} - ${_dateFormat.format(session.endDate)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.people, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Expanded(child: Text('${session.readerIds.length} readers')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatusChip(ReadingSession session) {
    String label;
    Color color;
    
    if (session.isActive()) {
      label = 'Active';
      color = Colors.green;
    } else if (session.isUpcoming()) {
      label = 'Upcoming';
      color = Colors.blue;
    } else {
      label = 'Completed';
      color = Colors.grey;
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(51),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  void _showSessionDetails(ReadingSession session, Book book) {
    final sessionColor = _parseColor(session.colorCode);
    final isCompleted = session.isCompleted();
    final isUpcoming = session.isUpcoming();
    final actionLabel = isCompleted
        ? 'View Session (Completed)'
        : (isUpcoming ? 'Plan / Assign Readers' : 'Assign Readers');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (sheetContext, scrollController) => SingleChildScrollView(
          controller: scrollController,
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 40,
                      decoration: BoxDecoration(
                        color: sessionColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            session.name,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            book.displayName,
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildStatusChip(session),
                  ],
                ),
                const SizedBox(height: 24),
                if (session.hasSeparateMahatmyamDay)
                  _buildDetailRow(
                    Icons.nights_stay,
                    'Mahatmyam Eve',
                    _dateFormat.format(session.dateForDay(0)),
                  ),
                _buildDetailRow(Icons.calendar_today, 'Start Date', _dateFormat.format(session.startDate)),
                _buildDetailRow(Icons.event, 'End Date', _dateFormat.format(session.endDate)),
                if (session.sponsorName != null && session.sponsorName!.isNotEmpty)
                  _buildDetailRow(Icons.star_outline, 'Sponsor', session.sponsorName!),
                _buildDetailRow(Icons.people, 'Total Readers', '${session.readerIds.length}'),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(sheetContext); // Close modal first
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => CreateSessionScreen(
                                userProfile: widget.userProfile,
                                selectedBook: widget.selectedBook,
                                editSession: session,
                              ),
                            ),
                          );
                          
                          if (result == true && mounted) {
                            _loadSessions();
                          }
                        },
                        icon: const Icon(Icons.edit),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final confirmed = await showDialog<bool>(
                            context: sheetContext,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Delete Session'),
                              content: const Text('Are you sure you want to delete this session? This action cannot be undone.'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext, false),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext, true),
                                  child: const Text('Delete', style: TextStyle(color: Colors.red)),
                                ),
                              ],
                            ),
                          );
                          
                          if (confirmed == true) {
                            await _dataService.deleteReadingSession(session.id);
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                            if (!mounted) return;
                            _loadSessions();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Session deleted')),
                            );
                          }
                        },
                        icon: const Icon(Icons.delete, color: Colors.red),
                        label: const Text('Delete', style: TextStyle(color: Colors.red)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Plan / Assign Readers button (full width)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(sheetContext);
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => DayPlanningScreen(
                            session: session,
                            book: book,
                            userProfile: widget.userProfile,
                            isReadOnly: isCompleted,
                          ),
                        ),
                      );
                      if (mounted) {
                        _loadSessions();
                      }
                    },
                    icon: Icon(isCompleted ? Icons.visibility : Icons.assignment_ind),
                    label: Text(actionLabel),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      backgroundColor: isCompleted
                          ? Colors.grey.shade700
                          : Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade600),
          const SizedBox(width: 12),
          Text(
            '$label:',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../models/reading_session.dart';
import '../models/book.dart';
import '../models/user_profile.dart';
import '../models/day_status.dart';
import '../models/day_configuration.dart';
import '../services/data_service.dart';
import 'reader_assignment_screen.dart';
import 'create_session_screen.dart';

class DayPlanningScreen extends StatefulWidget {
  final ReadingSession session;
  final Book book;
  final UserProfile userProfile;
  final bool isReadOnly;

  const DayPlanningScreen({
    super.key,
    required this.session,
    required this.book,
    required this.userProfile,
    this.isReadOnly = false,
  });

  @override
  State<DayPlanningScreen> createState() => _DayPlanningScreenState();
}

class _DayPlanningScreenState extends State<DayPlanningScreen> {
  final DataService _dataService = DataService();
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');
  
  late ReadingSession _session;
  List<DayStatus> _dayStatuses = [];
  List<DayConfiguration> _dayConfigs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _loadDayStatuses();
  }

  Color _parseColor(String colorCode) {
    final normalized = colorCode.trim().replaceFirst('#', '');
    final hex = normalized.length == 6 ? 'FF$normalized' : normalized;
    final parsed = int.tryParse(hex, radix: 16);
    return parsed != null ? Color(parsed) : Colors.deepPurple;
  }

  Future<void> _loadDayStatuses() async {
    final sessions = await _dataService.getAllReadingSessions();
    final latestSession = sessions.where((s) => s.id == _session.id).firstOrNull;
    final statuses = await _dataService.loadDayStatuses(_session.id, widget.book.totalDays);
    final sessionReaders = await _dataService.loadSessionReaders(_session.id);

    // Ensure readersCount matches persisted session readers
    final syncedStatuses = statuses.map((status) {
      final count = sessionReaders.where((r) => r.dayNumber == status.dayNumber).length;
      return status.readersCount == count ? status : status.copyWith(readersCount: count);
    }).toList();

    // Load session-specific day configurations (not book defaults)
    final configs = await _dataService.loadSessionDayConfig(_session.id)
        ?? await _dataService.loadDayConfigurations(widget.book.id, widget.book.totalDays);

    if (!mounted) return;
    setState(() {
      if (latestSession != null) {
        _session = latestSession;
      }
      _dayStatuses = syncedStatuses;
      _dayConfigs = configs;
      _isLoading = false;
    });
  }

  Future<void> _toggleDayStatus(DayStatus dayStatus) async {
    if (widget.isReadOnly) return;
    if (dayStatus.isDone) {
      // Unmark as done
      final updated = dayStatus.copyWith(isDone: false);
      await _dataService.saveDayStatuses(_session.id, _updateStatus(updated));
      await _loadDayStatuses();
    } else {
      // Mark as done with confirmation
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Mark Day as Done?'),
          content: Text('Mark Day ${dayStatus.dayNumber} as completed?\n\nNo further reader assignments will be allowed for this day.'),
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
        await _dataService.saveDayStatuses(_session.id, _updateStatus(updated));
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
  }

  List<DayStatus> _updateStatus(DayStatus updated) {
    return _dayStatuses.map((s) => s.dayNumber == updated.dayNumber ? updated : s).toList();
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
      Navigator.pop(context, true); // Return to sessions screen to refresh
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final sessionColor = _parseColor(_session.colorCode);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _session.name,
              style: const TextStyle(fontSize: 18),
            ),
            Text(
              widget.book.displayName,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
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
                      sessionColor.withAlpha(40),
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
                            ),
                          ),
                        ).then((_) => _loadDayStatuses());
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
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
                                    : sessionColor.withAlpha(51),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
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
                                      fontSize: dayStatus.isDone ? 16 : 20,
                                      fontWeight: FontWeight.bold,
                                      color: dayStatus.isDone ? Colors.white : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                                  const SizedBox(height: 6),
                                  Text(
                                    'Limits: ${dayConfig.maxLines} lines, ${dayConfig.maxParagraphs} ¶, ${dayConfig.maxChapters} ch',
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${dayStatus.readersCount} reader${dayStatus.readersCount == 1 ? '' : 's'} assigned',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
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
                                              color: Colors.green.shade700,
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
                            const SizedBox(width: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!widget.isReadOnly)
                                  IconButton(
                                    icon: Icon(
                                      dayStatus.isDone ? Icons.undo : Icons.check,
                                      color: dayStatus.isDone
                                          ? Colors.orange
                                          : Colors.green,
                                    ),
                                    onPressed: () => _toggleDayStatus(dayStatus),
                                    tooltip: dayStatus.isDone
                                        ? 'Unmark as done'
                                        : 'Mark as done',
                                  ),
                                const Icon(Icons.arrow_forward_ios, size: 18),
                              ],
                            ),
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

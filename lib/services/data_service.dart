import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/bhagavatam_schedule.dart';
import '../models/carry_forward_record.dart';
import '../models/reader_category.dart';
import '../models/reader.dart';
import '../models/saved_reader.dart';
import '../models/user_profile.dart';
import '../models/day_configuration.dart';
import '../models/reading_session.dart';
import '../models/day_status.dart';
import '../models/waitlist_entry.dart';
import '../core/constants/storage_keys.dart';
import '../core/utils/app_logger.dart';
import '../core/errors/exceptions.dart';

class DataService {
  // User Profile Methods
  Future<String?> getCurrentUserEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(StorageKeys.currentUserEmail);
    } catch (e, stackTrace) {
      AppLogger.error('Failed to get current user email', e, stackTrace);
      return null;
    }
  }

  Future<UserProfile?> getCurrentUserProfile() async {
    try {
      final email = await getCurrentUserEmail();
      if (email == null) return null;
      
      final prefs = await SharedPreferences.getInstance();
      final userKey = StorageKeys.userProfile(email);
      final userString = prefs.getString(userKey);
      
      if (userString == null) {
        AppLogger.warning('Current user profile not found', email);
        return null;
      }
      
      return UserProfile.fromJson(jsonDecode(userString));
    } catch (e, stackTrace) {
      AppLogger.error('Failed to get current user profile', e, stackTrace);
      return null;
    }
  }

  Future<bool> isUserLoggedIn() async {
    final email = await getCurrentUserEmail();
    return email != null;
  }

  // Set demo user for demo mode
  Future<void> setDemoUser(UserProfile profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Save user profile
      final userKey = StorageKeys.userProfile(profile.email);
      await prefs.setString(userKey, jsonEncode(profile.toJson()));
      
      // Set as current user
      await prefs.setString(StorageKeys.currentUserEmail, profile.email);
      
      AppLogger.info('Demo user set', profile.email);
    } catch (e, stackTrace) {
      AppLogger.error('Failed to set demo user', e, stackTrace);
      rethrow;
    }
  }

  // Save categories for a book
  Future<void> saveCategories(String bookId, List<ReaderCategory> categories) async {
    try {
      AppLogger.data('Saving', 'categories for $bookId');
      final prefs = await SharedPreferences.getInstance();
      final categoriesJson = categories.map((c) => c.toJson()).toList();
      await prefs.setString(StorageKeys.categories(bookId), jsonEncode(categoriesJson));
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save categories', e, stackTrace);
      throw StorageException('Failed to save categories', originalError: e);
    }
  }

  // Load categories for a book
  Future<List<ReaderCategory>> loadCategories(String bookId) async {
    try {
      AppLogger.data('Loading', 'categories for $bookId');
      final prefs = await SharedPreferences.getInstance();
      final categoriesString = prefs.getString(StorageKeys.categories(bookId));
      
      if (categoriesString == null) {
        AppLogger.debug('No categories found, returning defaults');
        return ReaderCategory.getDefaultCategories();
      }
      
      final List<dynamic> categoriesJson = jsonDecode(categoriesString);
      return categoriesJson.map((c) => ReaderCategory.fromJson(c)).toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load categories', e, stackTrace);
      return ReaderCategory.getDefaultCategories();
    }
  }

  // Save readers for a book
  Future<void> saveReaders(String bookId, List<Reader> readers) async {
    try {
      AppLogger.data('Saving', 'readers for $bookId', '${readers.length} readers');
      final prefs = await SharedPreferences.getInstance();
      final readersJson = readers.map((r) => r.toJson()).toList();
      await prefs.setString(StorageKeys.readers(bookId), jsonEncode(readersJson));
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save readers', e, stackTrace);
      throw StorageException('Failed to save readers', originalError: e);
    }
  }

  // Load readers for a book
  Future<List<Reader>> loadReaders(String bookId) async {
    try {
      AppLogger.data('Loading', 'readers for $bookId');
      final prefs = await SharedPreferences.getInstance();
      final readersString = prefs.getString(StorageKeys.readers(bookId));
      
      if (readersString == null) {
        AppLogger.debug('No readers found');
        return [];
      }
      
      final List<dynamic> readersJson = jsonDecode(readersString);
      return readersJson.map((r) => Reader.fromJson(r)).toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load readers', e, stackTrace);
      return [];
    }
  }

  // Get current line number for a book
  Future<int> getCurrentLine(String bookId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(StorageKeys.currentLine(bookId)) ?? 1;
    } catch (e, stackTrace) {
      AppLogger.error('Failed to get current line', e, stackTrace);
      return 1;
    }
  }

  // Set current line number for a book
  Future<void> setCurrentLine(String bookId, int lineNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(StorageKeys.currentLine(bookId), lineNumber);
    } catch (e, stackTrace) {
      AppLogger.error('Failed to set current line', e, stackTrace);
      throw StorageException('Failed to set current line', originalError: e);
    }
  }

  // Get current paragraph number for a book
  Future<int> getCurrentParagraph(String bookId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(StorageKeys.currentParagraph(bookId)) ?? 1;
    } catch (e, stackTrace) {
      AppLogger.error('Failed to get current paragraph', e, stackTrace);
      return 1;
    }
  }

  // Set current paragraph number for a book
  Future<void> setCurrentParagraph(String bookId, int paragraphNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(StorageKeys.currentParagraph(bookId), paragraphNumber);
    } catch (e, stackTrace) {
      AppLogger.error('Failed to set current paragraph', e, stackTrace);
      throw StorageException('Failed to set current paragraph', originalError: e);
    }
  }

  // Get current chapter number for a book
  Future<int> getCurrentChapter(String bookId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(StorageKeys.currentChapter(bookId)) ?? 1;
    } catch (e, stackTrace) {
      AppLogger.error('Failed to get current chapter', e, stackTrace);
      return 1;
    }
  }

  // Set current chapter number for a book
  Future<void> setCurrentChapter(String bookId, int chapterNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(StorageKeys.currentChapter(bookId), chapterNumber);
    } catch (e, stackTrace) {
      AppLogger.error('Failed to set current chapter', e, stackTrace);
      throw StorageException('Failed to set current chapter', originalError: e);
    }
  }

  void _assertUniqueAdhyayam(List<Reader> existing, Reader candidate) {
    if (candidate.hasAdhyayamAssignment &&
        existing.any((r) => r.adhyayamId == candidate.adhyayamId)) {
      throw ValidationException(
        '${candidate.adhyayamLabel} is already assigned to another reader',
      );
    }
  }

  // Add a new reader and update current line, paragraph, and chapter for legacy readers
  Future<void> addReader(Reader reader) async {
    final readers = await loadReaders(reader.bookId);
    _assertUniqueAdhyayam(readers, reader);
    readers.add(reader);
    await saveReaders(reader.bookId, readers);
    if (!reader.hasAdhyayamAssignment) {
      await setCurrentLine(reader.bookId, reader.endLine + 1);
      await setCurrentParagraph(reader.bookId, reader.endParagraph + 1);
      // Set current chapter to the next after the last assigned
      await setCurrentChapter(reader.bookId, reader.endChapter + 1);
    }
  }

  /// Recalculates contiguous line, paragraph, and chapter positions across days
  /// for legacy counter-based readers while preserving relative reader order
  /// within each day. Readers assigned to an atomic Adhyayam are preserved as-is.
  static List<Reader> recalculateReaderPositions(List<Reader> readers) {
    if (readers.isEmpty) return [];

    // Group stably by dayNumber ascending
    final indexed = readers.asMap().entries.toList()
      ..sort((a, b) {
        final dayCmp = a.value.dayNumber.compareTo(b.value.dayNumber);
        return dayCmp != 0 ? dayCmp : a.key.compareTo(b.key);
      });

    int nextLine = 1;
    int nextParagraph = 1;
    int nextChapter = 1;
    final updated = <Reader>[];

    for (final entry in indexed) {
      final r = entry.value;
      if (r.hasAdhyayamAssignment) {
        updated.add(r);
        continue;
      }

      final lineCount = r.totalLines;
      final paragraphCount = r.totalParagraphs;
      final chapterCount = r.totalChapters;

      final startLine = nextLine;
      final endLine = lineCount > 0 ? startLine + lineCount - 1 : startLine - 1;
      final startParagraph = nextParagraph;
      final endParagraph =
          paragraphCount > 0 ? startParagraph + paragraphCount - 1 : startParagraph - 1;
      final startChapter = nextChapter;
      final endChapter =
          chapterCount > 0 ? startChapter + chapterCount - 1 : startChapter - 1;

      updated.add(r.copyWith(
        startLine: startLine,
        endLine: endLine,
        startParagraph: startParagraph,
        endParagraph: endParagraph,
        startChapter: startChapter,
        endChapter: endChapter,
      ));

      nextLine = endLine + 1;
      nextParagraph = endParagraph + 1;
      nextChapter = endChapter + 1;
    }

    return updated;
  }

  // Delete a specific reader and recalculate positions
  Future<void> deleteReader(String bookId, String readerId) async {
    final readers = await loadReaders(bookId);
    final readerIndex = readers.indexWhere((r) => r.id == readerId);

    if (readerIndex == -1) {
      return; // Reader not found
    }

    final removed = readers.removeAt(readerIndex);
    final recalculated = recalculateReaderPositions(readers);
    await saveReaders(bookId, recalculated);

    // Update current line, paragraph, and chapter only when a legacy reader was removed
    if (!removed.hasAdhyayamAssignment) {
      final lastLegacyReader =
          recalculated.where((r) => !r.hasAdhyayamAssignment).lastOrNull;
      if (lastLegacyReader == null) {
        await setCurrentLine(bookId, 1);
        await setCurrentParagraph(bookId, 1);
        await setCurrentChapter(bookId, 1);
      } else {
        await setCurrentLine(bookId, lastLegacyReader.endLine + 1);
        await setCurrentParagraph(bookId, lastLegacyReader.endParagraph + 1);
        await setCurrentChapter(bookId, lastLegacyReader.endChapter + 1);
      }
    }
  }

  // Clear all readers for a book
  Future<void> clearReaders(String bookId) async {
    try {
      AppLogger.data('Clearing', 'all readers for $bookId');
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(StorageKeys.readers(bookId));
      await setCurrentLine(bookId, 1);
      await setCurrentParagraph(bookId, 1);
      await setCurrentChapter(bookId, 1);
    } catch (e, stackTrace) {
      AppLogger.error('Failed to clear readers', e, stackTrace);
      throw StorageException('Failed to clear readers', originalError: e);
    }
  }

  // Session-Scoped Reader Methods
  Future<List<Reader>> loadSessionReaders(String sessionId) async {
    try {
      AppLogger.data('Loading', 'session readers', sessionId);
      final prefs = await SharedPreferences.getInstance();
      final readersString = prefs.getString(StorageKeys.sessionReaders(sessionId));

      if (readersString == null) {
        return [];
      }

      final List<dynamic> readersJson = jsonDecode(readersString);
      return readersJson.map((r) => Reader.fromJson(r)).toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load session readers', e, stackTrace);
      return [];
    }
  }

  Future<void> saveSessionReaders(String sessionId, List<Reader> readers) async {
    try {
      AppLogger.data('Saving', 'session readers', '$sessionId (${readers.length})');
      final prefs = await SharedPreferences.getInstance();
      final readersJson = readers.map((r) => r.toJson()).toList();
      await prefs.setString(
        StorageKeys.sessionReaders(sessionId),
        jsonEncode(readersJson),
      );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save session readers', e, stackTrace);
      throw StorageException('Failed to save session readers', originalError: e);
    }
  }

  Future<ReadingSession> _syncSessionReaderMetadata(
    ReadingSession session,
    List<Reader> readers,
    int totalDays,
  ) async {
    final updatedSession = session.copyWith(
      readerIds: readers.map((r) => r.id).toList(),
    );
    await saveReadingSession(updatedSession);

    final statuses = await loadDayStatuses(
      session.id,
      totalDays,
      includeMahatmyamDay: session.hasSeparateMahatmyamDay,
    );
    final updatedStatuses = statuses.map((status) {
      final count = readers.where((r) => r.dayNumber == status.dayNumber).length;
      return status.copyWith(readersCount: count);
    }).toList();
    await saveDayStatuses(session.id, updatedStatuses);

    return updatedSession;
  }

  Future<ReadingSession> addReaderToSession(
    ReadingSession session,
    Reader reader, {
    required int totalDays,
  }) async {
    AppLogger.data('Adding', 'reader to session ${session.id}', reader.name);
    final readers = await loadSessionReaders(session.id);
    _assertUniqueAdhyayam(readers, reader);
    readers.add(reader.copyWith(sessionId: session.id));
    await saveSessionReaders(session.id, readers);
    return _syncSessionReaderMetadata(session, readers, totalDays);
  }

  /// Atomically adds multiple readers to [session] (used for Mahatmyam bulk
  /// assignment and Sponsor pre-assignment of the 45 important Adhyayams).
  Future<ReadingSession> addReadersToSession(
    ReadingSession session,
    List<Reader> newReaders, {
    required int totalDays,
  }) async {
    if (newReaders.isEmpty) return session;
    AppLogger.data(
      'Adding',
      '${newReaders.length} readers to session',
      session.id,
    );
    final readers = await loadSessionReaders(session.id);
    final seenAdhyayamIds = <String>{
      for (final r in readers)
        if (r.hasAdhyayamAssignment) r.adhyayamId!,
    };
    for (final candidate in newReaders) {
      if (candidate.hasAdhyayamAssignment) {
        if (!seenAdhyayamIds.add(candidate.adhyayamId!)) {
          throw ValidationException(
            '${candidate.adhyayamLabel} is already assigned to another reader',
          );
        }
      }
    }
    readers.addAll(newReaders.map((r) => r.copyWith(sessionId: session.id)));
    await saveSessionReaders(session.id, readers);
    return _syncSessionReaderMetadata(session, readers, totalDays);
  }

  /// Updates an assigned reader in-place (non-session mode).
  Future<void> updateReader(Reader updatedReader) async {
    final readers = await loadReaders(updatedReader.bookId);
    final idx = readers.indexWhere((r) => r.id == updatedReader.id);
    if (idx == -1) return;
    final others = readers.where((r) => r.id != updatedReader.id).toList();
    _assertUniqueAdhyayam(others, updatedReader);
    readers[idx] = updatedReader;
    await saveReaders(updatedReader.bookId, readers);
  }

  /// Updates an assigned reader in-place within [session] without deleting/recreating.
  Future<ReadingSession> updateReaderInSession(
    ReadingSession session,
    Reader updatedReader, {
    required int totalDays,
  }) async {
    AppLogger.data(
      'Updating',
      'reader ${updatedReader.id} in session',
      session.id,
    );
    final readers = await loadSessionReaders(session.id);
    final idx = readers.indexWhere((r) => r.id == updatedReader.id);
    if (idx == -1) return session;
    final others = readers.where((r) => r.id != updatedReader.id).toList();
    _assertUniqueAdhyayam(others, updatedReader);
    readers[idx] = updatedReader.copyWith(sessionId: session.id);
    await saveSessionReaders(session.id, readers);
    return _syncSessionReaderMetadata(session, readers, totalDays);
  }

  /// Atomically replaces an existing assigned reader on an Adhyayam with a
  /// waitlisted reader and removes that waitlisted reader from the queue.
  Future<ReadingSession> swapReaderWithWaitlistEntry({
    required ReadingSession session,
    required String existingReaderId,
    required String waitlistEntryId,
    required Reader replacementReader,
    required int totalDays,
  }) async {
    AppLogger.data(
      'Swapping',
      'reader $existingReaderId with waitlist $waitlistEntryId',
      session.id,
    );
    final readers = await loadSessionReaders(session.id);
    final idx = readers.indexWhere((r) => r.id == existingReaderId);
    if (idx == -1) {
      return promoteWaitlistEntry(
        session: session,
        waitlistEntryId: waitlistEntryId,
        reader: replacementReader,
        totalDays: totalDays,
      );
    }
    final others = readers.where((r) => r.id != existingReaderId).toList();
    _assertUniqueAdhyayam(others, replacementReader);
    readers[idx] = replacementReader.copyWith(sessionId: session.id);
    await saveSessionReaders(session.id, readers);
    final updatedSession =
        await _syncSessionReaderMetadata(session, readers, totalDays);
    await removeSessionWaitlistEntry(session.id, waitlistEntryId);
    return updatedSession;
  }

  /// Renames all sponsor-assigned readers on [dayNumber] within [session].
  Future<int> renameDaySponsorReaders(
    ReadingSession session, {
    required int dayNumber,
    required String newSponsorName,
  }) async {
    final readers = await loadSessionReaders(session.id);
    int updatedCount = 0;
    final updated = readers.map((r) {
      if (r.dayNumber == dayNumber && r.isSponsorAssignment) {
        updatedCount++;
        return r.copyWith(name: newSponsorName);
      }
      return r;
    }).toList();
    if (updatedCount > 0) {
      await saveSessionReaders(session.id, updated);
    }
    return updatedCount;
  }

  // Waitlist Methods
  Future<List<WaitlistEntry>> loadSessionWaitlist(String sessionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(StorageKeys.sessionWaitlist(sessionId));
      if (raw == null) return [];
      final List<dynamic> decoded = jsonDecode(raw);
      return decoded
          .map((e) => WaitlistEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load session waitlist', e, stackTrace);
      return [];
    }
  }

  Future<void> saveSessionWaitlist(
    String sessionId,
    List<WaitlistEntry> entries,
  ) async {
    try {
      AppLogger.data(
        'Saving',
        'session waitlist',
        '$sessionId (${entries.length})',
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        StorageKeys.sessionWaitlist(sessionId),
        jsonEncode(entries.map((e) => e.toJson()).toList()),
      );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save session waitlist', e, stackTrace);
      throw StorageException('Failed to save waitlist', originalError: e);
    }
  }

  Future<List<WaitlistEntry>> addSessionWaitlistEntry(
    String sessionId,
    WaitlistEntry entry,
  ) async {
    final entries = await loadSessionWaitlist(sessionId);
    entries.add(entry);
    await saveSessionWaitlist(sessionId, entries);
    return entries;
  }

  Future<List<WaitlistEntry>> removeSessionWaitlistEntry(
    String sessionId,
    String entryId,
  ) async {
    final entries = await loadSessionWaitlist(sessionId);
    entries.removeWhere((e) => e.id == entryId);
    await saveSessionWaitlist(sessionId, entries);
    return entries;
  }

  /// Promotes a waitlisted reader into an Adhyayam assignment atomically:
  /// assigns the reader first (rejecting duplicates cleanly), then removes
  /// the waitlist entry.
  Future<ReadingSession> promoteWaitlistEntry({
    required ReadingSession session,
    required String waitlistEntryId,
    required Reader reader,
    required int totalDays,
  }) async {
    final updatedSession = await addReaderToSession(
      session,
      reader,
      totalDays: totalDays,
    );
    await removeSessionWaitlistEntry(session.id, waitlistEntryId);
    return updatedSession;
  }

  Future<ReadingSession> deleteReaderFromSession(
    ReadingSession session,
    String readerId, {
    required int totalDays,
  }) async {
    AppLogger.data('Deleting', 'reader $readerId from session', session.id);
    final readers = await loadSessionReaders(session.id);
    final readerIndex = readers.indexWhere((r) => r.id == readerId);
    if (readerIndex == -1) {
      return session;
    }

    readers.removeAt(readerIndex);
    final recalculated = recalculateReaderPositions(readers);
    await saveSessionReaders(session.id, recalculated);
    return _syncSessionReaderMetadata(session, recalculated, totalDays);
  }

  Future<ReadingSession> clearSessionReaders(
    ReadingSession session, {
    required int totalDays,
  }) async {
    try {
      AppLogger.data('Clearing', 'session readers', session.id);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(StorageKeys.sessionReaders(session.id));
      return await _syncSessionReaderMetadata(session, const [], totalDays);
    } catch (e, stackTrace) {
      AppLogger.error('Failed to clear session readers', e, stackTrace);
      throw StorageException('Failed to clear session readers', originalError: e);
    }
  }

  // Day Configuration Methods
  Future<void> saveDayConfigurations(String bookId, List<DayConfiguration> configurations) async {
    try {
      AppLogger.data('Saving', 'day configurations for $bookId');
      final prefs = await SharedPreferences.getInstance();
      final configurationsJson = configurations.map((c) => c.toJson()).toList();
      await prefs.setString(StorageKeys.dayConfig(bookId), jsonEncode(configurationsJson));
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save day configurations', e, stackTrace);
      throw StorageException('Failed to save day configurations', originalError: e);
    }
  }

  Future<List<DayConfiguration>> loadDayConfigurations(String bookId, int totalDays) async {
    try {
      AppLogger.data('Loading', 'day configurations for $bookId');
      final prefs = await SharedPreferences.getInstance();
      final configurationsString = prefs.getString(StorageKeys.dayConfig(bookId));
      
      if (configurationsString == null) {
        AppLogger.debug('No day configs found, returning defaults');
        return DayConfiguration.getDefaultConfigurations(totalDays);
      }
      
      final List<dynamic> configurationsJson = jsonDecode(configurationsString);
      return configurationsJson.map((c) => DayConfiguration.fromJson(c)).toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load day configurations', e, stackTrace);
      return DayConfiguration.getDefaultConfigurations(totalDays);
    }
  }

  // Set current day for a book
  Future<void> setCurrentDay(String bookId, int dayNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(StorageKeys.currentDay(bookId), dayNumber);
    } catch (e, stackTrace) {
      AppLogger.error('Failed to set current day', e, stackTrace);
      throw StorageException('Failed to set current day', originalError: e);
    }
  }

  // Reading Session Methods (User-scoped)
  Future<void> saveReadingSession(ReadingSession session) async {
    try {
      AppLogger.data('Saving', 'reading session', session.id);
      final sessions = await _getAllSessionsGlobal(); // Get all sessions
      final index = sessions.indexWhere((s) => s.id == session.id);
      
      if (index != -1) {
        sessions[index] = session;
      } else {
        sessions.add(session);
      }
      
      final prefs = await SharedPreferences.getInstance();
      final sessionsJson = sessions.map((s) => s.toJson()).toList();
      await prefs.setString(StorageKeys.sessions, jsonEncode(sessionsJson));
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save reading session', e, stackTrace);
      throw StorageException('Failed to save reading session', originalError: e);
    }
  }

  // Private method to get all sessions (not filtered by user)
  Future<List<ReadingSession>> _getAllSessionsGlobal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sessionsString = prefs.getString(StorageKeys.sessions);
      
      if (sessionsString == null) {
        return [];
      }
      
      final List<dynamic> sessionsJson = jsonDecode(sessionsString);
      return sessionsJson.map((s) => ReadingSession.fromJson(s)).toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load sessions', e, stackTrace);
      return [];
    }
  }

  // Get sessions for current user only
  Future<List<ReadingSession>> getAllReadingSessions() async {
    try {
      final currentUserEmail = await getCurrentUserEmail();
      if (currentUserEmail == null) return [];
      
      final allSessions = await _getAllSessionsGlobal();
      return allSessions.where((s) => s.userProfileId == currentUserEmail).toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to get all reading sessions', e, stackTrace);
      return [];
    }
  }

  Future<List<ReadingSession>> getSessionsForBook(String bookId) async {
    final userSessions = await getAllReadingSessions();
    return userSessions.where((s) => s.bookId == bookId).toList();
  }

  // Save session-specific configurations
  Future<void> saveSessionCategories(String sessionId, List<ReaderCategory> categories) async {
    try {
      AppLogger.data('Saving', 'session categories', sessionId);
      final prefs = await SharedPreferences.getInstance();
      final categoriesJson = categories.map((c) => c.toJson()).toList();
      await prefs.setString(StorageKeys.sessionCategories(sessionId), jsonEncode(categoriesJson));
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save session categories', e, stackTrace);
      throw StorageException('Failed to save session categories', originalError: e);
    }
  }

  Future<List<ReaderCategory>?> loadSessionCategories(String sessionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final categoriesString = prefs.getString(StorageKeys.sessionCategories(sessionId));
      
      if (categoriesString == null) return null;
      
      final List<dynamic> categoriesJson = jsonDecode(categoriesString);
      return categoriesJson.map((c) => ReaderCategory.fromJson(c)).toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load session categories', e, stackTrace);
      return null;
    }
  }

  Future<void> saveSessionDayConfig(String sessionId, List<DayConfiguration> dayConfigs) async {
    try {
      AppLogger.data('Saving', 'session day config', sessionId);
      final prefs = await SharedPreferences.getInstance();
      final configsJson = dayConfigs.map((c) => c.toJson()).toList();
      await prefs.setString(StorageKeys.sessionDayConfig(sessionId), jsonEncode(configsJson));
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save session day config', e, stackTrace);
      throw StorageException('Failed to save session day config', originalError: e);
    }
  }

  Future<List<DayConfiguration>?> loadSessionDayConfig(String sessionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final configsString = prefs.getString(StorageKeys.sessionDayConfig(sessionId));
      
      if (configsString == null) return null;
      
      final List<dynamic> configsJson = jsonDecode(configsString);
      return configsJson.map((c) => DayConfiguration.fromJson(c)).toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load session day config', e, stackTrace);
      return null;
    }
  }

  Future<void> deleteReadingSession(String sessionId) async {
    try {
      AppLogger.data('Deleting', 'reading session', sessionId);
      final sessions = await _getAllSessionsGlobal();
      sessions.removeWhere((s) => s.id == sessionId);

      final prefs = await SharedPreferences.getInstance();
      final sessionsJson = sessions.map((s) => s.toJson()).toList();
      await prefs.setString(StorageKeys.sessions, jsonEncode(sessionsJson));

      // Clean up session-specific data
      await prefs.remove(StorageKeys.sessionCategories(sessionId));
      await prefs.remove(StorageKeys.sessionDayConfig(sessionId));
      await prefs.remove(StorageKeys.dayStatuses(sessionId));
      await prefs.remove(StorageKeys.sessionReaders(sessionId));
      await prefs.remove(StorageKeys.sessionWaitlist(sessionId));
      await prefs.remove(StorageKeys.sessionSavedReaders(sessionId));
      await prefs.remove(StorageKeys.sessionCarryForwards(sessionId));
    } catch (e, stackTrace) {
      AppLogger.error('Failed to delete reading session', e, stackTrace);
      throw StorageException('Failed to delete reading session', originalError: e);
    }
  }

  // Day Status Methods
  Future<void> saveDayStatuses(String sessionId, List<DayStatus> statuses) async {
    try {
      AppLogger.data('Saving', 'day statuses', sessionId);
      final prefs = await SharedPreferences.getInstance();
      final statusesJson = statuses.map((s) => s.toJson()).toList();
      await prefs.setString(StorageKeys.dayStatuses(sessionId), jsonEncode(statusesJson));
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save day statuses', e, stackTrace);
      throw StorageException('Failed to save day statuses', originalError: e);
    }
  }

  Future<List<DayStatus>> loadDayStatuses(
    String sessionId,
    int totalDays, {
    bool includeMahatmyamDay = false,
  }) async {
    List<DayStatus> buildDefaults() => [
          if (includeMahatmyamDay) DayStatus(dayNumber: 0),
          ...List.generate(
            totalDays,
            (index) => DayStatus(dayNumber: index + 1),
          ),
        ];

    try {
      AppLogger.data('Loading', 'day statuses', sessionId);
      final prefs = await SharedPreferences.getInstance();
      final statusesString = prefs.getString(StorageKeys.dayStatuses(sessionId));

      if (statusesString == null) {
        return buildDefaults();
      }

      final List<dynamic> statusesJson = jsonDecode(statusesString);
      final loaded = statusesJson.map((s) => DayStatus.fromJson(s)).toList();

      if (includeMahatmyamDay && !loaded.any((s) => s.dayNumber == 0)) {
        loaded.insert(0, DayStatus(dayNumber: 0));
      } else if (!includeMahatmyamDay) {
        loaded.removeWhere((s) => s.dayNumber == 0);
      }
      loaded.sort((a, b) => a.dayNumber.compareTo(b.dayNumber));
      return loaded;
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load day statuses', e, stackTrace);
      return buildDefaults();
    }
  }

  // === Saved Readers (Session-Scoped Autocomplete Directory) ===

  String _savedReadersKey({String? sessionId, required String bookId}) =>
      sessionId != null
          ? StorageKeys.sessionSavedReaders(sessionId)
          : StorageKeys.bookSavedReaders(bookId);

  static bool _isDefaultSponsorPlaceholder(String name) =>
      name.trim().toLowerCase() == 'sponsor';

  /// Loads saved readers for autocomplete (`sessionId` scope, or `bookId` when
  /// running outside a session). On first load for an existing session whose
  /// directory has never been initialized, backfills once from existing
  /// non-sponsor session readers and persists immediately so later deletions
  /// stay deleted.
  Future<List<SavedReader>> loadSavedReaders({
    String? sessionId,
    required String bookId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _savedReadersKey(sessionId: sessionId, bookId: bookId);
      final raw = prefs.getString(key);

      if (raw == null) {
        if (sessionId == null) return [];
        final existingReaders = await loadSessionReaders(sessionId);
        final byKey = <String, SavedReader>{};
        for (final r in existingReaders) {
          if (r.isSponsorAssignment || _isDefaultSponsorPlaceholder(r.name)) {
            continue;
          }
          final trimmed = r.name.trim();
          if (trimmed.isEmpty) continue;
          final norm = trimmed.toLowerCase();
          final prev = byKey[norm];
          if (prev == null || r.punchInTime.isAfter(prev.updatedAt)) {
            byKey[norm] = SavedReader(
              name: trimmed,
              categoryId: r.categoryId,
              updatedAt: r.punchInTime,
            );
          }
        }
        final seeded = byKey.values.toList()
          ..sort((a, b) => a.normalizedKey.compareTo(b.normalizedKey));
        await saveSavedReaders(
          sessionId: sessionId,
          bookId: bookId,
          readers: seeded,
        );
        return seeded;
      }

      final List<dynamic> decoded = jsonDecode(raw);
      final list = decoded
          .map((e) => SavedReader.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => a.normalizedKey.compareTo(b.normalizedKey));
      return list;
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load saved readers', e, stackTrace);
      return [];
    }
  }

  Future<void> saveSavedReaders({
    String? sessionId,
    required String bookId,
    required List<SavedReader> readers,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _savedReadersKey(sessionId: sessionId, bookId: bookId);
      await prefs.setString(
        key,
        jsonEncode(readers.map((r) => r.toJson()).toList()),
      );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save saved readers', e, stackTrace);
      throw StorageException('Failed to save saved readers', originalError: e);
    }
  }

  /// Auto-saves or updates a reader's name & category for type-ahead suggestions.
  Future<List<SavedReader>> upsertSavedReader({
    String? sessionId,
    required String bookId,
    required String name,
    required String categoryId,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _isDefaultSponsorPlaceholder(trimmed)) {
      return loadSavedReaders(sessionId: sessionId, bookId: bookId);
    }
    final list = await loadSavedReaders(sessionId: sessionId, bookId: bookId);
    final norm = trimmed.toLowerCase();
    final updated = SavedReader(
      name: trimmed,
      categoryId: categoryId,
      updatedAt: DateTime.now(),
    );
    final idx = list.indexWhere((r) => r.normalizedKey == norm);
    if (idx != -1) {
      list[idx] = updated;
    } else {
      list.add(updated);
    }
    list.sort((a, b) => a.normalizedKey.compareTo(b.normalizedKey));
    await saveSavedReaders(sessionId: sessionId, bookId: bookId, readers: list);
    return list;
  }

  Future<List<SavedReader>> deleteSavedReader({
    String? sessionId,
    required String bookId,
    required String name,
  }) async {
    final norm = name.trim().toLowerCase();
    final list = await loadSavedReaders(sessionId: sessionId, bookId: bookId);
    list.removeWhere((r) => r.normalizedKey == norm);
    await saveSavedReaders(sessionId: sessionId, bookId: bookId, readers: list);
    return list;
  }

  Future<void> clearSavedReaders({
    String? sessionId,
    required String bookId,
  }) async {
    await saveSavedReaders(
      sessionId: sessionId,
      bookId: bookId,
      readers: const [],
    );
  }

  // === End-of-Day Carry Forward (Whole Adhyayams & Partial Sloka Splits) ===

  Future<List<CarryForwardRecord>> loadSessionCarryForwards(
    String sessionId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(StorageKeys.sessionCarryForwards(sessionId));
      if (raw == null) return [];
      final List<dynamic> decoded = jsonDecode(raw);
      return decoded
          .map((e) => CarryForwardRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e, stackTrace) {
      AppLogger.error('Failed to load session carry-forwards', e, stackTrace);
      return [];
    }
  }

  Future<void> saveSessionCarryForwards(
    String sessionId,
    List<CarryForwardRecord> records,
  ) async {
    try {
      AppLogger.data(
        'Saving',
        'session carry-forwards',
        '$sessionId (${records.length})',
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        StorageKeys.sessionCarryForwards(sessionId),
        jsonEncode(records.map((r) => r.toJson()).toList()),
      );
    } catch (e, stackTrace) {
      AppLogger.error('Failed to save session carry-forwards', e, stackTrace);
      throw StorageException(
        'Failed to save carry-forwards',
        originalError: e,
      );
    }
  }

  /// Carries forward [wholeEntries] and/or the remaining slokas of [partialEntry]
  /// (after [lastCompletedSlokaOnFromDay]) from [fromDay] to [toDay] atomically.
  Future<ReadingSession> applyCarryForward({
    required ReadingSession session,
    required int fromDay,
    required int toDay,
    List<AdhyayamEntry> wholeEntries = const [],
    AdhyayamEntry? partialEntry,
    int? lastCompletedSlokaOnFromDay,
    required int totalDays,
  }) async {
    if (wholeEntries.isEmpty && partialEntry == null) {
      throw ValidationException('Select at least one Adhyayam to carry forward.');
    }

    final statuses = await loadDayStatuses(
      session.id,
      totalDays,
      includeMahatmyamDay: session.hasSeparateMahatmyamDay,
    );
    final toDayDone = statuses
            .where((s) => s.dayNumber == toDay)
            .firstOrNull
            ?.isDone ??
        false;
    if (toDayDone) {
      throw ValidationException(
        '${BhagavatamSchedule.dayLabel(toDay)} is already marked as completed. Re-open it in Day Planning before carrying forward.',
      );
    }

    if (partialEntry != null) {
      if (lastCompletedSlokaOnFromDay == null ||
          lastCompletedSlokaOnFromDay < partialEntry.startSloka ||
          lastCompletedSlokaOnFromDay >= partialEntry.endSloka) {
        throw ValidationException(
          'Last completed sloka must be between ${partialEntry.startSloka} and ${partialEntry.endSloka - 1}.',
        );
      }
    }

    final readers = await loadSessionReaders(session.id);
    final records = await loadSessionCarryForwards(session.id);
    final now = DateTime.now();

    if (partialEntry != null) {
      final lastDone = lastCompletedSlokaOnFromDay!;
      final nextStart = lastDone + 1;
      final nextEnd = partialEntry.endSloka;
      final splitId =
          '${partialEntry.effectiveBaseId}__d${toDay}_${nextStart}_$nextEnd';

      final readerIdx = readers.indexWhere(
        (r) => r.dayNumber == fromDay && r.adhyayamId == partialEntry.id,
      );
      if (readerIdx != -1) {
        final existing = readers[readerIdx];
        final keptCount = lastDone - partialEntry.startSloka + 1;
        readers[readerIdx] = existing.copyWith(
          startLine: partialEntry.startSloka,
          endLine: lastDone,
          slokaCount: keptCount,
          isPartialAdhyayam: true,
        );
      }

      records.add(
        CarryForwardRecord(
          id: splitId,
          sourceSlotId: partialEntry.id,
          baseAdhyayamId: partialEntry.effectiveBaseId,
          fromDay: fromDay,
          toDay: toDay,
          startSloka: nextStart,
          endSloka: nextEnd,
          canonicalSlokaCount: partialEntry.effectiveCanonicalSlokas,
          createdAt: now,
        ),
      );
    }

    final filteredWhole = partialEntry == null
        ? wholeEntries
        : wholeEntries.where((e) => e.id != partialEntry.id).toList();

    for (final entry in filteredWhole) {
      final slotId = entry.isPartialRange
          ? '${entry.effectiveBaseId}__d${toDay}_${entry.startSloka}_${entry.endSloka}'
          : '${entry.effectiveBaseId}__d$toDay';

      readers.removeWhere(
        (r) => r.dayNumber == fromDay && r.adhyayamId == entry.id,
      );

      records.add(
        CarryForwardRecord(
          id: slotId,
          sourceSlotId: entry.id,
          baseAdhyayamId: entry.effectiveBaseId,
          fromDay: fromDay,
          toDay: toDay,
          startSloka: entry.startSloka,
          endSloka: entry.endSloka,
          canonicalSlokaCount: entry.effectiveCanonicalSlokas,
          createdAt: now,
        ),
      );
    }

    await saveSessionCarryForwards(session.id, records);
    await saveSessionReaders(session.id, readers);
    return _syncSessionReaderMetadata(session, readers, totalDays);
  }

  /// Reverses a single [CarryForwardRecord] (removing any assignment on `toDay`
  /// and restoring trimmed `fromDay` reader sloka counts for partial splits).
  Future<ReadingSession> undoCarryForward({
    required ReadingSession session,
    required String carryForwardId,
    int? fromDay,
    required int totalDays,
  }) async {
    final records = await loadSessionCarryForwards(session.id);
    final idx = records.indexWhere(
      (r) =>
          r.id == carryForwardId && (fromDay == null || r.fromDay == fromDay),
    );
    if (idx == -1) return session;
    final record = records[idx];

    final hasChained = records.any(
      (r) => r.fromDay == record.toDay && r.sourceSlotId == record.id,
    );
    if (hasChained) {
      throw ValidationException(
        'This item was carried forward again from ${BhagavatamSchedule.dayLabel(record.toDay)}. Undo that carry-forward first.',
      );
    }

    final readers = await loadSessionReaders(session.id);
    readers.removeWhere(
      (r) => r.dayNumber == record.toDay && r.adhyayamId == record.id,
    );

    if (record.isPartial) {
      final fromIdx = readers.indexWhere(
        (r) =>
            r.dayNumber == record.fromDay &&
            r.adhyayamId == record.sourceSlotId,
      );
      if (fromIdx != -1) {
        final r = readers[fromIdx];
        final restoredEnd = record.endSloka;
        final restoredCount = restoredEnd - r.startLine + 1;
        readers[fromIdx] = r.copyWith(
          endLine: restoredEnd,
          slokaCount: restoredCount,
          isPartialAdhyayam:
              r.startLine > 1 || restoredEnd < record.canonicalSlokaCount,
        );
      }
    }

    records.removeAt(idx);
    await saveSessionCarryForwards(session.id, records);
    await saveSessionReaders(session.id, readers);
    return _syncSessionReaderMetadata(session, readers, totalDays);
  }
}

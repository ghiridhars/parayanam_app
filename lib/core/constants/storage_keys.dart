/// Storage keys used for SharedPreferences.
/// 
/// Centralized management of all storage keys to prevent typos and
/// make it easier to migrate to a database in the future.
class StorageKeys {
  // Prevent instantiation
  StorageKeys._();

  // === App Security (PIN & Activation) ===
  static const String appActivated = 'app_activated';
  static const String appActivationBlocked = 'app_activation_blocked';
  static const String appPinHash = 'app_pin_hash';
  static const String appFailedAttempts = 'app_failed_attempts';

  // === User Authentication ===
  static const String currentUserEmail = 'current_user_email';
  
  /// User profile data: 'users_{email}'
  static String userProfile(String email) => 'users_$email';

  // === Book Data ===
  /// Reader categories for a book: 'categories_{bookId}'
  static String categories(String bookId) => 'categories_$bookId';
  
  /// Readers for a book: 'readers_{bookId}'
  static String readers(String bookId) => 'readers_$bookId';
  
  /// Current line number for a book: 'current_line_{bookId}'
  static String currentLine(String bookId) => 'current_line_$bookId';
  
  /// Current paragraph number for a book: 'current_paragraph_{bookId}'
  static String currentParagraph(String bookId) => 'current_paragraph_$bookId';
  
  /// Current chapter number for a book: 'current_chapter_{bookId}'
  static String currentChapter(String bookId) => 'current_chapter_$bookId';
  
  /// Current day for a book: 'current_day_{bookId}'
  static String currentDay(String bookId) => 'current_day_$bookId';
  
  /// Day configurations for a book: 'day_config_{bookId}'
  static String dayConfig(String bookId) => 'day_config_$bookId';

  // === Sessions ===
  /// All reading sessions (global)
  static const String sessions = 'sessions';

  /// Session-specific categories: 'session_categories_{sessionId}'
  static String sessionCategories(String sessionId) => 
      'session_categories_$sessionId';
  
  /// Session-specific day config: 'session_day_config_{sessionId}'
  static String sessionDayConfig(String sessionId) => 
      'session_day_config_$sessionId';
  
  /// Day statuses for a session: 'day_statuses_{sessionId}'
  static String dayStatuses(String sessionId) => 
      'day_statuses_$sessionId';

  /// Session-specific readers: 'session_readers_{sessionId}'
  static String sessionReaders(String sessionId) =>
      'session_readers_$sessionId';

  /// Session-specific waitlist entries: 'session_waitlist_{sessionId}'
  static String sessionWaitlist(String sessionId) =>
      'session_waitlist_$sessionId';

  /// Session-scoped saved readers for autocomplete: 'session_saved_readers_{sessionId}'
  static String sessionSavedReaders(String sessionId) =>
      'session_saved_readers_$sessionId';

  /// Book-scoped saved readers (non-session mode): 'book_saved_readers_{bookId}'
  static String bookSavedReaders(String bookId) =>
      'book_saved_readers_$bookId';

  /// Session-scoped end-of-day carry-forward records: 'session_carry_forwards_{sessionId}'
  static String sessionCarryForwards(String sessionId) =>
      'session_carry_forwards_$sessionId';
}

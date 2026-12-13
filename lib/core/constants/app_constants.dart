/// Application-wide constants.
/// 
/// Contains all magic numbers, default values, and configuration constants
/// used throughout the application.
class AppConstants {
  // Prevent instantiation
  AppConstants._();

  // === Day Configuration Defaults ===
  /// Default maximum lines that can be assigned per day
  static const int defaultMaxLinesPerDay = 1000;
  
  /// Default maximum paragraphs that can be assigned per day
  static const int defaultMaxParagraphsPerDay = 100;
  
  /// Default maximum chapters that can be assigned per day
  static const int defaultMaxChaptersPerDay = 50;

  // === Reader Category Defaults ===
  /// Category A - High capacity readers (50+ lines/slokas)
  static const int categoryALines = 50;
  static const int categoryAMinLines = 50;
  static const int? categoryAMaxLines = null;
  static const int categoryAParagraphs = 10;
  static const int categoryAChapters = 1;

  /// Category B - Medium-high capacity readers (40-49 lines/slokas)
  static const int categoryBLines = 45;
  static const int categoryBMinLines = 40;
  static const int categoryBMaxLines = 49;
  static const int categoryBParagraphs = 7;
  static const int categoryBChapters = 1;

  /// Category C - Medium capacity readers (30-39 lines/slokas)
  static const int categoryCLines = 35;
  static const int categoryCMinLines = 30;
  static const int categoryCMaxLines = 39;
  static const int categoryCParagraphs = 5;
  static const int categoryCChapters = 1;

  /// Category D - Lower capacity readers (<30 lines/slokas, 1-29)
  static const int categoryDLines = 25;
  static const int categoryDMinLines = 1;
  static const int categoryDMaxLines = 29;
  static const int categoryDParagraphs = 3;
  static const int categoryDChapters = 1;

  // === Password Security ===
  /// Bcrypt work factor (rounds)
  static const int bcryptWorkFactor = 12;
  
  /// Minimum password length
  static const int minPasswordLength = 6;
  
  /// Maximum password length
  static const int maxPasswordLength = 128;

  // === Session Colors ===
  static const List<String> sessionColors = [
    '#FF6B6B', // Red
    '#4ECDC4', // Teal
    '#45B7D1', // Blue
    '#FFA07A', // Light Salmon
    '#98D8C8', // Mint
    '#F7DC6F', // Yellow
    '#BB8FCE', // Purple
    '#85C1E2', // Sky Blue
    '#F8B500', // Orange
    '#2ECC71', // Green
  ];

  // === Validation ===
  /// Email regex pattern
  static const String emailPattern = r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$';
  
  /// Minimum reader name length
  static const int minReaderNameLength = 2;
  
  /// Maximum reader name length
  static const int maxReaderNameLength = 50;
  
  /// Minimum session name length
  static const int minSessionNameLength = 3;
  
  /// Maximum session name length
  static const int maxSessionNameLength = 100;
}

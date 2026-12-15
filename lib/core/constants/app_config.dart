/// Application configuration constants.
class AppConfig {
  /// Enables the 4-digit PIN Number Lock (and optional Organizer Activation gate).
  ///
  /// Defaults to `true` for production builds. Can be overridden at compile time
  /// via `--dart-define=ENABLE_PIN_LOCK=false`.
  static const bool requirePinLock = bool.fromEnvironment(
    'ENABLE_PIN_LOCK',
    defaultValue: true,
  );

  /// Legacy email/password bypass flag (kept for backward compatibility with
  /// screens that check whether full email/password logout should be shown).
  static const bool isDemoMode = true;

  /// Optional SHA-256 hex hash of the Organizer Activation Secret, injected at
  /// CI build time via `--dart-define=APP_ACTIVATION_HASH=<sha256-hex>`.
  ///
  /// When non-empty, fresh installations must enter the matching secret once
  /// before they can set up a 4-digit PIN and access the app.
  static const String activationCodeHash = String.fromEnvironment(
    'APP_ACTIVATION_HASH',
    defaultValue: '',
  );

  /// Default local coordinator profile metadata used once PIN lock is unlocked.
  static const String demoUserEmail = 'coordinator@parayanam.local';
  static const String demoUserName = 'Coordinator';
}

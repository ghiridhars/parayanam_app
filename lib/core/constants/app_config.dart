/// Application configuration constants.
class AppConfig {
  /// Enables the 4-digit PIN Number Lock on app launch.
  ///
  /// Defaults to `true`. Override via `--dart-define=ENABLE_PIN_LOCK=false`.
  static const bool requirePinLock = bool.fromEnvironment(
    'ENABLE_PIN_LOCK',
    defaultValue: true,
  );

  /// Enables the one-time Organizer Secret activation gate when an activation
  /// secret/hash is provided at build time.
  ///
  /// Set to `false` (or pass `--dart-define=ENABLE_ACTIVATION_GATE=false`) to
  /// produce an APK without the installation secret gate.
  static const bool enableActivationGate = bool.fromEnvironment(
    'ENABLE_ACTIVATION_GATE',
    defaultValue: true,
  );

  /// Legacy email/password bypass flag (kept for backward compatibility with
  /// screens that check whether full email/password logout should be shown).
  static const bool isDemoMode = true;

  /// Optional SHA-256 hex hash of the Organizer Activation Secret, injected at
  /// CI build time via `--dart-define=APP_ACTIVATION_HASH=<sha256-hex>`.
  static const String activationCodeHash = String.fromEnvironment(
    'APP_ACTIVATION_HASH',
    defaultValue: '',
  );

  /// Optional plaintext activation secret for convenient local testing via
  /// `--dart-define=APP_ACTIVATION_CODE=<secret>` (hashed at runtime if
  /// [activationCodeHash] is empty). Never hardcode a production secret here.
  static const String activationCodePlain = String.fromEnvironment(
    'APP_ACTIVATION_CODE',
    defaultValue: '',
  );

  /// Default local coordinator profile metadata used once PIN lock is unlocked.
  static const String demoUserEmail = 'coordinator@parayanam.local';
  static const String demoUserName = 'Coordinator';
}

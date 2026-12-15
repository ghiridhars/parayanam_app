import 'dart:convert';
import 'package:bcrypt/bcrypt.dart';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_config.dart';
import '../core/constants/storage_keys.dart';
import '../core/utils/app_logger.dart';

/// Outcome of an activation or PIN verification attempt.
typedef PinVerifyResult = ({
  bool success,
  String? error,
  Duration? lockout,
});

/// Offline security service managing:
/// 1. Optional one-time **Organizer Activation Secret** verification (against a
///    compile-time SHA-256 hash injected via `--dart-define=APP_ACTIVATION_HASH=...`).
/// 2. Local **4-digit PIN Number Lock** hashed with `bcrypt`.
/// 3. Brute-force exponential cooldown after 5 consecutive failed attempts.
class PinAuthService {
  static final RegExp _pinPattern = RegExp(r'^\d{4}$');
  static const int maxAttemptsBeforeLockout = 5;

  final String _requiredActivationHash;
  final DateTime Function() _clock;

  PinAuthService({
    String? requiredActivationHash,
    DateTime Function()? clock,
  })  : _requiredActivationHash =
            (requiredActivationHash ?? AppConfig.activationCodeHash)
                .trim()
                .toLowerCase(),
        _clock = clock ?? DateTime.now;

  /// Computes lowercase SHA-256 hex digest of [input].
  static String sha256Hex(String input) {
    return sha256.convert(utf8.encode(input)).toString().toLowerCase();
  }

  /// Constant-time string comparison to avoid timing side-channels.
  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Whether this build requires a one-time Organizer Activation Secret.
  bool get requiresActivation => _requiredActivationHash.isNotEmpty;

  /// Returns `true` if the device has already been activated (or no activation
  /// secret was compiled into this build).
  Future<bool> isActivated() async {
    if (!requiresActivation) return true;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(StorageKeys.appActivated) ?? false;
  }

  /// Returns `true` if a 4-digit PIN has been configured on this device.
  Future<bool> hasPin() async {
    final prefs = await SharedPreferences.getInstance();
    final hash = prefs.getString(StorageKeys.appPinHash);
    return hash != null && hash.isNotEmpty;
  }

  /// Returns remaining lockout cooldown duration if currently locked out.
  Future<Duration?> remainingLockout() async {
    final prefs = await SharedPreferences.getInstance();
    final untilMs = prefs.getInt(StorageKeys.appLockoutUntil);
    if (untilMs == null) return null;
    final until = DateTime.fromMillisecondsSinceEpoch(untilMs);
    final now = _clock();
    if (now.isBefore(until)) {
      return until.difference(now);
    }
    return null;
  }

  Future<void> _resetFailures(SharedPreferences prefs) async {
    await prefs.remove(StorageKeys.appFailedAttempts);
    await prefs.remove(StorageKeys.appLockoutUntil);
  }

  Future<PinVerifyResult> _recordFailure(
    SharedPreferences prefs,
    String baseMessage,
  ) async {
    final attempts = (prefs.getInt(StorageKeys.appFailedAttempts) ?? 0) + 1;
    await prefs.setInt(StorageKeys.appFailedAttempts, attempts);

    if (attempts >= maxAttemptsBeforeLockout) {
      final Duration cooldown;
      if (attempts == maxAttemptsBeforeLockout) {
        cooldown = const Duration(seconds: 30);
      } else if (attempts == maxAttemptsBeforeLockout + 1) {
        cooldown = const Duration(minutes: 2);
      } else {
        cooldown = const Duration(minutes: 5);
      }
      final until = _clock().add(cooldown);
      await prefs.setInt(
        StorageKeys.appLockoutUntil,
        until.millisecondsSinceEpoch,
      );
      AppLogger.warning('Security lockout triggered', '${cooldown.inSeconds}s');
      return (
        success: false,
        error:
            'Too many failed attempts. Please wait ${_formatDuration(cooldown)}.',
        lockout: cooldown,
      );
    }

    final remaining = maxAttemptsBeforeLockout - attempts;
    return (
      success: false,
      error: '$baseMessage ($remaining attempt${remaining == 1 ? '' : 's'} left)',
      lockout: null,
    );
  }

  static String _formatDuration(Duration d) {
    final seconds = d.inSeconds.clamp(1, 3600);
    if (seconds < 60) return '${seconds}s';
    final mins = (seconds / 60).ceil();
    return '${mins}m';
  }

  /// Verifies the one-time Organizer Activation Secret against the compiled SHA-256 hash.
  Future<PinVerifyResult> verifyActivationCode(String code) async {
    final trimmed = code.trim();
    if (!requiresActivation) {
      return (success: true, error: null, lockout: null);
    }
    final lockout = await remainingLockout();
    if (lockout != null) {
      return (
        success: false,
        error: 'Locked out. Try again in ${_formatDuration(lockout)}.',
        lockout: lockout,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    if (trimmed.isEmpty) {
      return (
        success: false,
        error: 'Please enter the Organizer Secret',
        lockout: null,
      );
    }

    final digest = sha256Hex(trimmed);
    if (_constantTimeEquals(digest, _requiredActivationHash)) {
      await prefs.setBool(StorageKeys.appActivated, true);
      await _resetFailures(prefs);
      AppLogger.info('Device activated with Organizer Secret');
      return (success: true, error: null, lockout: null);
    }

    return _recordFailure(prefs, 'Invalid Organizer Secret');
  }

  /// Validates and saves a new 4-digit PIN (bcrypt hashed).
  Future<String?> setPin(String pin) async {
    if (!_pinPattern.hasMatch(pin)) {
      return 'PIN must be exactly 4 digits';
    }
    final prefs = await SharedPreferences.getInstance();
    final hash = BCrypt.hashpw(pin, BCrypt.gensalt());
    await prefs.setString(StorageKeys.appPinHash, hash);
    await _resetFailures(prefs);
    AppLogger.info('4-digit PIN configured');
    return null;
  }

  /// Verifies a 4-digit PIN against the locally stored bcrypt hash.
  Future<PinVerifyResult> verifyPin(String pin) async {
    final lockout = await remainingLockout();
    if (lockout != null) {
      return (
        success: false,
        error: 'Locked out. Try again in ${_formatDuration(lockout)}.',
        lockout: lockout,
      );
    }
    if (!_pinPattern.hasMatch(pin)) {
      return (
        success: false,
        error: 'Enter all 4 digits',
        lockout: null,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final storedHash = prefs.getString(StorageKeys.appPinHash);
    if (storedHash == null || storedHash.isEmpty) {
      return (
        success: false,
        error: 'No PIN configured',
        lockout: null,
      );
    }

    if (BCrypt.checkpw(pin, storedHash)) {
      await _resetFailures(prefs);
      return (success: true, error: null, lockout: null);
    }

    return _recordFailure(prefs, 'Incorrect PIN');
  }

  /// Verifies [currentPin] before replacing it with [newPin].
  Future<({bool success, String? error})> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    if (!_pinPattern.hasMatch(newPin)) {
      return (success: false, error: 'New PIN must be exactly 4 digits');
    }
    final check = await verifyPin(currentPin);
    if (!check.success) {
      return (success: false, error: check.error ?? 'Incorrect current PIN');
    }
    final err = await setPin(newPin);
    return (success: err == null, error: err);
  }
}

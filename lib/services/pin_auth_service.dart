import 'dart:convert';
import 'package:bcrypt/bcrypt.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_config.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/storage_keys.dart';
import '../core/utils/app_logger.dart';

String _hashPinIsolate(String pin) =>
    BCrypt.hashpw(pin, BCrypt.gensalt(logRounds: AppConstants.bcryptWorkFactor));

bool _verifyPinIsolate(({String pin, String hash}) args) =>
    BCrypt.checkpw(args.pin, args.hash);

/// Outcome of an activation or PIN verification attempt.
typedef PinVerifyResult = ({
  bool success,
  String? error,
  bool blocked,
});

/// Offline security service managing:
/// 1. Optional, flag-controlled one-time **Organizer Secret** activation
///    (verified against a compile-time SHA-256 hash or local `--dart-define`).
///    After [maxActivationAttempts] failed attempts on an unauthorized device,
///    the installation is permanently blocked ("Unable to launch app").
/// 2. Local **4-digit PIN Number Lock** hashed with `bcrypt`.
class PinAuthService {
  static final RegExp _pinPattern = RegExp(r'^\d{4}$');
  static const int maxActivationAttempts = 3;

  final bool _activationGateEnabled;
  final String _requiredActivationHash;
  final bool _useIsolate;

  PinAuthService({
    bool? activationGateEnabled,
    String? requiredActivationHash,
    String? requiredActivationPlain,
    bool useIsolate = true,
  })  : _activationGateEnabled =
            activationGateEnabled ?? AppConfig.enableActivationGate,
        _requiredActivationHash = _resolveHash(
          explicitHash: requiredActivationHash,
          explicitPlain: requiredActivationPlain,
        ),
        _useIsolate = useIsolate;

  static String _resolveHash({
    String? explicitHash,
    String? explicitPlain,
  }) {
    final hashCandidate =
        (explicitHash ?? AppConfig.activationCodeHash).trim().toLowerCase();
    if (hashCandidate.isNotEmpty) return hashCandidate;
    final plainCandidate =
        (explicitPlain ?? AppConfig.activationCodePlain).trim();
    if (plainCandidate.isNotEmpty) return sha256Hex(plainCandidate);
    return '';
  }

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

  /// Whether this build enforces the one-time Organizer Secret activation gate.
  bool get requiresActivation =>
      _activationGateEnabled && _requiredActivationHash.isNotEmpty;

  /// Returns `true` if this device failed activation and is blocked from launching.
  Future<bool> isActivationBlocked() async {
    if (!requiresActivation) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(StorageKeys.appActivationBlocked) ?? false;
  }

  /// Returns `true` if the device has already been activated (or activation is disabled).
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

  /// Verifies the one-time Organizer Activation Secret against the compiled SHA-256 hash.
  Future<PinVerifyResult> verifyActivationCode(String code) async {
    if (!requiresActivation) {
      return (success: true, error: null, blocked: false);
    }
    if (await isActivationBlocked()) {
      return (
        success: false,
        error: 'Unable to launch app. Unauthorized installation.',
        blocked: true,
      );
    }

    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      return (
        success: false,
        error: 'Please enter the Organizer Secret',
        blocked: false,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final digest = sha256Hex(trimmed);
    if (_constantTimeEquals(digest, _requiredActivationHash)) {
      await prefs.setBool(StorageKeys.appActivated, true);
      await prefs.remove(StorageKeys.appFailedAttempts);
      await prefs.remove(StorageKeys.appActivationBlocked);
      AppLogger.info('Device activated with Organizer Secret');
      return (success: true, error: null, blocked: false);
    }

    final attempts = (prefs.getInt(StorageKeys.appFailedAttempts) ?? 0) + 1;
    await prefs.setInt(StorageKeys.appFailedAttempts, attempts);

    if (attempts >= maxActivationAttempts) {
      await prefs.setBool(StorageKeys.appActivationBlocked, true);
      AppLogger.warning('Device activation blocked after failed attempts');
      return (
        success: false,
        error: 'Unable to launch app. Unauthorized installation.',
        blocked: true,
      );
    }

    final remaining = maxActivationAttempts - attempts;
    return (
      success: false,
      error:
          'Invalid Organizer Secret ($remaining attempt${remaining == 1 ? '' : 's'} left)',
      blocked: false,
    );
  }

  /// Validates and saves a new 4-digit PIN (bcrypt hashed off the UI isolate).
  Future<String?> setPin(String pin) async {
    if (!_pinPattern.hasMatch(pin)) {
      return 'PIN must be exactly 4 digits';
    }
    final prefs = await SharedPreferences.getInstance();
    final hash = _useIsolate
        ? await compute(_hashPinIsolate, pin)
        : _hashPinIsolate(pin);
    await prefs.setString(StorageKeys.appPinHash, hash);
    AppLogger.info('4-digit PIN configured');
    return null;
  }

  /// Verifies a 4-digit PIN against the locally stored bcrypt hash off the UI isolate.
  Future<PinVerifyResult> verifyPin(String pin) async {
    if (!_pinPattern.hasMatch(pin)) {
      return (
        success: false,
        error: 'Enter all 4 digits',
        blocked: false,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final storedHash = prefs.getString(StorageKeys.appPinHash);
    if (storedHash == null || storedHash.isEmpty) {
      return (
        success: false,
        error: 'No PIN configured',
        blocked: false,
      );
    }

    final matched = _useIsolate
        ? await compute(
            _verifyPinIsolate,
            (pin: pin, hash: storedHash),
          )
        : _verifyPinIsolate((pin: pin, hash: storedHash));
    if (matched) {
      return (success: true, error: null, blocked: false);
    }

    return (
      success: false,
      error: 'Incorrect PIN. Please try again.',
      blocked: false,
    );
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

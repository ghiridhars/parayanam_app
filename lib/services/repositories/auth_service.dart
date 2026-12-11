import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bcrypt/bcrypt.dart';
import 'package:reader_app/core/utils/app_logger.dart';
import 'package:reader_app/core/constants/app_constants.dart';
import 'package:reader_app/core/constants/storage_keys.dart';
import 'package:reader_app/core/errors/exceptions.dart';
import 'package:reader_app/models/user_profile.dart';
import 'dart:convert';

String _hashPasswordInIsolate(Map<String, dynamic> args) {
  final password = args['password'] as String;
  final workFactor = args['workFactor'] as int;
  return BCrypt.hashpw(password, BCrypt.gensalt(logRounds: workFactor));
}

bool _verifyPasswordInIsolate(Map<String, String> args) {
  return BCrypt.checkpw(args['password']!, args['hash']!);
}

/// Service responsible for user authentication and profile management
class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static const String _logSource = 'AuthService';

  /// Validates email format
  bool _isValidEmail(String email) {
    final emailRegex = RegExp(AppConstants.emailPattern);
    return emailRegex.hasMatch(email);
  }

  /// Hashes a password using BCrypt with salt on a background isolate
  Future<String> _hashPassword(String password) async {
    try {
      AppLogger.debug('$_logSource: Hashing password with BCrypt');
      final hash = await compute(_hashPasswordInIsolate, {
        'password': password,
        'workFactor': AppConstants.bcryptWorkFactor,
      });
      AppLogger.debug('$_logSource: Password hashed successfully');
      return hash;
    } catch (e) {
      AppLogger.error('$_logSource: Failed to hash password', e);
      throw AuthenticationException('Failed to hash password: $e');
    }
  }

  /// Verifies a password against a BCrypt hash on a background isolate
  Future<bool> _verifyPassword(String password, String hash) async {
    try {
      AppLogger.debug('$_logSource: Verifying password with BCrypt');
      return await compute(_verifyPasswordInIsolate, {
        'password': password,
        'hash': hash,
      });
    } catch (e) {
      AppLogger.error('$_logSource: Failed to verify password', e);
      return false;
    }
  }

  /// Registers a new user
  Future<UserProfile> registerUser(String email, String name, String password) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();
      final trimmedName = name.trim();
      AppLogger.info('$_logSource: Attempting to register user: $normalizedEmail');

      // Validation
      if (trimmedName.isEmpty) {
        throw ValidationException('Name cannot be empty');
      }

      if (!_isValidEmail(normalizedEmail)) {
        throw ValidationException('Invalid email format');
      }

      if (password.length < AppConstants.minPasswordLength) {
        throw ValidationException('Password must be at least ${AppConstants.minPasswordLength} characters');
      }

      if (password.length > AppConstants.maxPasswordLength) {
        throw ValidationException('Password must be at most ${AppConstants.maxPasswordLength} characters');
      }

      final prefs = await SharedPreferences.getInstance();
      final userKey = StorageKeys.userProfile(normalizedEmail);

      // Check if user already exists
      if (prefs.containsKey(userKey)) {
        AppLogger.warning('$_logSource: User already exists: $normalizedEmail');
        throw AuthenticationException('User already exists');
      }

      // Create user profile
      final passwordHash = await _hashPassword(password);
      final userProfile = UserProfile(
        email: normalizedEmail,
        name: trimmedName,
        passwordHash: passwordHash,
        createdAt: DateTime.now(),
      );

      // Save to storage
      await prefs.setString(userKey, json.encode(userProfile.toJson()));
      AppLogger.info('$_logSource: User registered successfully: $normalizedEmail');

      return userProfile;
    } catch (e) {
      if (e is AppException) {
        rethrow;
      }
      AppLogger.error('$_logSource: Failed to register user', e);
      throw StorageException('Failed to register user: $e');
    }
  }

  /// Logs in a user
  Future<UserProfile> loginUser(String email, String password) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();
      AppLogger.info('$_logSource: Attempting to login user: $normalizedEmail');

      if (!_isValidEmail(normalizedEmail)) {
        throw ValidationException('Invalid email format');
      }

      final prefs = await SharedPreferences.getInstance();
      final userKey = StorageKeys.userProfile(normalizedEmail);

      // Retrieve user profile
      final userJson = prefs.getString(userKey);
      if (userJson == null) {
        AppLogger.warning('$_logSource: User not found: $normalizedEmail');
        throw AuthenticationException('Invalid credentials');
      }

      final userProfile = UserProfile.fromJson(json.decode(userJson));

      // Verify password
      if (!await _verifyPassword(password, userProfile.passwordHash)) {
        AppLogger.warning('$_logSource: Invalid password for user: $normalizedEmail');
        throw AuthenticationException('Invalid credentials');
      }

      AppLogger.info('$_logSource: User logged in successfully: $normalizedEmail');
      return userProfile;
    } catch (e) {
      if (e is AppException) {
        rethrow;
      }
      AppLogger.error('$_logSource: Failed to login user', e);
      throw StorageException('Failed to login user: $e');
    }
  }

  /// Gets a user profile by email
  Future<UserProfile?> getUserProfile(String email) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();
      AppLogger.debug('$_logSource: Fetching user profile: $normalizedEmail');
      final prefs = await SharedPreferences.getInstance();
      final userKey = StorageKeys.userProfile(normalizedEmail);
      final userJson = prefs.getString(userKey);

      if (userJson == null) {
        AppLogger.debug('$_logSource: User profile not found: $normalizedEmail');
        return null;
      }

      return UserProfile.fromJson(json.decode(userJson));
    } catch (e) {
      AppLogger.error('$_logSource: Failed to get user profile', e);
      throw StorageException('Failed to get user profile: $e');
    }
  }

  /// Updates a user profile
  Future<void> updateUserProfile(UserProfile profile) async {
    try {
      AppLogger.info('$_logSource: Updating user profile: ${profile.email}');
      final prefs = await SharedPreferences.getInstance();
      final userKey = StorageKeys.userProfile(profile.email.trim().toLowerCase());
      await prefs.setString(userKey, json.encode(profile.toJson()));
      AppLogger.info('$_logSource: User profile updated successfully');
    } catch (e) {
      AppLogger.error('$_logSource: Failed to update user profile', e);
      throw StorageException('Failed to update user profile: $e');
    }
  }

  /// Changes a user's password
  Future<void> changePassword(String email, String oldPassword, String newPassword) async {
    try {
      AppLogger.info('$_logSource: Attempting to change password for: $email');

      if (newPassword.length < AppConstants.minPasswordLength) {
        throw ValidationException('Password must be at least ${AppConstants.minPasswordLength} characters');
      }

      // Verify old password
      final profile = await loginUser(email, oldPassword);

      // Update with new password
      final newHash = await _hashPassword(newPassword);
      final updatedProfile = UserProfile(
        email: profile.email,
        name: profile.name,
        passwordHash: newHash,
        createdAt: profile.createdAt,
      );

      await updateUserProfile(updatedProfile);
      AppLogger.info('$_logSource: Password changed successfully');
    } catch (e) {
      if (e is AppException) {
        rethrow;
      }
      AppLogger.error('$_logSource: Failed to change password', e);
      throw StorageException('Failed to change password: $e');
    }
  }
}

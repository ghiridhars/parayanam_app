/// Base exception class for application-specific errors.
abstract class AppException implements Exception {
  final String message;
  final String? code;
  final dynamic originalError;

  const AppException(this.message, {this.code, this.originalError});

  @override
  String toString() {
    if (code != null) {
      return 'AppException [$code]: $message';
    }
    return 'AppException: $message';
  }
}

/// Exception thrown when data validation fails.
class ValidationException extends AppException {
  const ValidationException(super.message, {super.code});
}

/// Exception thrown when authentication fails.
class AuthenticationException extends AppException {
  const AuthenticationException(super.message, {super.code});
}

/// Exception thrown when data storage/retrieval fails.
class StorageException extends AppException {
  const StorageException(super.message, {super.code, super.originalError});
}

class AppException implements Exception {
  final String message;
  final int? statusCode;
  final Object? cause;

  const AppException(this.message, {this.statusCode, this.cause});

  @override
  String toString() =>
      statusCode != null ? 'AppException($statusCode): $message' : 'AppException: $message';
}

class AuthException extends AppException {
  const AuthException(super.message, {super.statusCode, super.cause});
}

class NetworkException extends AppException {
  const NetworkException(super.message, {super.statusCode, super.cause});
}

class StorageException extends AppException {
  const StorageException(super.message, {super.statusCode, super.cause});
}

class DatabaseException extends AppException {
  const DatabaseException(super.message, {super.cause});
}

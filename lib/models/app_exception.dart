/// Typed errors surfaced by services; UI maps them to friendly text.
sealed class AppException implements Exception {
  const AppException(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class BadRequestException extends AppException {
  const BadRequestException(super.message);
}

class InvalidApiKeyException extends AppException {
  const InvalidApiKeyException() : super('Invalid or missing Groq API key');
}

class NotFoundException extends AppException {
  const NotFoundException() : super('Model not available');
}

class PayloadTooLargeException extends AppException {
  const PayloadTooLargeException() : super('Audio chunk too large');
}

class RateLimitedException extends AppException {
  const RateLimitedException(this.retryAfter)
      : super('Free quota reached, try again later');
  final Duration retryAfter;
}

class ServerException extends AppException {
  const ServerException(super.message);
}

class NoInternetException extends AppException {
  const NoInternetException() : super('No internet connection');
}

class RequestTimeoutException extends AppException {
  const RequestTimeoutException() : super('The request timed out');
}

class NoAudioTrackException extends AppException {
  const NoAudioTrackException() : super('This file has no audio');
}

class MediaProcessingException extends AppException {
  const MediaProcessingException(super.message);
}

class CancelledException extends AppException {
  const CancelledException() : super('Cancelled');
}

/// A user-input problem; [message] is safe to show directly.
class ValidationException extends AppException {
  const ValidationException(super.message);
}

class StorageFullException extends AppException {
  const StorageFullException() : super('Not enough storage space on your phone.');
}

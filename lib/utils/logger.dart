import 'dart:developer' as developer;

/// Minimal app-wide logger (replaces `print`).
class Log {
  const Log._();

  static void d(String tag, String message) =>
      developer.log(message, name: tag, level: 500);

  static void i(String tag, String message) =>
      developer.log(message, name: tag, level: 800);

  static void e(String tag, String message, [Object? error, StackTrace? stack]) =>
      developer.log(message,
          name: tag, level: 1000, error: error, stackTrace: stack);
}

import 'dart:async';

/// Client-side API timeouts aligned with backend `API_TIMEOUTS_MS` (slightly
/// longer to let server-side deadline errors arrive before the client cancels).
class AppTimeouts {
  const AppTimeouts._();

  static const Duration publicRead = Duration(seconds: 8);
  static const Duration standardCall = Duration(seconds: 15);
  static const Duration aiAssistant = Duration(seconds: 30);
  static const Duration fileUpload = Duration(seconds: 45);
}

class ApiTimeoutException implements Exception {
  const ApiTimeoutException({
    required this.operation,
    required this.timeout,
  });

  final String operation;
  final Duration timeout;

  @override
  String toString() =>
      'Request "$operation" timed out after ${timeout.inMilliseconds}ms.';
}

/// Runs [action] with a hard client-side [timeout], converting Dart's
/// [TimeoutException] into a typed [ApiTimeoutException].
Future<T> runWithTimeout<T>(
  Future<T> Function() action, {
  Duration timeout = AppTimeouts.standardCall,
  String operation = 'api_call',
}) async {
  try {
    return await action().timeout(timeout);
  } on TimeoutException {
    throw ApiTimeoutException(operation: operation, timeout: timeout);
  }
}

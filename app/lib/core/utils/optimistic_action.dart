import 'package:flutter/foundation.dart';

/// Executes a state mutation optimistically with automatic rollback on failure.
///
/// 1. Captures the current snapshot [previous].
/// 2. Calls [apply] immediately so the UI updates with zero perceived latency.
/// 3. Awaits [commit] (e.g. a Cloud Function call).
/// 4. If [commit] throws, restores [previous] via [rollback] and invokes [onError].
Future<bool> runOptimistic<T>({
  required T previous,
  required VoidCallback apply,
  required Future<void> Function() commit,
  required void Function(T previous) rollback,
  void Function(Object error)? onError,
}) async {
  apply();
  try {
    await commit();
    return true;
  } catch (error) {
    rollback(previous);
    onError?.call(error);
    return false;
  }
}

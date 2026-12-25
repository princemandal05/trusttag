import 'dart:async';

import 'package:flutter/foundation.dart';

/// Reusable debounce helper for search boxes and rapid user input.
/// Delays firing [action] until input pauses for [delay].
class Debouncer {
  Debouncer({this.delay = const Duration(milliseconds: 250)});

  final Duration delay;
  Timer? _timer;

  bool get isPending => _timer?.isActive ?? false;

  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => cancel();
}

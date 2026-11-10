import 'dart:async';

import 'package:flutter/widgets.dart';

/// Retry durable queues while foregrounded; never overlaps or owns their data.
class ForegroundQueueRetry {
  ForegroundQueueRetry(
    this.synchronize, {
    this.interval = const Duration(seconds: 30),
  }) {
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _schedule());
    _schedule();
  }
  final Future<void> Function() synchronize;
  final Duration interval;
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _disposed = false, _running = false;
  void _schedule() {
    _timer?.cancel();
    _timer = null;
    final state = WidgetsBinding.instance.lifecycleState;
    if (_disposed || state != null && state != AppLifecycleState.resumed) {
      return;
    }
    unawaited(_attempt());
    _timer = Timer.periodic(interval, (_) => unawaited(_attempt()));
  }

  Future<void> _attempt() async {
    if (_disposed || _running) return;
    _running = true;
    try {
      await synchronize();
    } catch (_, stack) {
      // Repository handles ordinary offline failures. Do not log queue payloads
      // if an unexpected implementation failure escapes that boundary.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: StateError(
            'No se pudo reintentar la sincronización local.',
          ),
          stack: stack,
          library: 'Portales sync',
        ),
      );
    } finally {
      _running = false;
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _lifecycle.dispose();
  }
}

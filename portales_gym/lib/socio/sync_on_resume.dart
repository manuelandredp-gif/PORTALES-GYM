import 'dart:async';

import 'package:flutter/widgets.dart';

/// Resume durable queues after backgrounding, without overlapping resume jobs.
class SyncOnResume extends StatefulWidget {
  const SyncOnResume({
    super.key,
    required this.synchronize,
    required this.child,
  });
  final Future<void> Function() synchronize;
  final Widget child;

  @override
  State<SyncOnResume> createState() => _SyncOnResumeState();
}

class _SyncOnResumeState extends State<SyncOnResume> {
  late final AppLifecycleListener _listener;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: () => unawaited(_resume()));
  }

  Future<void> _resume() async {
    if (_running) return;
    _running = true;
    try {
      await widget.synchronize();
    } catch (_) {
      // Queue entries remain durable. A background retry must not crash the UI.
    } finally {
      _running = false;
    }
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

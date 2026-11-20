/// Serializes native camera effects, including permission dialogs and teardown.
/// A queued command reads the latest visibility, so backgrounding cannot leave
/// a stale camera-start command running after the screen has closed.
class QrCameraSession {
  QrCameraSession({
    required this.start,
    required this.stop,
    required this.dispose,
    required this.onError,
    bool Function()? canAutoStart,
  }) : _canAutoStart = canAutoStart ?? (() => true);

  final Future<void> Function() start, stop, dispose;
  final void Function(Object, StackTrace) onError;
  final bool Function() _canAutoStart;
  Future<void> _pending = Future.value();
  Future<void>? _closing;
  bool _active = false, _closed = false;
  bool get isActive => _active && !_closed;

  Future<void> setActive(bool active) {
    if (_closed || _active == active) return _pending;
    _active = active;
    return _enqueue(() async {
      if (!_active) {
        await stop();
      } else if (_canAutoStart()) {
        await start();
      }
    });
  }

  Future<void> restart() => _enqueue(() async {
    await _attempt(stop);
    if (isActive) await start();
  });

  Future<void> control(Future<void> Function() action) => _enqueue(() async {
    if (isActive) await action();
  });

  Future<void> _enqueue(Future<void> Function() action) {
    if (_closed) return _pending;
    return _pending = _pending.then((_) async {
      if (!_closed) await _attempt(action);
    });
  }

  Future<void> _attempt(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error, stack) {
      onError(error, stack);
    }
  }

  Future<void> close() {
    if (_closing != null) return _closing!;
    _closed = true;
    _active = false;
    return _closing = _pending.then((_) async {
      await _attempt(stop);
      await _attempt(dispose);
    });
  }
}

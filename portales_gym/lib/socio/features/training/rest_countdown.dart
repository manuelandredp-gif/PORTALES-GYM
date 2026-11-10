import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/feature_providers.dart';
import '../../../design_system/design_system.dart';

/// Only this small subtree ticks. Deadlines survive pauses and hidden routes.
class RestCountdown extends ConsumerStatefulWidget {
  const RestCountdown({
    super.key,
    required this.until,
    required this.durationSeconds,
  });
  final DateTime until;
  final int durationSeconds;
  @override
  ConsumerState<RestCountdown> createState() => _RestCountdownState();
}

class _RestCountdownState extends ConsumerState<RestCountdown> {
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;
  int _remaining = 0;
  bool _visible = true;
  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (_) {
        if (mounted) {
          setState(_configure);
        }
      },
    );
  }

  int _readRemaining() => widget.durationSeconds <= 0
      ? 0
      : (widget.until.difference(ref.read(clockProvider).now()).inMilliseconds /
                1000)
            .ceil()
            .clamp(0, widget.durationSeconds);
  void _configure() {
    _timer?.cancel();
    _timer = null;
    _remaining = _readRemaining();
    final state = WidgetsBinding.instance.lifecycleState;
    if (_remaining == 0 ||
        !_visible ||
        state != null && state != AppLifecycleState.resumed) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final next = _readRemaining();
      if (next != _remaining) setState(() => _remaining = next);
      if (next == 0) {
        _timer?.cancel();
        _timer = null;
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _configure();
  }

  @override
  void didUpdateWidget(covariant RestCountdown old) {
    super.didUpdateWidget(old);
    if (old.until != widget.until ||
        old.durationSeconds != widget.durationSeconds) {
      _configure();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_remaining == 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: RepaintBoundary(
        child: MobileFeaturePanel(
          child: Row(
            children: [
              SizedBox.square(
                dimension: 44,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: _remaining / widget.durationSeconds,
                      strokeWidth: 4,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                    ),
                    Icon(
                      Icons.timer_outlined,
                      color: theme.colorScheme.primary,
                      size: 20,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Descanso: $_remaining s',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

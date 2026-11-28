import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/notification_preferences.dart';
import '../../../data/providers.dart';
import '../../../data/supabase/supabase_init.dart';
import '../../../routing/socio_router.dart';
import 'notification_providers.dart';

/// Mounted below MaterialApp so foreground notices use its ScaffoldMessenger.
class PushLifecycle extends ConsumerStatefulWidget {
  const PushLifecycle({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<PushLifecycle> createState() => _PushLifecycleState();
}

class _PushLifecycleState extends ConsumerState<PushLifecycle>
    with WidgetsBindingObserver {
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _synchronize() {
    if (!mounted) return;
    if (!ref.read(pushDeviceProvider).configured) return;
    unawaited(ref.read(pushCoordinatorProvider).synchronize(onlyIfStale: true));
  }

  void _receive(Map<String, dynamic> data, {required bool opened}) {
    if (!mounted) return;
    final user = ref.read(authRepositoryProvider).userId;
    final destination = notificationDestination(data, user);
    if (destination == null) return;
    if (opened) {
      ref.read(socioRouterProvider).push(destination);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Tienes una actualización de tu gimnasio.'),
        action: SnackBarAction(
          label: 'Ver',
          onPressed: () {
            final fresh = notificationDestination(
              data,
              ref.read(authRepositoryProvider).userId,
            );
            if (mounted && fresh != null) {
              ref.read(socioRouterProvider).push(fresh);
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final connection = ref.watch(estadoConexionProvider).value;
    if (!_started &&
        connection != null &&
        connection != EstadoConexion.sinConfigurar) {
      _started = true;
      final device = ref.read(pushDeviceProvider);
      _subscriptions.add(
        device.opened.listen((d) => _receive(d, opened: true)),
      );
      _subscriptions.add(
        device.foreground.listen((d) => _receive(d, opened: false)),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _synchronize());
    }
    ref.listen(identidadSesionProvider, (_, _) {
      if (_started) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _synchronize());
      }
    });
    return widget.child;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_started && state == AppLifecycleState.resumed) _synchronize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }
}

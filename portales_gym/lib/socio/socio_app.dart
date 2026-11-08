import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_system/design_system.dart';
import '../routing/socio_router.dart';
import '../data/providers.dart';
import '../data/feature_providers.dart';
import 'features/training/training_providers.dart';
import 'sync_on_resume.dart';
import 'features/notifications/push_lifecycle.dart';

class SocioApp extends ConsumerWidget {
  const SocioApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sesionProvider).value == true) {
      ref.watch(memberSyncProvider);
    }
    return SyncOnResume(
      synchronize: () async {
        if (ref.read(sesionProvider).value != true) return;
        await Future.wait([
          ref.read(memberRepositoryProvider).synchronize(),
          ref.read(trainingRepositoryProvider).synchronize(),
        ]);
      },
      child: MaterialApp.router(
        title: 'Portales Gym',
        debugShowCheckedModeBanner: false,
        theme: TemaSocio.oscuro,
        builder: (_, child) =>
            PushLifecycle(child: child ?? const SizedBox.shrink()),
        routerConfig: ref.watch(socioRouterProvider),
      ),
    );
  }
}

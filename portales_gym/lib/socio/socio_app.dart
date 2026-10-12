import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_system/design_system.dart';
import '../routing/socio_router.dart';
import '../data/providers.dart';
import '../data/feature_providers.dart';

class SocioApp extends ConsumerWidget {
  const SocioApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sesionProvider).value == true) {
      ref.watch(memberSyncProvider);
    }
    return MaterialApp.router(
      title: 'Portales Gym',
      debugShowCheckedModeBanner: false,
      theme: TemaSocio.oscuro,
      routerConfig: ref.watch(socioRouterProvider),
    );
  }
}

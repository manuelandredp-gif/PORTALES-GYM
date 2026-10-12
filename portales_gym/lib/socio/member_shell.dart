import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/feature_providers.dart';

class MemberShell extends ConsumerWidget {
  const MemberShell({super.key, required this.navigation});
  final StatefulNavigationShell navigation;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Text(
        ref.watch(memberContextProvider).value?.gymName ?? 'Tu gimnasio',
      ),
      actions: [
        IconButton(
          tooltip: 'Escanear una máquina',
          onPressed: () => context.push('/escanear'),
          icon: const Icon(Icons.qr_code_scanner),
        ),
      ],
    ),
    body: navigation,
    bottomNavigationBar: NavigationBar(
      selectedIndex: navigation.currentIndex,
      onDestinationSelected: (index) => navigation.goBranch(
        index,
        initialLocation: index == navigation.currentIndex,
      ),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Inicio'),
        NavigationDestination(
          icon: Icon(Icons.fitness_center),
          label: 'Rutinas',
        ),
        NavigationDestination(
          icon: Icon(Icons.restaurant_outlined),
          label: 'Nutrición',
        ),
        NavigationDestination(
          icon: Icon(Icons.monitor_weight_outlined),
          label: 'Progreso',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          label: 'Perfil',
        ),
      ],
    ),
  );
}

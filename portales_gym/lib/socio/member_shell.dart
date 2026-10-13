import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/feature_providers.dart';
import '../design_system/design_system.dart';

class MemberShell extends ConsumerWidget {
  const MemberShell({super.key, required this.navigation});
  final StatefulNavigationShell navigation;
  @override
  Widget build(BuildContext context, WidgetRef ref) => GymBackdrop(
    image: navigation.currentIndex < 2
        ? GymImages.athlete(ref.watch(memberContextProvider).value?.sex)
        : GymImages.background,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: navigation.currentIndex == 2
          ? null
          : AppBar(
              toolbarHeight: 48,
              backgroundColor: Colors.transparent,
              title: Text(
                ref.watch(memberContextProvider).value?.gymName ??
                    'Tu gimnasio',
              ),
              actions: [
                IconButton(
                  tooltip: 'Escanear una máquina',
                  onPressed: () => context.push('/escanear'),
                  icon: const Icon(Icons.qr_code_scanner),
                ),
              ],
            ),
      body: SafeArea(
        top: navigation.currentIndex == 2,
        bottom: false,
        child: navigation,
      ),
      bottomNavigationBar: _MemberNavigation(navigation: navigation),
    ),
  );
}

class _MemberNavigation extends StatelessWidget {
  const _MemberNavigation({required this.navigation});
  final StatefulNavigationShell navigation;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          MobileStyle.of(context).featureRadius,
        ),
        child: NavigationBar(
          height: 68 + MediaQuery.textScalerOf(context).scale(12),
          labelBehavior: MediaQuery.textScalerOf(context).scale(12) > 18
              ? NavigationDestinationLabelBehavior.onlyShowSelected
              : NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: navigation.currentIndex,
          onDestinationSelected: (index) => navigation.goBranch(
            index,
            initialLocation: index == navigation.currentIndex,
          ),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.fitness_center_outlined),
              selectedIcon: Icon(Icons.fitness_center),
              label: 'Rutinas',
            ),
            NavigationDestination(
              icon: Icon(Icons.restaurant_outlined),
              selectedIcon: Icon(Icons.restaurant),
              label: 'Comidas',
            ),
            NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights),
              label: 'Progreso',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Perfil',
            ),
          ],
        ),
      ),
    ),
  );
}

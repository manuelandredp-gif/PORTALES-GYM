import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/feature_providers.dart';
import '../design_system/design_system.dart';
import 'widgets/member_toolbar.dart';

/// Orden de las ramas del shell en `socio_router.dart`.
abstract final class MemberBranch {
  static const inicio = 0, logros = 1, entreno = 2, perfil = 3;
  static const comidas = 4, progreso = 5;
}

class MemberShell extends ConsumerWidget {
  const MemberShell({super.key, required this.navigation});
  final StatefulNavigationShell navigation;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = navigation.currentIndex;
    final ownAppBar = index == MemberBranch.logros;
    final noAppBar =
        ownAppBar ||
        index == MemberBranch.comidas ||
        index == MemberBranch.inicio ||
        index == MemberBranch.entreno;
    // En Android, "atrás" desde otra pestaña vuelve a Inicio; solo desde Inicio
    // sale de la app (antes cerraba la app desde Comidas, Perfil, etc.).
    return PopScope(
      canPop: index == MemberBranch.inicio,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) navigation.goBranch(MemberBranch.inicio);
      },
      child: GymBackdrop(
        image: index == MemberBranch.entreno
            ? GymImages.athlete(ref.watch(memberContextProvider).value?.sex)
            : GymImages.background,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: noAppBar ? null : const MemberToolbar(),
          body: SafeArea(
            top: noAppBar && !ownAppBar,
            bottom: false,
            child: navigation,
          ),
          bottomNavigationBar: MemberNavigation(navigation: navigation),
        ),
      ),
    );
  }
}

class MemberNavigation extends StatelessWidget {
  const MemberNavigation({super.key, required this.navigation});
  final StatefulNavigationShell navigation;

  void _go(int branch) => navigation.goBranch(
    branch,
    initialLocation: branch == navigation.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = MediaQuery.textScalerOf(context).scale(12) > 18;
    Widget item(
      int branch,
      IconData icon,
      IconData selectedIcon,
      String label,
    ) => Expanded(
      // Con letra grande solo la pestaña activa muestra su nombre: le damos el
      // triple de ancho para que no se corte ("Log…", "Entr…").
      flex: compact && navigation.currentIndex == branch ? 3 : 1,
      child: MemberNavItem(
        icon: icon,
        selectedIcon: selectedIcon,
        label: label,
        selected: navigation.currentIndex == branch,
        showLabel: !compact || navigation.currentIndex == branch,
        onTap: () => _go(branch),
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(
              MobileStyle.of(context).featureRadius,
            ),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: SizedBox(
            height: 64 + MediaQuery.textScalerOf(context).scale(12),
            child: Row(
              children: [
                item(
                  MemberBranch.inicio,
                  Icons.home_outlined,
                  Icons.home,
                  'Inicio',
                ),
                item(
                  MemberBranch.entreno,
                  Icons.fitness_center_outlined,
                  Icons.fitness_center,
                  'Entreno',
                ),
                SizedBox(
                  width: 80,
                  child: Center(child: QuickActionsButton(onGo: _go)),
                ),
                item(
                  MemberBranch.progreso,
                  Icons.show_chart_rounded,
                  Icons.insights_rounded,
                  'Progreso',
                ),
                item(
                  MemberBranch.perfil,
                  Icons.person_outline,
                  Icons.person,
                  'Perfil',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MemberNavItem extends StatelessWidget {
  const MemberNavItem({
    super.key,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.showLabel,
    required this.onTap,
  });
  final IconData icon, selectedIcon;
  final String label;
  final bool selected, showLabel;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? selectedIcon : icon, color: color),
            if (showLabel) ...[
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class QuickActionsButton extends StatelessWidget {
  const QuickActionsButton({super.key, required this.onGo});
  final ValueChanged<int> onGo;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Más opciones',
      child: Material(
        color: colors.primary,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _open(context),
          child: SizedBox.square(
            dimension: 48,
            child: Icon(Icons.add, size: 28, color: colors.onPrimary),
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) {
      void close(VoidCallback action) {
        Navigator.of(sheet).pop();
        action();
      }

      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('Registrar mi entrada'),
              onTap: () => close(() => context.push('/escanear')),
            ),
            ListTile(
              leading: const Icon(Icons.local_fire_department_outlined),
              title: const Text('Mi constancia'),
              onTap: () => close(() => context.push('/asistencia')),
            ),
            ListTile(
              leading: const Icon(Icons.restaurant_outlined),
              title: const Text('Comidas'),
              onTap: () => close(() => onGo(MemberBranch.comidas)),
            ),
            ListTile(
              leading: const Icon(Icons.emoji_events_outlined),
              title: const Text('Mis logros'),
              onTap: () => close(() => onGo(MemberBranch.logros)),
            ),
          ],
        ),
      );
    },
  );
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/feature_providers.dart';
import '../design_system/design_system.dart';
import 'features/progress/measurements_panel.dart';
import 'features/progress/progress_photos_panel.dart';
import 'features/training/weight_history_panel.dart';
import 'widgets/member_feature_widgets.dart';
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
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    builder: (sheet) => QuickRegisterSheet(
      onTraining: () => _closeThen(sheet, () => context.go('/rutinas')),
      onWeight: () => _openPanel(
        sheet,
        context,
        'Registrar peso',
        const WeightHistoryPanel(),
      ),
      onMeasurements: () => _openPanel(
        sheet,
        context,
        'Registrar medidas',
        const MeasurementsPanel(),
      ),
      onPhoto: () => _openPanel(
        sheet,
        context,
        'Foto de progreso',
        const ProgressPhotosPanel(),
      ),
      onFood: () => _closeThen(sheet, () => onGo(MemberBranch.comidas)),
      onCheckIn: () => _closeThen(sheet, () => context.push('/escanear')),
    ),
  );

  void _closeThen(BuildContext sheet, VoidCallback action) {
    Navigator.of(sheet).pop();
    action();
  }

  void _openPanel(
    BuildContext sheet,
    BuildContext context,
    String title,
    Widget panel,
  ) => _closeThen(sheet, () => showMemberPanel(context, title, panel));
}

/// Centro de acciones rápidas: abre los formularios existentes, no duplica
/// repositorios ni crea registros decorativos.
class QuickRegisterSheet extends StatelessWidget {
  const QuickRegisterSheet({
    super.key,
    required this.onTraining,
    required this.onWeight,
    required this.onMeasurements,
    required this.onPhoto,
    required this.onFood,
    required this.onCheckIn,
  });
  final VoidCallback onTraining, onWeight, onMeasurements, onPhoto, onFood;
  final VoidCallback onCheckIn;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: FractionallySizedBox(
      heightFactor: .92,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: ListView(
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outline,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Registrar', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'Añade nueva información a tu progreso.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            _RegisterAction(
              icon: Icons.fitness_center,
              title: 'Entrenamiento',
              detail: 'Registra un nuevo entreno',
              onTap: onTraining,
            ),
            _RegisterAction(
              icon: Icons.monitor_weight_outlined,
              title: 'Peso',
              detail: 'Actualiza tu peso',
              onTap: onWeight,
            ),
            _RegisterAction(
              icon: Icons.straighten,
              title: 'Medidas',
              detail: 'Registra tus medidas',
              onTap: onMeasurements,
            ),
            _RegisterAction(
              icon: Icons.camera_alt_outlined,
              title: 'Foto de progreso',
              detail: 'Sube una nueva foto · fecha de hoy',
              onTap: onPhoto,
            ),
            _RegisterAction(
              icon: Icons.restaurant_outlined,
              title: 'Comida',
              detail: 'Registra lo que comiste',
              onTap: onFood,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onCheckIn,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Registrar mi entrada'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RegisterAction extends StatelessWidget {
  const _RegisterAction({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });
  final IconData icon;
  final String title, detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '$title. $detail',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 72),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(icon, color: theme.colorScheme.primary, size: 28),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(detail, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

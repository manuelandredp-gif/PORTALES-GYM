import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/models/attendance_history.dart';
import '../../../../core/models/training.dart';
import '../../../../data/feature_providers.dart';
import '../../../../design_system/design_system.dart';
import '../../achievements/achievement_provider.dart';
import '../../attendance/attendance_controller.dart';
import '../../notices/notices_controller.dart';
import '../../nutrition/nutrition_controller.dart';
import '../../training/training_providers.dart';

/// Etiqueta del acceso a avisos con el número sin leer (texto, no solo color).
String _noticesLabel(WidgetRef ref) {
  final unread = ref.watch(myNoticesProvider).value?.unread ?? 0;
  return unread == 0 ? 'Avisos' : 'Avisos ($unread nuevos)';
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(workoutSyncProvider);
    final member = ref.watch(memberContextProvider).value;
    final routine = ref.watch(routineProvider);
    final nutrition = ref.watch(nutritionControllerProvider);
    final attendance = ref.watch(attendanceControllerProvider);
    final achievements = ref.watch(achievementsProvider);
    final greeting = _greeting(member?.name.split(' ').first);

    return MobilePage(
      children: [
        GymHero(
          title: greeting.title,
          description: greeting.subtitle,
          image: GymImages.athlete(member?.sex),
          compact: true,
        ),

        // -- Training card --
        _SectionHeader(
          icon: Icons.fitness_center,
          title: 'Entrenamiento',
          onTap: () => context.go('/rutinas'),
        ),
        _TrainingCard(routine: routine, onTap: () => context.go('/rutinas')),
        const SizedBox(height: 20),

        // -- Nutrition card --
        _SectionHeader(
          icon: Icons.restaurant_menu,
          title: 'Alimentación',
          onTap: () => context.go('/nutricion'),
        ),
        _NutritionCard(
          nutrition: nutrition,
          onTap: () => context.go('/nutricion'),
        ),
        const SizedBox(height: 20),

        // -- Streak + Achievement row --
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _StreakMini(
                attendance: attendance,
                onTap: () => context.push('/asistencia'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _AchievementMini(
                achievements: achievements,
                onTap: () => context.go('/logros'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // -- Quick actions --
        Text('Acceso rápido', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _QuickChip(
              icon: Icons.campaign_outlined,
              label: _noticesLabel(ref),
              onTap: () => context.push('/avisos'),
            ),
            _QuickChip(
              icon: Icons.fitness_center,
              label: 'Máquinas',
              onTap: () => context.push('/maquinas'),
            ),
            _QuickChip(
              icon: Icons.qr_code_scanner,
              label: 'Escanear QR',
              onTap: () => context.push('/escanear'),
            ),
            _QuickChip(
              icon: Icons.menu_book_outlined,
              label: 'Recetas',
              onTap: () => context.push('/recetas'),
            ),
            _QuickChip(
              icon: Icons.credit_card,
              label: 'Mi tarjeta',
              onTap: () => context.push('/tarjeta'),
            ),
            _QuickChip(
              icon: Icons.emoji_events_outlined,
              label: 'Logros',
              onTap: () => context.go('/logros'),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

({String title, String subtitle}) _greeting(String? firstName) {
  final hour = DateTime.now().hour;
  final name = firstName ?? 'campeón';
  if (hour < 12) {
    return (
      title: 'Buenos días, $name',
      subtitle: 'Un gran día para entrenar.',
    );
  }
  if (hour < 18) {
    return (
      title: 'Buenas tardes, $name',
      subtitle: 'Tu cuerpo te lo agradecerá.',
    );
  }
  return (
    title: 'Buenas noches, $name',
    subtitle: 'Entrena hoy, descansa mejor.',
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Text(
              'Ver todo',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  const _TrainingCard({required this.routine, required this.onTap});
  final AsyncValue<TrainingRoutine?> routine;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MobileFeaturePanel(
      child: InkWell(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.fitness_center,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    routine.isLoading
                        ? 'Cargando…'
                        : routine.hasError
                        ? 'Sin conexión'
                        : routine.value?.title ?? 'Sin rutina asignada',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    routine.isLoading
                        ? 'Preparando tu plan de entrenamiento'
                        : routine.hasError
                        ? 'Consulta tu rutina o vuelve a intentar cargarla.'
                        : routine.value == null
                        ? 'Prepara un plan para comenzar y adaptarlo con tu entrenador.'
                        : '${routine.value!.days.length} días en tu plan de entrenamiento.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    routine.value != null
                        ? 'Ver mi entrenamiento'
                        : 'Ir a mi entrenamiento',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class _NutritionCard extends StatelessWidget {
  const _NutritionCard({required this.nutrition, required this.onTap});
  final AsyncValue<NutritionState> nutrition;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = nutrition.value?.plan;
    final hasData = plan != null;

    return MobileFeaturePanel(
      child: InkWell(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.restaurant_menu,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    hasData
                        ? '${plan.actualKcal.toStringAsFixed(0)} / ${plan.targetKcal.toStringAsFixed(0)} kcal'
                        : nutrition.isLoading
                        ? 'Cargando…'
                        : 'Sin plan activo',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            if (hasData) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (plan.actualKcal / plan.targetKcal).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _MacroPill(
                    label: 'Proteína',
                    value: '${plan.actualProtein.toStringAsFixed(0)}g',
                    color: const Color(0xFF34C759),
                  ),
                  const SizedBox(width: 8),
                  _MacroPill(
                    label: 'Carbos',
                    value: '${plan.actualCarbs.toStringAsFixed(0)}g',
                    color: const Color(0xFF007AFF),
                  ),
                  const SizedBox(width: 8),
                  _MacroPill(
                    label: 'Grasas',
                    value: '${plan.actualFat.toStringAsFixed(0)}g',
                    color: const Color(0xFFFF9F0A),
                  ),
                ],
              ),
            ],
            if (!hasData && !nutrition.isLoading) ...[
              const SizedBox(height: 8),
              Text(
                'Prepara tus comidas con recetas y porciones para ti.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakMini extends StatelessWidget {
  const _StreakMini({required this.attendance, required this.onTap});
  final AsyncValue<AttendanceViewState> attendance;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final streak = attendance.value?.streak ?? 0;
    final best = attendance.value?.best ?? 0;
    return MobileFeaturePanel(
      child: InkWell(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  color: streak > 0
                      ? const Color(0xFFFF9F0A)
                      : theme.colorScheme.onSurfaceVariant,
                  size: 28,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    streak > 0 ? '$streak días' : 'Sin racha',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              streak > 0 && streak == best
                  ? '¡Tu mejor racha!'
                  : streak > 0
                  ? 'Racha actual'
                  : 'Ve al gym para empezar',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _AchievementMini extends StatelessWidget {
  const _AchievementMini({required this.achievements, required this.onTap});
  final AsyncValue<AchievementsState> achievements;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = achievements.value;
    final unlocked = data?.totalUnlocked ?? 0;
    final total = data?.totalAvailable ?? 0;
    return MobileFeaturePanel(
      child: InkWell(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.emoji_events_rounded,
                  color: unlocked > 0
                      ? const Color(0xFFFFD60A)
                      : theme.colorScheme.onSurfaceVariant,
                  size: 28,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    total > 0 ? '$unlocked / $total' : 'Logros',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              unlocked == 0
                  ? 'Empieza a desbloquear'
                  : '$unlocked logros desbloqueados',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ActionChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      onPressed: onTap,
      side: BorderSide(color: theme.colorScheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}

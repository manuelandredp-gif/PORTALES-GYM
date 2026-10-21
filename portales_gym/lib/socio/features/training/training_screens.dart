import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/training.dart';
import 'training_providers.dart';
import '../../../data/feature_providers.dart';
import '../../../design_system/design_system.dart';
import '../attendance/attendance_controller.dart';

class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});
  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  bool _busy = false;
  String? _error;
  Future<void> _generate() async {
    setState(() => _busy = true);
    final result = await ref.read(trainingRepositoryProvider).generateRoutine();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
    });
    if (result.esExito) ref.invalidate(routineProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final attendance = ref.watch(attendanceControllerProvider);
    final streak = attendance.value?.streak ?? 0;

    return MobilePage(
      children: [
        GymHero(
          title: 'Tu entrenamiento',
          image: GymImages.athlete(ref.watch(memberContextProvider).value?.sex),
          compact: true,
          description:
              'Elige un día, revisa tus ejercicios y registra tu sesión.',
        ),

        if (streak > 0) ...[
          MobileFeaturePanel(
            calm: true,
            child: Row(
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: Color(0xFFFF9F0A),
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '$streak ${streak == 1 ? 'día' : 'días'} de racha — ¡no la pierdas!',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),

        ref
            .watch(routineProvider)
            .when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => Column(
                children: [
                  const MobileEmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: 'Sin conexión',
                    detail:
                        'No pudimos cargar tu rutina. Revisa tu conexión e inténtalo de nuevo.',
                  ),
                  FilledButton.icon(
                    onPressed: () => ref.invalidate(routineProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
              data: (routine) => routine == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const MobileEmptyState(
                          icon: Icons.fitness_center,
                          title: 'Tu plan empieza aquí',
                          detail:
                              'Puedes comenzar con una plantilla de ejercicios del catálogo. Tu entrenador puede adaptarla.',
                        ),
                        FilledButton.icon(
                          onPressed: _busy ? null : _generate,
                          icon: const Icon(Icons.auto_awesome),
                          label: Text(
                            _busy ? 'Preparando…' : 'Preparar mi rutina',
                          ),
                        ),
                      ],
                    )
                  : _RoutineContent(routine: routine),
            ),
        const SizedBox(height: 20),

        // -- Quick links --
        Text('Más', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        MobileActionRow(
          icon: Icons.emoji_events_outlined,
          title: 'Mis récords',
          detail: 'Tus mejores marcas en cada ejercicio.',
          onTap: () => context.push('/records'),
        ),
        MobileActionRow(
          icon: Icons.trending_up,
          title: 'Mi progreso',
          detail: 'Rachas, logros y sesiones completadas.',
          onTap: () => context.go('/progreso'),
        ),
      ],
    );
  }
}

class _RoutineContent extends StatelessWidget {
  const _RoutineContent({required this.routine});
  final TrainingRoutine routine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // -- Routine header card --
        MobileFeaturePanel(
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
                  Icons.assignment_outlined,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(routine.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      routine.source == 'plantilla'
                          ? 'Plan generado · ${routine.days.length} días'
                          : 'Plan personalizado · ${routine.days.length} días',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // -- Day cards --
        for (final day in routine.days) ...[
          _DayCard(day: day),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day});
  final TrainingDay day;

  IconData get _icon {
    final lower = day.name.toLowerCase();
    if (lower.contains('pierna') || lower.contains('inferior')) {
      return Icons.directions_run;
    }
    if (lower.contains('pecho') ||
        lower.contains('brazo') ||
        lower.contains('superior')) {
      return Icons.fitness_center;
    }
    if (lower.contains('espalda')) return Icons.accessibility_new;
    if (lower.contains('hombro')) return Icons.sports_martial_arts;
    if (lower.contains('cardio')) return Icons.favorite;
    return Icons.fitness_center;
  }

  Color _accent(ThemeData theme) {
    final lower = day.name.toLowerCase();
    if (lower.contains('pierna') || lower.contains('inferior')) {
      return const Color(0xFF34C759);
    }
    if (lower.contains('pecho') ||
        lower.contains('brazo') ||
        lower.contains('superior')) {
      return const Color(0xFF007AFF);
    }
    if (lower.contains('espalda')) return const Color(0xFFFF9F0A);
    if (lower.contains('cardio')) return const Color(0xFFFF453A);
    return theme.colorScheme.primary;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accent(theme);

    return MobileFeaturePanel(
      child: InkWell(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        onTap: () => context.push('/rutinas/dia/${day.id}'),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(_icon, color: accent, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Día ${day.index}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(day.name, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.list_alt,
                        size: 14,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${day.items.length} ${day.items.length == 1 ? 'ejercicio' : 'ejercicios'}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Training Day Detail
// ---------------------------------------------------------------------------

class TrainingDayScreen extends ConsumerWidget {
  const TrainingDayScreen({super.key, required this.dayId});
  final String dayId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Entrenamiento del día')),
      body: ref
          .watch(routineProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) =>
                const Center(child: Text('No se pudo cargar la rutina.')),
            data: (routine) {
              final day = dayById(routine, dayId);
              if (day == null) {
                return const Center(
                  child: Text('Este día no está disponible.'),
                );
              }
              return MobilePage(
                children: [
                  Text(
                    day.name,
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${day.items.length} ejercicios · Día ${day.index}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // -- Warm-up tip --
                  MobileFeaturePanel(
                    calm: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.tips_and_updates_outlined,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Calienta con movimientos suaves. Respeta tu recuperación y detente ante dolor.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // -- Exercise list --
                  for (var i = 0; i < day.items.length; i++) ...[
                    _ExerciseCard(item: day.items[i], number: i + 1),
                    if (i < day.items.length - 1) const SizedBox(height: 10),
                  ],

                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () =>
                          context.push('/rutinas/sesion/$dayId'),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Comenzar o retomar sesión'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.item, required this.number});
  final TrainingItem item;
  final int number;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MobileFeaturePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$number',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _DetailChip(
                          icon: Icons.repeat,
                          label: '${item.sets} × ${item.reps}',
                        ),
                        _DetailChip(
                          icon: Icons.timer_outlined,
                          label: '${item.restSeconds}s descanso',
                        ),
                        if (item.weight > 0)
                          _DetailChip(
                            icon: Icons.fitness_center,
                            label: '${item.weight.toStringAsFixed(item.weight == item.weight.roundToDouble() ? 0 : 1)} kg',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (item.instructions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 44),
              child: Text(
                item.instructions,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

TrainingDay? dayById(TrainingRoutine? routine, String id) {
  for (final day in routine?.days ?? <TrainingDay>[]) {
    if (day.id == id) return day;
  }
  return null;
}

// ---------------------------------------------------------------------------
// Records Screen
// ---------------------------------------------------------------------------

class RecordsScreen extends ConsumerWidget {
  const RecordsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mis récords')),
      body: ref
          .watch(recordsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MobileEmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: 'Sin conexión',
                    detail: 'No pudimos cargar tus récords.',
                  ),
                  FilledButton.icon(
                    onPressed: () => ref.invalidate(recordsProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
            data: (rows) => MobilePage(
              children: [
                if (rows.isEmpty)
                  const MobileEmptyState(
                    icon: Icons.leaderboard_outlined,
                    title: 'Sin récords aún',
                    detail:
                        'Tus mejores marcas aparecen al sincronizar las series con peso.',
                  ),
                if (rows.isNotEmpty) ...[
                  MobileFeaturePanel(
                    calm: true,
                    child: Row(
                      children: [
                        Icon(
                          Icons.emoji_events_rounded,
                          color: const Color(0xFFFFD60A),
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${rows.length} ${rows.length == 1 ? 'marca personal' : 'marcas personales'}',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                for (final row in rows)
                  _RecordCard(row: row),
              ],
            ),
          ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weight = row['weight_kg'];
    final reps = row['reps'];
    final date = row['achieved_on']?.toString() ?? '';
    final name = row['exercise_name']?.toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MobileFeaturePanel(
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFFFD60A).withValues(alpha: .15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.military_tech_rounded,
                color: Color(0xFFFFD60A),
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (name != null)
                    Text(name, style: theme.textTheme.titleSmall),
                  Text(
                    '$weight kg · $reps repeticiones',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (date.isNotEmpty)
                    Text(
                      date,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

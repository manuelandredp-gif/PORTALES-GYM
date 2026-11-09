import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/training.dart';
import 'training_providers.dart';
import 'training_error_state.dart';
import 'exercise_machine_linker.dart';
import '../../../data/feature_providers.dart';
import '../../../design_system/design_system.dart';
import '../attendance/attendance_controller.dart';

// ---------------------------------------------------------------------------
// Routine List Screen
// ---------------------------------------------------------------------------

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
          _StreakBanner(streak: streak),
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
              error: (error, _) => TrainingErrorState(
                error: error,
                onRetry: () => ref.invalidate(routineProvider),
              ),
              data: (routine) => routine == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const MobileEmptyState(
                          icon: Icons.fitness_center,
                          title: 'Tu plan empieza aquí',
                          detail: 'Puedes comenzar con una plantilla de ejercicios del catálogo. Tu entrenador puede adaptarla.',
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

class _StreakBanner extends StatelessWidget {
  const _StreakBanner({required this.streak});
  final int streak;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MobileFeaturePanel(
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
        for (final day in routine.days) ...[
          _DayCard(day: day),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Day Card — shows a representative machine photo from the day's exercises
// ---------------------------------------------------------------------------

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day});
  final TrainingDay day;

  static const _groupColors = <String, Color>{
    'pierna': Color(0xFF34C759),
    'inferior': Color(0xFF34C759),
    'pecho': Color(0xFF007AFF),
    'brazo': Color(0xFF007AFF),
    'superior': Color(0xFF007AFF),
    'espalda': Color(0xFFFF9F0A),
    'hombro': Color(0xFFAF52DE),
    'cardio': Color(0xFFFF453A),
  };

  Color _accent(ThemeData theme) {
    final lower = day.name.toLowerCase();
    for (final entry in _groupColors.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return theme.colorScheme.primary;
  }

  ExerciseMachineLink? get _representativeLink {
    for (final item in day.items) {
      final link = ExerciseMachineLinker.link(item);
      if (link != null && !link.provisional) return link;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accent(theme);
    final link = _representativeLink;
    final tokens = MobileStyle.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(16);
    final showPhoto = link != null && textScale <= 24;

    return Material(
      color: theme.colorScheme.surface.withValues(alpha: .94),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        onTap: () => context.push('/rutinas/dia/${day.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showPhoto)
              SizedBox(
                height: 120,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      link.photoAsset,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      cacheWidth: 400,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: .72),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      bottom: 10,
                      child: Text(
                        'Día ${day.index}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (!showPhoto) ...[
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          '${day.index}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!showPhoto)
                          Text(
                            'Día ${day.index}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                              letterSpacing: .8,
                            ),
                          ),
                        Text(day.name, style: theme.textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          '${day.items.length} ${day.items.length == 1 ? 'ejercicio' : 'ejercicios'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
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
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Training Day Detail — editorial exercise cards with machine photos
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
            error: (error, _) => Center(
              child: TrainingErrorState(
                error: error,
                onRetry: () => ref.invalidate(routineProvider),
              ),
            ),
            data: (routine) {
              final day = dayById(routine, dayId);
              if (day == null) {
                return const Center(
                  child: Text('Este día no está disponible.'),
                );
              }
              return MobilePage(
                children: [
                  Text(day.name, style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    '${day.items.length} ejercicios · Día ${day.index}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _WarmUpTip(),
                  const SizedBox(height: 20),
                  for (var i = 0; i < day.items.length; i++) ...[
                    _EditorialExerciseCard(
                      item: day.items[i],
                      number: i + 1,
                      dayId: dayId,
                    ),
                    if (i < day.items.length - 1) const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.push('/rutinas/sesion/$dayId'),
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

class _WarmUpTip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MobileFeaturePanel(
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
    );
  }
}

// ---------------------------------------------------------------------------
// Editorial Exercise Card — photo, muscles, sets/reps, tap for detail
// ---------------------------------------------------------------------------

class _EditorialExerciseCard extends StatelessWidget {
  const _EditorialExerciseCard({
    required this.item,
    required this.number,
    required this.dayId,
  });
  final TrainingItem item;
  final int number;
  final String dayId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final link = ExerciseMachineLinker.link(item);
    final tokens = MobileStyle.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(16);
    final showPhoto = link != null && !link.provisional && textScale <= 24;

    final muscles = <String>[
      ...item.primaryMuscles,
      if (link?.animation != null) ...[
        if (item.primaryMuscles.isEmpty) link!.animation!.primaryMuscles,
      ],
    ];

    return Material(
      color: theme.colorScheme.surface.withValues(alpha: .94),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        onTap: () => context.push(
          Uri(
            path: '/rutinas/ejercicio/$dayId',
            queryParameters: {'eid': item.exerciseId},
          ).toString(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showPhoto)
              SizedBox(
                height: 180,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      link.photoAsset,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                      cacheWidth: 480,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: .78),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      top: 10,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$number',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (link.videoAsset != null)
                      Positioned(
                        right: 14,
                        top: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .6),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.play_circle_outline,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Demo',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 10,
                      child: Text(
                        item.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!showPhoto)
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
                          child: Text(
                            item.name,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  if (!showPhoto) const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _InfoChip(
                        icon: Icons.repeat,
                        label: '${item.sets} × ${item.reps}',
                      ),
                      _InfoChip(
                        icon: Icons.timer_outlined,
                        label: '${item.restSeconds}s',
                      ),
                      if (item.weight > 0)
                        _InfoChip(
                          icon: Icons.fitness_center,
                          label:
                              '${item.weight.toStringAsFixed(item.weight == item.weight.roundToDouble() ? 0 : 1)} kg',
                        ),
                    ],
                  ),
                  if (muscles.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final m in muscles.take(3)) _MuscleTag(label: m),
                      ],
                    ),
                  ],
                  if (link != null && showPhoto)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.photo_camera_outlined,
                            size: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              link.machineName,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (item.instructions.isNotEmpty && !showPhoto) ...[
                    const SizedBox(height: 8),
                    Text(
                      item.instructions,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});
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

class _MuscleTag extends StatelessWidget {
  const _MuscleTag({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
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
            error: (error, _) => Center(
              child: TrainingErrorState(
                error: error,
                onRetry: () => ref.invalidate(recordsProvider),
              ),
            ),
            data: (rows) => MobilePage(
              children: [
                if (rows.isEmpty)
                  const MobileEmptyState(
                    icon: Icons.leaderboard_outlined,
                    title: 'Sin récords aún',
                    detail: 'Tus mejores marcas aparecen al sincronizar las series con peso.',
                  ),
                if (rows.isNotEmpty) ...[
                  MobileFeaturePanel(
                    calm: true,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.emoji_events_rounded,
                          color: Color(0xFFFFD60A),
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
                for (final row in rows) _RecordCard(row: row),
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

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

TrainingDay? dayById(TrainingRoutine? routine, String id) {
  for (final day in routine?.days ?? <TrainingDay>[]) {
    if (day.id == id) return day;
  }
  return null;
}

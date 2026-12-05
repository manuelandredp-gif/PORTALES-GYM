import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/services/training_duration.dart';
import '../../../core/models/onboarding_draft.dart';
import '../../../core/models/training.dart';
import '../../../core/models/training_week.dart';
import '../../../data/gym_calendar.dart';
import '../../../design_system/design_system.dart';
import 'exercise_visuals.dart';
import 'training_providers.dart';

class TodayTrainingTab extends StatelessWidget {
  const TodayTrainingTab({
    super.key,
    required this.routine,
    required this.preferences,
    required this.weekday,
    this.today,
    this.timezone = 'America/Lima',
    this.week,
  });

  final TrainingRoutine routine;
  final OnboardingDraft? preferences;
  final int weekday;
  final DateTime? today;
  final String timezone;
  final TrainingWeek? week;

  @override
  Widget build(BuildContext context) {
    final schedule = week ?? TrainingWeek(routine, preferences);
    final slots = schedule.slots;
    final current = slots[weekday - 1];
    final rest = current.day == null;
    final next =
        schedule.upcoming ??
        slots.where((s) => s.day != null && s.weekday > weekday).firstOrNull ??
        (schedule.dated ? null : slots.where((s) => s.day != null).firstOrNull);
    final slot = rest ? next : current;
    final day = slot?.day;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (rest) ...[
          TrainingPanel(
            child: ListTile(
              leading: Icon(
                Icons.bedtime_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: const Text('Hoy toca recuperar'),
              subtitle: const Text('Descanso o movilidad suave'),
            ),
          ),
          if (day != null) ...[
            const SizedBox(height: 16),
            Text(
              'Próxima sesión',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
          ],
        ],
        if (slot != null && day != null)
          if (today != null && !rest)
            Consumer(
              builder: (context, ref, _) {
                final state = ref.watch(workoutForDayProvider(day.id));
                final log = state.value;
                final finished = log?.finishedAt;
                final completedLocally =
                    finished != null &&
                    DateUtils.isSameDay(
                      gymDateAt(finished, timezone: timezone),
                      today,
                    );
                final local = finished == null || completedLocally ? log : null;
                final synced = state.hasValue && local == null
                    ? _completedSession(
                        ref.watch(workoutHistoryProvider).value ?? const [],
                        day.id,
                      )
                    : null;
                return _DayPlan(
                  day: day,
                  focus: slot.focus,
                  log: local ?? synced,
                  completed: completedLocally || synced != null,
                  viewHistory: synced != null,
                  loading: state.isLoading && !state.hasValue,
                  onRetry: state.hasError
                      ? () => ref.invalidate(workoutForDayProvider(day.id))
                      : null,
                );
              },
            )
          else
            _DayPlan(
              day: day,
              focus: slot.focus,
              heading: rest ? _weekdays[slot.weekday - 1] : 'Hoy',
              preview: rest,
            ),
      ],
    );
  }

  WorkoutLog? _completedSession(List<Map<String, dynamic>> rows, String dayId) {
    for (final row in rows) {
      if (row['routine_day_id'] != dayId || row['id'] is! String) continue;
      final finished = DateTime.tryParse('${row['finished_at']}');
      final started = DateTime.tryParse('${row['started_at']}');
      if (finished == null ||
          started == null ||
          !DateUtils.isSameDay(
            gymDateAt(finished, timezone: timezone),
            today,
          )) {
        continue;
      }
      return WorkoutLog(
        id: row['id'] as String,
        dayId: dayId,
        startedAt: started,
        finishedAt: finished,
        sets: [
          for (final set in (row['sets'] as List? ?? const []).whereType<Map>())
            Map<String, Object?>.from(set),
        ],
      );
    }
    return null;
  }
}

const _weekdays = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

class _DayPlan extends StatelessWidget {
  const _DayPlan({
    required this.day,
    required this.focus,
    this.heading = 'Hoy',
    this.preview = false,
    this.log,
    this.completed = false,
    this.viewHistory = false,
    this.loading = false,
    this.onRetry,
  });

  final TrainingDay day;
  final TrainingFocus focus;
  final String heading;
  final bool preview, completed, viewHistory, loading;
  final WorkoutLog? log;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final workingSets = <Object?, int>{};
    for (final set in log?.sets ?? const <Map<String, Object?>>[]) {
      if (set['set_kind'] != 'warmup') {
        workingSets.update(
          set['exercise_id'],
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
    }
    bool done(TrainingItem item) =>
        item.sets > 0 && (workingSets[item.exerciseId] ?? 0) >= item.sets;

    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TodayWorkoutCard(
          day: day,
          focus: focus,
          heading: heading,
          action: completed
              ? 'Ver sesión completada'
              : preview
              ? 'Ver próxima sesión'
              : log != null
              ? 'Retomar entrenamiento'
              : 'Comenzar entrenamiento',
          startOnOpen: !preview && log == null,
          sessionPath: preview
              ? '/rutinas/dia/${day.id}'
              : viewHistory
              ? '/rutinas/sesiones'
              : null,
          loading: loading,
          onRetry: onRetry,
        ),
        if (day.items.isNotEmpty && !preview) ...[
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 5,
            children: [
              Text('Ejercicios del día', style: theme.textTheme.titleLarge),
              if (!loading && onRetry == null)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    child: Text(
                      '${day.items.where(done).length}/${day.items.length} completados',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in day.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: ExerciseRow(
                item: item,
                dayId: day.id,
                completed: loading || onRetry != null ? null : done(item),
              ),
            ),
        ],
      ],
    );
  }
}

class TodayWorkoutCard extends StatelessWidget {
  const TodayWorkoutCard({
    super.key,
    required this.day,
    required this.focus,
    this.heading = 'Hoy',
    this.action = 'Comenzar entrenamiento',
    this.startOnOpen = false,
    this.sessionPath,
    this.loading = false,
    this.onRetry,
  });

  final TrainingDay day;
  final TrainingFocus focus;
  final String heading, action;
  final String? sessionPath;
  final bool startOnOpen, loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final minutes = estimatedSessionMinutes(day);
    final photo = switch (focus) {
      TrainingFocus.pull => 'assets/images/workout-pull-hero.webp',
      TrainingFocus.push ||
      TrainingFocus.upper => 'assets/images/workout-push-hero.webp',
      _ => GymImages.workoutLower,
    };
    final enlarged = MediaQuery.textScalerOf(context).scale(16) > 21;
    return TrainingPanel(
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              photo,
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
              cacheWidth: 840,
              excludeFromSemantics: true,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFA070B0C),
                    const Color(0xFF080D10)
                        .withValues(alpha: enlarged ? .90 : .66),
                    const Color(0xFF080D10)
                        .withValues(alpha: enlarged ? .82 : .06),
                  ],
                  stops: const [0, .45, 1],
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Color(0xEF080D10),
                  ],
                  stops: [0, .41, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    child: Text(
                      heading,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                FractionallySizedBox(
                  widthFactor: enlarged ? 1 : .66,
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        day.name,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        trainingDayMuscles(day, focus),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFFCED7DB),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _Fact(
                      icon: Icons.fitness_center_outlined,
                      text:
                          '${day.items.length} ${day.items.length == 1 ? 'ejercicio' : 'ejercicios'}',
                    ),
                    if (minutes != null)
                      _Fact(
                        icon: Icons.schedule_outlined,
                        text: '≈ $minutes min',
                      ),
                  ],
                ),
                if (day.items.isNotEmpty) const SizedBox(height: 10),
                if (loading && day.items.isNotEmpty)
                  const LinearProgressIndicator(
                    semanticsLabel: 'Consultando sesión',
                  )
                else if (day.items.isNotEmpty)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed:
                          onRetry ??
                          () => context.push(
                            sessionPath ??
                                Uri(
                                  path: '/rutinas/sesion/${day.id}',
                                  queryParameters: startOnOpen
                                      ? const {'start': '1'}
                                      : null,
                                ).toString(),
                          ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            onRetry == null
                                ? Icons.play_arrow_rounded
                                : Icons.refresh,
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              onRetry == null ? action : 'Reintentar sesión',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 6),
      Text(
        text,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: Colors.white),
      ),
    ],
  );
}

class ExerciseRow extends StatelessWidget {
  const ExerciseRow({
    super.key,
    required this.item,
    required this.dayId,
    this.completed,
  });
  final TrainingItem item;
  final String dayId;
  final bool? completed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return TrainingExerciseTile(
      name: item.name,
      subtitle: '${item.sets} series · ${item.reps} reps',
      visual: ExerciseVisualResolver.forItem(item, preferDemonstration: true),
      trailing: completed == null
          ? const Icon(Icons.chevron_right_rounded, size: 19)
          : Icon(
              completed!
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: completed! ? colors.primary : colors.onSurfaceVariant,
              semanticLabel: completed!
                  ? 'Ejercicio completado'
                  : 'Ejercicio pendiente',
              size: 20,
            ),
      onTap: () => context.push(
        Uri(
          path: '/rutinas/ejercicio/$dayId',
          queryParameters: {'eid': item.exerciseId},
        ).toString(),
      ),
    );
  }
}

String trainingDayMuscles(TrainingDay? day, TrainingFocus focus) {
  final muscles = <String, String>{};
  for (final item in day?.items ?? const <TrainingItem>[]) {
    final primary = item.primaryMuscles.firstOrNull
        ?.split(RegExp(r'[,;.]'))
        .first
        .trim();
    final group = primary?.isNotEmpty == true
        ? primary!
        : exerciseZoneLabel(item.zone);
    if (group.isNotEmpty) muscles.putIfAbsent(group.toLowerCase(), () => group);
  }
  return muscles.isEmpty
      ? trainingFocusDescription(focus)
      : muscles.values.take(4).join(' · ');
}

String trainingFocusDescription(TrainingFocus focus) => switch (focus) {
  TrainingFocus.push => 'Pecho, hombros y tríceps',
  TrainingFocus.pull => 'Espalda, deltoides posteriores y bíceps',
  TrainingFocus.legs => 'Piernas, glúteos y pantorrillas',
  TrainingFocus.upper => 'Pecho, espalda, hombros y brazos',
  TrainingFocus.full => 'Cuerpo completo',
  TrainingFocus.mobility => 'Recuperación y movimiento suave',
  TrainingFocus.rest => 'Recuperación',
};

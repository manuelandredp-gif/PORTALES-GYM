import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/services/training_duration.dart';
import '../../../core/models/onboarding_draft.dart';
import '../../../core/models/training.dart';
import '../../../core/models/training_week.dart';
import '../../../design_system/design_system.dart';
import 'exercise_machine_linker.dart';

/// "Plan del día": la sesión que toca hoy según tu semana, o el descanso.
class TodayTrainingTab extends StatelessWidget {
  const TodayTrainingTab({
    super.key,
    required this.routine,
    required this.preferences,
    required this.weekday,
  });
  final TrainingRoutine routine;
  final OnboardingDraft? preferences;
  final int weekday;
  @override
  Widget build(BuildContext context) {
    final week = TrainingWeek(routine, preferences);
    final today = week.slots.where((s) => s.weekday == weekday).firstOrNull;
    final training = week.slots.where((s) => s.day != null).toList();
    // Sin sesión hoy: la siguiente de la semana o, si ya pasó, la del lunes.
    final slot = today?.day != null
        ? today
        : training.where((s) => s.weekday > weekday).firstOrNull ??
              training.firstOrNull;
    final day = slot?.day;
    final rest = today?.day == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (rest) ...[const _RestToday(), const SizedBox(height: 18)],
        if (slot != null && day != null) ...[
          if (rest)
            Text(
              'Próxima sesión',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          if (rest) const SizedBox(height: 10),
          TodayWorkoutCard(
            day: day,
            focus: slot.focus,
            heading: rest ? _weekdays[slot.weekday - 1] : 'Hoy',
          ),
          if (day.items.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text(
              'Ejercicios del día',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
          ],
          for (final item in day.items) ...[
            ExerciseRow(item: item, dayId: day.id),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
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

/// Tarjeta principal de hoy: foto, músculos, ejercicios, duración y "Comenzar".
class TodayWorkoutCard extends StatelessWidget {
  const TodayWorkoutCard({
    super.key,
    required this.day,
    required this.focus,
    this.heading = 'Hoy',
  });
  final TrainingDay day;
  final TrainingFocus focus;

  /// "Hoy" o el día de la próxima sesión ("Lunes").
  final String heading;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final minutes = estimatedSessionMinutes(day);
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 24;
    final photo = focus == TrainingFocus.legs
        ? GymImages.workoutLower
        : GymImages.workoutUpper;
    return Semantics(
      container: true,
      label: '$heading: ${day.name}',
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            MobileStyle.of(context).cardRadius,
          ),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _WorkoutHero(
              heading: heading,
              name: day.name,
              focus: focus,
              photo: photo,
              largeText: largeText,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WorkoutFacts(
                    exerciseCount: day.items.length,
                    minutes: minutes,
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    button: true,
                    label: 'Comenzar entrenamiento ${day.name}',
                    child: FilledButton(
                      onPressed: () =>
                          context.push('/rutinas/sesion/${day.id}'),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.play_arrow_rounded),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Comenzar entrenamiento',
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
      ),
    );
  }
}

class _WorkoutHero extends StatelessWidget {
  const _WorkoutHero({
    required this.heading,
    required this.name,
    required this.focus,
    required this.photo,
    required this.largeText,
  });
  final String heading, name, photo;
  final TrainingFocus focus;
  final bool largeText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = '$heading: $name';
    final description = trainingFocusDescription(focus);
    final content = Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(description, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 156,
            child: Image.asset(
              photo,
              fit: BoxFit.cover,
              cacheWidth: 900,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          content,
        ],
      );
    }
    return SizedBox(
      height: 220,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            photo,
            fit: BoxFit.cover,
            cacheWidth: 900,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: .12),
                  Colors.black.withValues(alpha: .86),
                ],
              ),
            ),
          ),
          content,
        ],
      ),
    );
  }
}

class _WorkoutFacts extends StatelessWidget {
  const _WorkoutFacts({required this.exerciseCount, required this.minutes});
  final int exerciseCount;
  final int? minutes;

  @override
  Widget build(BuildContext context) {
    final facts = [
      _Fact(icon: Icons.fitness_center, text: '$exerciseCount ejercicios'),
      if (minutes != null) _Fact(icon: Icons.schedule, text: '≈ $minutes min'),
    ];
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 24;
    if (!largeText) {
      return Wrap(spacing: 20, runSpacing: 10, children: facts);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < facts.length; i++) ...[
          _Fact(
            icon: i == 0 ? Icons.fitness_center : Icons.schedule,
            text: i == 0 ? '$exerciseCount ejercicios' : '≈ $minutes min',
            expandText: true,
          ),
          if (i < facts.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.text,
    this.expandText = false,
  });
  final IconData icon;
  final String text;
  final bool expandText;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 6),
        if (expandText)
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium))
        else
          Text(text, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

/// Fila de ejercicio: miniatura de la máquina si existe, series, repeticiones.
class ExerciseRow extends StatelessWidget {
  const ExerciseRow({super.key, required this.item, required this.dayId});
  final TrainingItem item;
  final String dayId;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 24;
    final link = ExerciseMachineLinker.link(item);
    final photo = link != null && !link.provisional ? link.photoAsset : null;
    return Semantics(
      button: true,
      label: '${item.name}. ${item.sets} series de ${item.reps} repeticiones',
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(
            Uri(
              path: '/rutinas/ejercicio/$dayId',
              queryParameters: {'eid': item.exerciseId},
            ).toString(),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: largeText
                ? _LargeExerciseRow(
                    item: item,
                    photo: photo,
                    colors: colors,
                    theme: theme,
                  )
                : _CompactExerciseRow(
                    item: item,
                    photo: photo,
                    colors: colors,
                    theme: theme,
                  ),
          ),
        ),
      ),
    );
  }
}

class _CompactExerciseRow extends StatelessWidget {
  const _CompactExerciseRow({
    required this.item,
    required this.photo,
    required this.colors,
    required this.theme,
  });
  final TrainingItem item;
  final String? photo;
  final ColorScheme colors;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _ExerciseThumbnail(photo: photo, colors: colors),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.name, style: theme.textTheme.titleSmall),
            const SizedBox(height: 2),
            Text(
              '${item.sets} series · ${item.reps} reps',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
    ],
  );
}

class _LargeExerciseRow extends StatelessWidget {
  const _LargeExerciseRow({
    required this.item,
    required this.photo,
    required this.colors,
    required this.theme,
  });
  final TrainingItem item;
  final String? photo;
  final ColorScheme colors;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ExerciseThumbnail(photo: photo, colors: colors),
          const SizedBox(width: 12),
          Expanded(child: Text(item.name, style: theme.textTheme.titleSmall)),
          Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        '${item.sets} series · ${item.reps} reps',
        style: theme.textTheme.bodySmall,
      ),
    ],
  );
}

class _ExerciseThumbnail extends StatelessWidget {
  const _ExerciseThumbnail({required this.photo, required this.colors});
  final String? photo;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SizedBox.square(
      dimension: 56,
      child: photo != null
          ? Image.asset(
              photo!,
              fit: BoxFit.cover,
              cacheWidth: 168,
              excludeFromSemantics: true,
            )
          : ColoredBox(
              color: colors.surfaceContainerHigh,
              child: Icon(Icons.fitness_center, color: colors.primary),
            ),
    ),
  );
}

class _RestToday extends StatelessWidget {
  const _RestToday();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.bedtime_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hoy toca recuperar',
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    'Descansa o haz movilidad suave. Si quieres, puedes adelantar tu próxima sesión.',
                    style: theme.textTheme.bodySmall,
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

/// "Ejercicios": todos los de tu rutina (sin repetir) y la biblioteca completa.
class RoutineExercisesTab extends StatelessWidget {
  const RoutineExercisesTab({super.key, required this.routine});
  final TrainingRoutine? routine;
  @override
  Widget build(BuildContext context) {
    final seen = <String>{};
    final entries = [
      for (final day in routine?.days ?? const <TrainingDay>[])
        for (final item in day.items)
          if (seen.add(item.exerciseId)) (item: item, dayId: day.id),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              Icons.menu_book_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('Biblioteca de ejercicios'),
            subtitle: const Text('Guías con músculos, equipo y técnica'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/ejercicios'),
          ),
        ),
        if (entries.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'En tu rutina (${entries.length})',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
        ],
        for (final entry in entries) ...[
          ExerciseRow(item: entry.item, dayId: entry.dayId),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// Qué trabaja cada tipo de día; lo usan la semana y "Plan del día".
String trainingFocusDescription(TrainingFocus focus) => switch (focus) {
  TrainingFocus.push => 'Pecho, hombros y tríceps.',
  TrainingFocus.pull => 'Espalda, deltoides posteriores y bíceps.',
  TrainingFocus.legs => 'Piernas, glúteos y pantorrillas.',
  TrainingFocus.upper => 'Pecho, espalda, hombros y brazos.',
  TrainingFocus.full => 'Trabajo de cuerpo completo.',
  TrainingFocus.mobility => 'Recuperación y movimiento suave.',
  TrainingFocus.rest => 'Recupera energía para la próxima semana.',
};

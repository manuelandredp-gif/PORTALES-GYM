import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/models/training.dart';
import '../../../../core/models/training_week.dart';
import '../../../../data/feature_providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../member_plan_preferences.dart';
import '../../training/training_providers.dart';

class HomeWorkoutAction extends ConsumerWidget {
  const HomeWorkoutAction({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routineState = ref.watch(routineProvider);
    final routine = routineState.value;
    if (routine == null || routine.days.every((day) => day.items.isEmpty)) {
      return _WorkoutActionCard(
        title: 'Tu entrenamiento',
        label: routineState.isLoading ? null : 'Ir a Entreno',
        onPressed: () => context.go('/rutinas'),
      );
    }

    final logs = {
      for (final day in routine.days.where((day) => day.items.isNotEmpty))
        day: ref.watch(workoutForDayProvider(day.id)),
    };
    TrainingDay? activeDay;
    DateTime? latestStart;
    for (final entry in logs.entries) {
      final log = entry.value.value;
      if (log != null &&
          log.finishedAt == null &&
          (latestStart == null || log.startedAt.isAfter(latestStart))) {
        activeDay = entry.key;
        latestStart = log.startedAt;
      }
    }
    if (activeDay != null) {
      final day = activeDay;
      return _WorkoutActionCard(
        title: day.name,
        label: 'Retomar entrenamiento',
        onPressed: () => _open(context, day),
      );
    }

    final preferences = ref.watch(memberPlanPreferencesProvider);
    if (logs.values.any((state) => state.isLoading) || preferences.isLoading) {
      return const _WorkoutActionCard(title: 'Tu entrenamiento');
    }
    if (logs.values.any((state) => state.hasError)) {
      return _WorkoutActionCard(
        title: 'No pudimos consultar tus sesiones',
        label: 'Reintentar',
        onPressed: () {
          for (final day in logs.keys) {
            ref.invalidate(workoutForDayProvider(day.id));
          }
        },
      );
    }
    if (preferences.hasError) {
      return _WorkoutActionCard(
        title: 'No pudimos consultar tu horario',
        label: 'Reintentar',
        onPressed: () => ref.invalidate(memberPlanPreferencesProvider),
      );
    }

    final timezone =
        ref.watch(memberContextProvider).value?.gymTimezone ?? 'America/Lima';
    final today = gymToday(ref.watch(clockProvider), timezone: timezone);
    final day = TrainingWeek(
      routine,
      preferences.value,
    ).slots[today.weekday - 1].day;
    if (day == null || day.items.isEmpty) {
      return _WorkoutActionCard(
        title: 'Hoy no tienes entrenamiento programado',
        label: 'Ver mi rutina',
        onPressed: () => context.go('/rutinas'),
      );
    }

    final finished = logs[day]?.value?.finishedAt;
    if (finished != null &&
        DateUtils.isSameDay(gymDateAt(finished, timezone: timezone), today)) {
      return _WorkoutActionCard(
        title: 'Entrenamiento de hoy completado',
        label: 'Ver mi sesión',
        onPressed: () => _open(context, day),
      );
    }

    return _WorkoutActionCard(
      title: day.name,
      label: 'Iniciar entrenamiento',
      onPressed: () => _open(context, day, start: true),
    );
  }

  void _open(BuildContext context, TrainingDay day, {bool start = false}) {
    if (ModalRoute.of(context)?.isCurrent == false) return;
    context.push(
      '/rutinas/sesion/${Uri.encodeComponent(day.id)}${start ? '?start=1' : ''}',
    );
  }
}

class _WorkoutActionCard extends StatelessWidget {
  const _WorkoutActionCard({required this.title, this.label, this.onPressed});
  final String title;
  final String? label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => MobileFeaturePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (label != null)
          FilledButton(onPressed: onPressed, child: Text(label!))
        else
          const LinearProgressIndicator(
            semanticsLabel: 'Consultando tu entrenamiento',
          ),
      ],
    ),
  );
}

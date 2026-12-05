import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/models/training.dart';
import '../../../../core/models/training_week.dart';
import '../../../../data/feature_providers.dart';
import '../../../member_plan_preferences.dart';
import '../../../widgets/member_reference_layout.dart';
import 'home_sections.dart';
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
        detail: 'Sesión en curso',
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
        title: 'Día de descanso',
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
      detail: 'Entrenamiento de hoy',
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
  const _WorkoutActionCard({
    required this.title,
    this.detail,
    this.label,
    this.onPressed,
  });
  final String title;
  final String? detail, label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    return MemberReferencePanel(
      key: const ValueKey('home-workout'),
      child: Stack(
        children: [
          if (style.dark && !style.largeText)
            const Positioned.fill(
              child: HomePhoto(
                asset: 'assets/images/workout-pull-hero.webp',
                widthFactor: .62,
                alignment: Alignment(.85, -.35),
              ),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: style.unit(116.5)),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                style.unit(16),
                style.unit(10.5),
                style.unit(16),
                style.unit(10.5),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (detail != null) ...[
                    Row(
                      children: [
                        style.dumbbell(23, style.gold),
                        style.space(8),
                        Flexible(
                          child: Text(
                            detail!,
                            style: style.text(13.5, color: style.muted),
                          ),
                        ),
                      ],
                    ),
                    style.gap(1),
                  ],
                  Text(
                    title,
                    style: style.text(
                      title.length > 25 ? 19 : 28,
                      weight: FontWeight.w700,
                      height: 1.06,
                    ),
                  ),
                  style.gap(6),
                  if (label == null)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Consultando tu entrenamiento',
                    )
                  else
                    FilledButton(
                      onPressed: onPressed,
                      style: FilledButton.styleFrom(
                        minimumSize: Size(style.unit(223), style.unit(35)),
                        padding: EdgeInsets.symmetric(
                          horizontal: style.unit(13),
                          vertical: style.unit(5),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(style.unit(13)),
                        ),
                        backgroundColor: style.gold,
                        foregroundColor: style.colors.onPrimary,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: style.text(14, weight: FontWeight.w700),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.play_arrow_rounded, size: style.unit(21)),
                          style.space(6),
                          Flexible(
                            child: Text(label!, textAlign: TextAlign.center),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

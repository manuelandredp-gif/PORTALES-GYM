import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/feature_providers.dart';
import '../../training/training_providers.dart';

/// Entrenamientos terminados esta semana frente a los días de la rutina.
typedef WeeklyGoal = ({int done, int goal});

/// Cuenta las sesiones terminadas desde el lunes a las 00:00 de [today]
/// (hora del gimnasio: [today] llega ya en su zona).
WeeklyGoal weeklyGoalFrom(
  List<Map<String, dynamic>> history,
  int goal,
  DateTime today,
) => (done: completedWorkoutsThisWeek(history, today), goal: goal);

/// `null` si aún no hay rutina con días: no hay meta que mostrar.
final homeWeeklyGoalProvider = FutureProvider.autoDispose<WeeklyGoal?>((
  ref,
) async {
  final member = await ref.watch(memberContextProvider.future);
  final routine = await ref.watch(routineProvider.future);
  final goal = routine?.days.length ?? 0;
  if (goal == 0) return null;
  final history = await ref.watch(workoutHistoryProvider.future);
  final today = gymToday(
    ref.watch(clockProvider),
    timezone: member.gymTimezone,
  );
  return weeklyGoalFrom(history, goal, today);
}, retry: (_, _) => null);

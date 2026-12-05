import '../domain/services/training_schedule.dart';
import 'onboarding_draft.dart';
import 'training.dart';

enum TrainingFocus { push, pull, legs, upper, full, mobility, rest }

class TrainingWeekSlot {
  const TrainingWeekSlot({required this.weekday, this.day});
  final int weekday;
  final TrainingDay? day;
  bool get recovery => day == null;
  TrainingFocus get focus {
    if (day == null) {
      return weekday == 7 ? TrainingFocus.rest : TrainingFocus.mobility;
    }
    final name = day!.name.toLowerCase();
    if (name.contains('movilidad') || name.contains('recuperación')) {
      return TrainingFocus.mobility;
    }
    if (name.contains('empuje')) return TrainingFocus.push;
    if (name.contains('tirón') || name.contains('tiron')) {
      return TrainingFocus.pull;
    }
    if (name.contains('pierna') || name.contains('inferior')) {
      return TrainingFocus.legs;
    }
    if (name.contains('torso') || name.contains('superior')) {
      return TrainingFocus.upper;
    }
    return TrainingFocus.full;
  }

  String get title =>
      day?.name ?? (weekday == 7 ? 'Descanso total' : 'Descanso / Movilidad');
}

/// Calendar placement never renames a saved day or changes its exercises/ID.
class TrainingWeek {
  TrainingWeek(
    TrainingRoutine routine,
    OnboardingDraft? preferences, {
    DateTime? date,
    List<PlannedTrainingSession> calendar = const [],
  }) {
    final ordered = [...routine.days]
      ..sort((a, b) => a.index.compareTo(b.index));
    if (date != null && calendar.isNotEmpty) {
      final days = {for (final day in ordered) day.id: day};
      DateTime civilDate(DateTime day) =>
          DateTime.utc(day.year, day.month, day.day);
      final monday = DateTime.utc(
        date.year,
        date.month,
        date.day - date.weekday + 1,
      );
      final sunday = monday.add(const Duration(days: 7));
      bool inWeek(DateTime? day) =>
          day != null &&
          !civilDate(day).isBefore(monday) &&
          civilDate(day).isBefore(sunday);
      final relevant = calendar.where((entry) => days.containsKey(entry.dayId));
      final hasDatedWeek = relevant.any(
        (entry) => inWeek(entry.date) || inWeek(entry.originalDate),
      );
      if (hasDatedWeek) {
        dated = true;
        final entries =
            relevant
                .where(
                  (entry) =>
                      entry.state != PlannedSessionState.plannedRest &&
                      entry.state != PlannedSessionState.skipped,
                )
                .toList()
              ..sort((a, b) => a.date.compareTo(b.date));
        slots = List.unmodifiable([
          for (var weekday = 1; weekday <= 7; weekday++)
            TrainingWeekSlot(
              weekday: weekday,
              day:
                  days[entries
                      .where(
                        (entry) =>
                            inWeek(entry.date) && entry.date.weekday == weekday,
                      )
                      .firstOrNull
                      ?.dayId],
            ),
        ]);
        final today = civilDate(date);
        final next = entries
            .where(
              (entry) =>
                  civilDate(entry.date).isAfter(today) &&
                  entry.state != PlannedSessionState.completed,
            )
            .firstOrNull;
        upcoming = next == null
            ? null
            : TrainingWeekSlot(
                weekday: next.date.weekday,
                day: days[next.dayId],
              );
        suggested = false;
        final assigned = slots.map((slot) => slot.day?.id).toSet();
        additionalDays = List.unmodifiable(
          ordered.where((day) => !assigned.contains(day.id)),
        );
        return;
      }
    }
    dated = false;
    upcoming = null;
    final raw = preferences?.answers['training_schedule'];
    final chosen = raw is Map
        ? raw.keys.map((k) => int.tryParse('$k')).toList()
        : <int?>[];
    final valid =
        chosen.length == ordered.length &&
        chosen.every((d) => d != null && d >= 1 && d <= 7) &&
        chosen.toSet().length == chosen.length;
    suggested = !valid;
    final weekdays = valid
        ? chosen.cast<int>().toList()
        : [..._suggested[ordered.length.clamp(0, 7)]!];
    weekdays.sort();
    final assignment = <int, TrainingDay>{
      for (var i = 0; i < weekdays.length && i < ordered.length; i++)
        weekdays[i]: ordered[i],
    };
    slots = List.unmodifiable([
      for (var d = 1; d <= 7; d++)
        TrainingWeekSlot(weekday: d, day: assignment[d]),
    ]);
    additionalDays = List.unmodifiable(ordered.skip(weekdays.length));
  }
  late final bool suggested;
  late final bool dated;
  late final TrainingWeekSlot? upcoming;
  late final List<TrainingWeekSlot> slots;
  late final List<TrainingDay> additionalDays;
  static const _suggested = <int, List<int>>{
    0: [],
    1: [1],
    2: [1, 4],
    3: [1, 3, 5],
    4: [1, 2, 4, 5],
    5: [1, 2, 3, 5, 6],
    6: [1, 2, 3, 4, 5, 6],
    7: [1, 2, 3, 4, 5, 6, 7],
  };
}

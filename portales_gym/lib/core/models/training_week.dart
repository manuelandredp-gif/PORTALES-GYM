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
  TrainingWeek(TrainingRoutine routine, OnboardingDraft? preferences) {
    final ordered = [...routine.days]
      ..sort((a, b) => a.index.compareTo(b.index));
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

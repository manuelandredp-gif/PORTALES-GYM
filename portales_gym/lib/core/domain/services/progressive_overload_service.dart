import '../../models/training.dart';

abstract final class ProgressiveOverloadService {
  static const effortOptions = {'Fácil', 'Justo', 'Al límite'};

  /// Requires two completed, comparable sessions and a verified equipment step.
  static double? nextWeight({
    required TrainingItem item,
    required WorkoutLog current,
    required List<Map<String, dynamic>> history,
  }) {
    final step = item.weightIncrementKg;
    if (step == null ||
        !step.isFinite ||
        step < .001 ||
        current.finishedAt == null ||
        item.sets < 1 ||
        item.reps < 1) {
      return null;
    }

    final sets = _workSets(item, current.sets);
    final weight = sets.firstOrNull?['weight_kg'];
    final kg = weight is num ? weight.toDouble() : null;
    if (kg == null ||
        !kg.isFinite ||
        kg <= 0 ||
        step > kg * .10 ||
        kg + step > 1000 ||
        !_metPrescription(item, sets, kg)) {
      return null;
    }

    // Find the latest completed encounter with this exercise. Missing, mixed
    // or unsuccessful work in that encounter cannot be skipped for older data.
    DateTime? latestAt;
    List<Map<String, Object?>>? latestSets;
    for (final row in history) {
      final started = DateTime.tryParse('${row['started_at']}');
      final finished = DateTime.tryParse('${row['finished_at']}');
      final rawSets = row['sets'];
      if (row['id'] == current.id ||
          started == null ||
          !started.isBefore(current.startedAt) ||
          finished == null ||
          !finished.isAfter(started) ||
          finished.isAfter(current.startedAt) ||
          (latestAt != null && !started.isAfter(latestAt)) ||
          rawSets is! List) {
        continue;
      }
      final previous = _workSets(
        item,
        rawSets.whereType<Map<String, Object?>>(),
      );
      if (previous.isEmpty) continue;
      latestAt = started;
      latestSets = previous;
    }

    return latestSets != null && _metPrescription(item, latestSets, kg)
        ? double.parse((kg + step).toStringAsFixed(3))
        : null;
  }

  static List<Map<String, Object?>> _workSets(
    TrainingItem item,
    Iterable<Map<String, Object?>> sets,
  ) => sets
      .where(
        (s) => s['exercise_id'] == item.exerciseId && s['set_kind'] != 'warmup',
      )
      .toList();

  static bool _metPrescription(
    TrainingItem item,
    List<Map<String, Object?>> sets,
    double kg,
  ) =>
      sets.length == item.sets &&
      sets.every(
        (s) =>
            s['set_kind'] == 'work' &&
            s['weight_kg'] == kg &&
            s['reps'] is int &&
            (s['reps'] as int) >= item.reps &&
            s['rpe'] == 'Fácil',
      );
}

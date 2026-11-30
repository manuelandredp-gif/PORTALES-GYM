import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/domain.dart';
import 'package:portales_gym/core/models/training.dart';

void main() {
  final start = DateTime.utc(2026, 11, 30, 15);
  final priorStart = start.subtract(const Duration(days: 2));

  TrainingItem itemWithStep(double? step) => TrainingItem(
    id: 'item',
    exerciseId: 'exercise',
    name: 'Remo',
    sets: 2,
    reps: 12,
    restSeconds: 90,
    instructions: '',
    weightIncrementKg: step,
  );

  Map<String, Object?> series({
    double kg = 40,
    int reps = 12,
    String? effort = 'Fácil',
    String kind = 'work',
  }) => {
    'exercise_id': 'exercise',
    'weight_kg': kg,
    'reps': reps,
    'rpe': effort,
    'set_kind': kind,
  };

  final work = [series(), series()];
  Map<String, dynamic> prior(
    List<Map<String, Object?>> sets, {
    int days = 0,
  }) => {
    'id': 'prior-$days',
    'started_at': priorStart.subtract(Duration(days: days)).toIso8601String(),
    'finished_at': priorStart
        .subtract(Duration(days: days))
        .add(const Duration(hours: 1))
        .toIso8601String(),
    'sets': sets,
  };

  double? next({
    double? step = 2,
    List<Map<String, Object?>>? sets,
    List<Map<String, dynamic>>? history,
    bool finished = true,
  }) => ProgressiveOverloadService.nextWeight(
    item: itemWithStep(step),
    current: WorkoutLog(
      id: 'current',
      dayId: 'day',
      startedAt: start,
      finishedAt: finished ? start.add(const Duration(hours: 1)) : null,
      sets: sets ?? work,
    ),
    history: history ?? [prior(work)],
  );

  test('usa el paso verificado tras dos sesiones comparables completas', () {
    expect(
      next(
        sets: [
          series(kg: 5, kind: 'warmup'),
          ...work,
        ],
      ),
      42,
    );
  });

  test('requiere evidencia anterior y nunca propone un paso desconocido o excesivo', () {
    expect(next(history: []), isNull);
    expect(next(finished: false), isNull);
    for (final step in [null, 0.0, double.nan, 5.0]) {
      expect(next(step: step), isNull);
    }
    final light = [series(kg: 5), series(kg: 5)];
    expect(next(step: 2.5, sets: light, history: [prior(light)]), isNull);
  });

  test('bloquea cargas mixtas, series incompletas y falta de margen', () {
    for (final sets in [
      [series()],
      [series(), series(kg: 37.5)],
      [series(), series(reps: 11)],
      [series(), series(effort: 'Justo')],
      [series(), series(effort: 'Al límite')],
      [series(), series(effort: null)],
    ]) {
      expect(next(sets: sets), isNull);
      expect(next(history: [prior(work, days: 2), prior(sets)]), isNull);
    }
  });
}

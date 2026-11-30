import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/domain.dart';
import 'package:portales_gym/core/models/training.dart';

void main() {
  final start = DateTime.utc(2026, 11, 30, 15);
  final priorStart = start.subtract(const Duration(days: 2));

  TrainingItem item({double? step = 2, String equipment = ''}) => TrainingItem(
    id: 'item',
    exerciseId: 'exercise',
    name: 'Remo',
    sets: 2,
    reps: 12,
    restSeconds: 90,
    instructions: '',
    weightIncrementKg: step,
    equipment: equipment,
  );

  Map<String, Object?> series({
    double kg = 40,
    int reps = 12,
    String? effort = 'Justo',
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

  WeightSuggestion? next({
    TrainingItem? exercise,
    List<Map<String, Object?>>? sets,
    List<Map<String, dynamic>> history = const [],
    bool finished = true,
  }) => ProgressiveOverloadService.next(
    item: exercise ?? item(),
    current: WorkoutLog(
      id: 'current',
      dayId: 'day',
      startedAt: start,
      finishedAt: finished ? start.add(const Duration(hours: 1)) : null,
      sets: sets ?? work,
    ),
    history: history,
  );

  test('sube un salto al completar todo sin llegar "Al límite"', () {
    // Una sola sesión basta; "Justo" también cuenta (antes exigía "Fácil" dos veces).
    expect(
      next(
        sets: [
          series(kg: 5, kind: 'warmup'),
          ...work,
        ],
      ),
      (kg: 42.0, lower: false),
    );
    expect(
      next(
        sets: [
          series(effort: 'Fácil'),
          series(effort: 'Fácil'),
        ],
      ),
      (kg: 42.0, lower: false),
    );
  });

  test('salto por equipo cuando el ejercicio no trae uno propio', () {
    expect(next(exercise: item(step: null, equipment: 'mancuerna'))?.kg, 42);
    expect(next(exercise: item(step: null, equipment: 'maquina'))?.kg, 45);
    // Peso corporal: sin sugerencia de peso.
    expect(
      next(exercise: item(step: null, equipment: 'peso_corporal')),
      isNull,
    );
  });

  test('mantiene si falta algo o el salto es desproporcionado', () {
    expect(next(finished: false), isNull);
    for (final step in [0.0, double.nan, 12.0]) {
      expect(
        next(exercise: item(step: step)),
        isNull,
        reason: '$step',
      );
    }
    // 2,5 kg sobre 5 kg es un 50 %: no.
    expect(
      next(exercise: item(step: 2.5), sets: [series(kg: 5), series(kg: 5)]),
      isNull,
    );
    for (final sets in [
      [series()], // falta una serie
      [series(), series(kg: 37.5)], // pesos mezclados
      [series(), series(effort: 'Al límite')],
      [series(), series(reps: 11)], // primera vez que falla: aún no baja
    ]) {
      expect(next(sets: sets), isNull, reason: '$sets');
    }
  });

  test('baja ~10 % si faltan repeticiones dos sesiones seguidas', () {
    final failed = [series(), series(reps: 10)];
    expect(
      next(
        sets: failed,
        history: [
          prior([series(reps: 11), series()]),
        ],
      ),
      (kg: 36.0, lower: true),
    );
    // La sesión anterior con otro peso no cuenta como fallo repetido.
    expect(
      next(
        sets: failed,
        history: [
          prior([series(kg: 37.5, reps: 9)]),
        ],
      ),
      isNull,
    );
    // nextWeight solo informa subidas.
    expect(
      ProgressiveOverloadService.nextWeight(
        item: item(),
        current: WorkoutLog(
          id: 'current',
          dayId: 'day',
          startedAt: start,
          finishedAt: start.add(const Duration(hours: 1)),
          sets: failed,
        ),
        history: [
          prior([series(reps: 11), series()]),
        ],
      ),
      isNull,
    );
  });

  test('última vez: primero esta sesión, luego la sesión más reciente', () {
    expect(
      ProgressiveOverloadService.lastSet(
        'exercise',
        [series(kg: 30)],
        [
          prior([series(kg: 20)]),
        ],
      ),
      (kg: 30.0, reps: 12),
    );
    expect(
      ProgressiveOverloadService.lastSet('exercise', const [], [
        prior([series(kg: 20)], days: 3),
        prior([series(kg: 25, reps: 8)]),
      ]),
      (kg: 25.0, reps: 8),
    );
    expect(
      ProgressiveOverloadService.lastSet('otro', [series()], const []),
      isNull,
    );
  });
}

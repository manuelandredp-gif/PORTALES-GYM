import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/services/workout_set_entry.dart';
import 'package:portales_gym/core/models/training.dart';

void main() {
  WorkoutLog log({
    List<Map<String, Object?>> sets = const [],
    DateTime? finished,
  }) => WorkoutLog(
    id: 'session',
    dayId: 'day',
    startedAt: DateTime.utc(2026),
    finishedAt: finished,
    sets: sets,
  );
  final at = DateTime.utc(2026, 11, 18, 10);
  final entry = WorkoutSetEntry.parse(
    weightText: ' 12,5 ',
    repsText: ' 10 ',
    effort: 'Al límite',
  ).valorOnull!;

  test('conserva sesión, otras series, esfuerzo y hora UTC', () {
    final original = log(
      sets: [
        {'exercise_id': 'other', 'set_number': 1},
        {'exercise_id': 'a', 'set_number': 1},
      ],
    );
    final saved = entry
        .append(workout: original, exerciseId: 'a', setId: 'set', at: at)
        .valorOnull!;
    expect(original.sets, hasLength(2));
    expect(saved.id, 'session');
    expect(saved.sets.last, {
      'id': 'set',
      'exercise_id': 'a',
      'set_number': 2,
      'weight_kg': 12.5,
      'reps': 10,
      'rpe': 'Al límite',
      'set_kind': 'work',
      'done_at': at.toIso8601String(),
    });
  });

  test(
    'rechaza números no finitos, fuera de límites y esfuerzo desconocido',
    () {
      for (final weight in ['NaN', 'Infinity', '-1', '1001', 'abc']) {
        expect(
          WorkoutSetEntry.parse(
            weightText: weight,
            repsText: '10',
            effort: 'Justo',
          ).esExito,
          isFalse,
        );
      }
      for (final reps in ['0', '101', '1.5', '']) {
        expect(
          WorkoutSetEntry.parse(
            weightText: '10',
            repsText: reps,
            effort: 'Justo',
          ).esExito,
          isFalse,
        );
      }
      expect(
        WorkoutSetEntry.parse(
          weightText: '10',
          repsText: '10',
          effort: '',
        ).esExito,
        isFalse,
      );
      expect(
        WorkoutSetEntry.parse(
          weightText: '0',
          repsText: '1',
          effort: 'Fácil',
        ).esExito,
        isTrue,
      );
    },
  );

  test(
    'bloquea sesiones cerradas y límites del contrato de sincronización',
    () {
      final closed = log(finished: at);
      final perExercise = log(
        sets: List.generate(100, (_) => {'exercise_id': 'a'}),
      );
      final total = log(
        sets: List.generate(200, (_) => {'exercise_id': 'other'}),
      );
      for (final current in [closed, perExercise, total]) {
        expect(
          entry
              .append(workout: current, exerciseId: 'a', setId: 'set', at: at)
              .esExito,
          isFalse,
        );
      }
      expect(
        entry
            .append(
              workout: log(
                sets: List.generate(199, (_) => {'exercise_id': 'other'}),
              ),
              exerciseId: 'a',
              setId: 'set',
              at: at,
            )
            .valorOnull!
            .sets,
        hasLength(200),
      );
    },
  );

  test('corrige y borra series de una sesión abierta y renumera', () {
    final open = log(
      sets: [
        {'id': '1', 'exercise_id': 'a', 'set_number': 1, 'reps': 8},
        {'id': '2', 'exercise_id': 'b', 'set_number': 1, 'reps': 8},
        {'id': '3', 'exercise_id': 'a', 'set_number': 2, 'reps': 8},
        {'id': '4', 'exercise_id': 'a', 'set_number': 3, 'reps': 8},
      ],
    );
    final fixed = entry.replace(workout: open, setId: '3').valorOnull!;
    expect(fixed.sets[2], {
      'id': '3',
      'exercise_id': 'a',
      'set_number': 2,
      'reps': 10,
      'weight_kg': 12.5,
      'rpe': 'Al límite',
    });
    expect(fixed.sets[0], open.sets[0]);
    final removed = open.removeSet('1');
    expect(removed.sets.map((s) => (s['id'], s['set_number'])), [
      ('2', 1),
      ('3', 1),
      ('4', 2),
    ]);
    expect(
      entry
          .replace(
            workout: log(finished: at),
            setId: '1',
          )
          .esExito,
      isFalse,
    );
  });
}

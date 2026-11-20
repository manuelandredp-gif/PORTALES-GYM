import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/training.dart';

void main() {
  test('preserva el esfuerzo por serie en la copia local y el payload', () {
    final source = <String, Object?>{
      'id': 'set-1',
      'exercise_id': 'exercise-1',
      'set_number': 1,
      'weight_kg': 42.5,
      'reps': 10,
      'rpe': 'Fácil',
    };
    final log = WorkoutLog(
      id: 'session-1',
      dayId: 'day-1',
      startedAt: DateTime.utc(2026, 11, 16),
      sets: [source],
    );
    source['rpe'] = 'Al límite';

    expect(log.sets.single['rpe'], 'Fácil');
    final restored = WorkoutLog.fromJson(log.toJson());
    expect(restored.sets.single['rpe'], 'Fácil');
    expect(restored.toJson()['sets'], [
      containsPair('rpe', 'Fácil'),
    ]);
  });
}

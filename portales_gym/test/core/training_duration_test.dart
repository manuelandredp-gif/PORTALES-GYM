import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/services/training_duration.dart';
import 'package:portales_gym/core/models/training.dart';

TrainingItem _item(int sets, int rest) => TrainingItem(
  id: 'i$sets$rest',
  exerciseId: 'e',
  name: 'Press',
  sets: sets,
  reps: 10,
  restSeconds: rest,
  instructions: '',
);

void main() {
  test('series × (trabajo + descanso), redondeado a 5 min hacia arriba', () {
    // 4×(40+90)=520 s + 3×(40+60)=300 s = 820 s ≈ 13,7 min → 15 min.
    final day = TrainingDay(
      id: 'd',
      name: 'Push',
      index: 1,
      items: [_item(4, 90), _item(3, 60)],
    );
    expect(estimatedSessionMinutes(day), 15);
  });

  test('sin series no se inventa una duración', () {
    expect(
      estimatedSessionMinutes(
        const TrainingDay(id: 'd', name: 'Vacío', index: 1, items: []),
      ),
      isNull,
    );
  });
}

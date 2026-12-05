import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/socio/features/training/exercise_visuals.dart';
import 'package:portales_gym/socio/features/training/mvp_example_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'cada ejercicio de referencia tiene un visual incluido y distinto',
    () async {
      final assets = <String>{};
      for (final exercise in MvpExampleCatalog.exercises) {
        final visual = ExerciseVisualResolver.forMetadata(
          name: exercise.name,
          zone: exercise.zone,
          equipment: exercise.equipment,
          libraryId: exercise.id,
        );
        expect(visual.asset, startsWith('assets/images/'));
        expect(visual.semanticLabel, isNotEmpty);
        expect(assets.add(visual.asset), isTrue, reason: exercise.id);
        expect(
          (await rootBundle.load(visual.asset)).lengthInBytes,
          greaterThan(0),
        );
      }
    },
  );

  test('una máquina confirmada conserva su foto real', () {
    const item = TrainingItem(
      id: 'item',
      exerciseId: 'exercise',
      name: 'Press de hombros en máquina',
      sets: 3,
      reps: 10,
      restSeconds: 90,
      instructions: '',
    );
    final visual = ExerciseVisualResolver.forItem(item);

    expect(visual.isVerifiedMachinePhoto, isTrue);
    expect(visual.asset, 'assets/images/machines/PORTALES-003-photo.webp');
  });

  test(
    'un ejercicio personalizado sin máquina confirmada sigue teniendo imagen',
    () {
      const item = TrainingItem(
        id: 'item',
        exerciseId: 'exercise',
        name: 'Remo con mancuerna adaptado',
        sets: 3,
        reps: 12,
        restSeconds: 90,
        instructions: '',
        zone: 'Espalda',
        equipment: 'Mancuernas',
        pattern: 'pull',
      );
      final visual = ExerciseVisualResolver.forItem(item);

      expect(visual.isVerifiedMachinePhoto, isFalse);
      expect(visual.asset, 'assets/images/training-pull.webp');
    },
  );
}

import '../../../core/models/training.dart';
import 'exercise_machine_linker.dart';

/// Imagen que acompaña un ejercicio sin alterar cómo se prescribe la rutina.
///
/// Las fotos de máquinas solo se usan cuando el vínculo está confirmado. Para
/// cualquier ejercicio personalizado sin una foto exacta, se muestra una
/// imagen contextual de su patrón/zona: cada ejercicio conserva una referencia
/// visual sin atribuir erróneamente una máquina concreta.
class ExerciseVisual {
  const ExerciseVisual({
    required this.asset,
    required this.semanticLabel,
    required this.isVerifiedMachinePhoto,
  });

  final String asset;
  final String semanticLabel;
  final bool isVerifiedMachinePhoto;
}

abstract final class ExerciseVisualResolver {
  static ExerciseVisual forItem(TrainingItem item) {
    final machine = ExerciseMachineLinker.link(item);
    if (machine != null && !machine.provisional) {
      return ExerciseVisual(
        asset: machine.photoAsset,
        semanticLabel: 'Foto de ${machine.machineName} en Portales Gym',
        isVerifiedMachinePhoto: true,
      );
    }
    return forMetadata(
      name: item.name,
      zone: item.zone,
      pattern: item.pattern,
      equipment: item.equipment,
      libraryId: item.libraryId,
    );
  }

  static ExerciseVisual forMetadata({
    required String name,
    required String zone,
    required String equipment,
    String pattern = '',
    String libraryId = '',
  }) {
    final value = '$name $zone $pattern $equipment $libraryId'.toLowerCase();
    if (_contains(value, const [
      'pierna',
      'sentadilla',
      'prensa',
      'glúteo',
      'femoral',
      'gemelo',
      'peso muerto',
      'hip thrust',
    ])) {
      return const ExerciseVisual(
        asset: 'assets/images/workout-lower.webp',
        semanticLabel: 'Imagen contextual de entrenamiento de piernas',
        isVerifiedMachinePhoto: false,
      );
    }
    if (_contains(value, const [
      'espalda',
      'tirón',
      'remo',
      'jalón',
      'dominada',
    ])) {
      return const ExerciseVisual(
        asset: 'assets/images/training-pull.webp',
        semanticLabel: 'Imagen contextual de entrenamiento de espalda',
        isVerifiedMachinePhoto: false,
      );
    }
    if (_contains(value, const [
      'pecho',
      'empuje',
      'press',
      'tríceps',
      'triceps',
    ])) {
      return const ExerciseVisual(
        asset: 'assets/images/training-push.webp',
        semanticLabel: 'Imagen contextual de entrenamiento de empuje',
        isVerifiedMachinePhoto: false,
      );
    }
    if (_contains(value, const [
      'hombro',
      'bíceps',
      'biceps',
      'brazo',
      'core',
      'abdominal',
      'plancha',
    ])) {
      return const ExerciseVisual(
        asset: 'assets/images/workout-upper.webp',
        semanticLabel: 'Imagen contextual de entrenamiento de tren superior',
        isVerifiedMachinePhoto: false,
      );
    }
    return const ExerciseVisual(
      asset: 'assets/images/gym-background.webp',
      semanticLabel: 'Imagen contextual de entrenamiento',
      isVerifiedMachinePhoto: false,
    );
  }

  static bool _contains(String value, List<String> terms) =>
      terms.any(value.contains);
}

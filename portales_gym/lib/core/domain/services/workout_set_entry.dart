import '../../errors/failure.dart';
import '../../errors/result.dart';
import '../../models/training.dart';
import 'progressive_overload_service.dart';

/// The two recording screens share validation and the persisted set format.
class WorkoutSetEntry {
  const WorkoutSetEntry._(this.weight, this.reps, this.effort);
  final double weight;
  final int reps;
  final String effort;

  static Result<WorkoutSetEntry> parse({
    required String weightText,
    required String repsText,
    required String effort,
  }) {
    final weight = double.tryParse(weightText.trim().replaceAll(',', '.'));
    final reps = int.tryParse(repsText.trim());
    if (weight == null ||
        !weight.isFinite ||
        weight < 0 ||
        weight > 1000 ||
        reps == null ||
        reps < 1 ||
        reps > 100) {
      return const Fallo(
        DatosInvalidos('Revisa el peso (0–1000 kg) y repeticiones (1–100).'),
      );
    }
    if (!ProgressiveOverloadService.effortOptions.contains(effort)) {
      return const Fallo(DatosInvalidos('Selecciona el esfuerzo de la serie.'));
    }
    return Exito(WorkoutSetEntry._(weight, reps, effort));
  }

  /// Corrige peso, repeticiones y esfuerzo de una serie de una sesión abierta.
  Result<WorkoutLog> replace({
    required WorkoutLog workout,
    required String setId,
  }) {
    if (workout.finishedAt != null) {
      return const Fallo(DatosInvalidos('Esta sesión ya terminó.'));
    }
    return Exito(
      workout.replaceSet(setId, {
        'weight_kg': weight,
        'reps': reps,
        'rpe': effort,
      }),
    );
  }

  Result<WorkoutLog> append({
    required WorkoutLog workout,
    required String exerciseId,
    required String setId,
    required DateTime at,
    bool isWorkSet = true,
  }) {
    if (workout.finishedAt != null) {
      return const Fallo(DatosInvalidos('Esta sesión ya terminó.'));
    }
    final number =
        workout.sets.where((s) => s['exercise_id'] == exerciseId).length + 1;
    if (number > 100 || workout.sets.length >= 200) {
      return const Fallo(
        DatosInvalidos(
          'Alcanzaste el máximo de series de esta sesión o ejercicio.',
        ),
      );
    }
    return Exito(
      workout.add({
        'id': setId,
        'exercise_id': exerciseId,
        'set_number': number,
        'weight_kg': weight,
        'reps': reps,
        'rpe': effort,
        // Warm-up and approach sets are deliberately persisted separately so
        // they never become workload, records, or progression evidence.
        'set_kind': isWorkSet ? 'work' : 'warmup',
        'done_at': at.toUtc().toIso8601String(),
      }),
    );
  }
}

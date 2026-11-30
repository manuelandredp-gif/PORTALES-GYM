import '../../models/training.dart';

/// Peso sugerido para la próxima sesión; [lower] indica una descarga.
typedef WeightSuggestion = ({double kg, bool lower});

abstract final class ProgressiveOverloadService {
  static const effortOptions = {'Fácil', 'Justo', 'Al límite'};

  /// Salto mínimo por tipo de equipo cuando el ejercicio no trae uno propio.
  /// Con peso corporal no hay sugerencia de peso.
  static double? defaultIncrementKg(String equipment) => switch (equipment) {
    'mancuerna' => 2,
    'barra' || 'cable' => 2.5,
    'maquina' => 5,
    _ => null,
  };

  /// Progresión lineal con descarga:
  /// - sube un salto si se completaron todas las series y repeticiones con el
  ///   mismo peso y ninguna fue "Al límite";
  /// - baja ~10 % si faltaron repeticiones con ese peso dos sesiones seguidas;
  /// - si no, mantiene (null).
  static WeightSuggestion? next({
    required TrainingItem item,
    required WorkoutLog current,
    required List<Map<String, dynamic>> history,
  }) {
    final step = item.weightIncrementKg ?? defaultIncrementKg(item.equipment);
    if (step == null ||
        !step.isFinite ||
        step < .001 ||
        current.finishedAt == null ||
        item.sets < 1 ||
        item.reps < 1) {
      return null;
    }
    final sets = _workSets(item, current.sets);
    final kg = _sameWeight(sets);
    // Un salto mayor al 25 % del peso (p. ej. 2 kg sobre 4 kg) no se sugiere.
    if (kg == null || kg <= 0 || step > kg * .25 || kg + step > 1000) {
      return null;
    }
    if (_completed(item, sets) && sets.every((s) => s['rpe'] != 'Al límite')) {
      return (kg: _round(kg + step), lower: false);
    }
    final previous = _previousSets(item, current, history);
    if (_missedReps(item, sets) &&
        previous != null &&
        _sameWeight(previous) == kg &&
        _missedReps(item, previous)) {
      // Baja al múltiplo del salto más cercano por debajo del 90 %.
      final lowered = ((kg * .9) / step).floor() * step;
      return lowered > 0 && lowered < kg
          ? (kg: _round(lowered), lower: true)
          : null;
    }
    return null;
  }

  /// Compatibilidad: solo el peso cuando la sugerencia es subir.
  static double? nextWeight({
    required TrainingItem item,
    required WorkoutLog current,
    required List<Map<String, dynamic>> history,
  }) {
    final suggestion = next(item: item, current: current, history: history);
    return suggestion == null || suggestion.lower ? null : suggestion.kg;
  }

  static double _round(double kg) => double.parse(kg.toStringAsFixed(3));

  static List<Map<String, Object?>> _workSets(
    TrainingItem item,
    Iterable<Map<String, Object?>> sets,
  ) => sets
      .where(
        (s) => s['exercise_id'] == item.exerciseId && s['set_kind'] != 'warmup',
      )
      .toList();

  static double? _sameWeight(List<Map<String, Object?>> sets) {
    final weights = sets
        .map((s) => s['weight_kg'])
        .map((w) => w is num ? w.toDouble() : null)
        .toSet();
    final kg = weights.length == 1 ? weights.first : null;
    return kg != null && kg.isFinite ? kg : null;
  }

  static bool _completed(TrainingItem item, List<Map<String, Object?>> sets) =>
      sets.length >= item.sets &&
      sets.every((s) => s['reps'] is int && (s['reps'] as int) >= item.reps);

  static bool _missedReps(TrainingItem item, List<Map<String, Object?>> sets) =>
      sets.isNotEmpty &&
      sets.any((s) => s['reps'] is int && (s['reps'] as int) < item.reps);

  /// Series de trabajo de la última sesión terminada antes de esta.
  static List<Map<String, Object?>>? _previousSets(
    TrainingItem item,
    WorkoutLog current,
    List<Map<String, dynamic>> history,
  ) {
    DateTime? latestAt;
    List<Map<String, Object?>>? latestSets;
    for (final row in history) {
      final started = DateTime.tryParse('${row['started_at']}');
      final finished = DateTime.tryParse('${row['finished_at']}');
      final rawSets = row['sets'];
      if (row['id'] == current.id ||
          started == null ||
          finished == null ||
          !started.isBefore(current.startedAt) ||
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
    return latestSets;
  }

  /// Última serie de trabajo registrada de un ejercicio (esta sesión primero,
  /// luego el historial): sirve para precargar el peso en vez de "0".
  static ({double kg, int reps})? lastSet(
    String exerciseId,
    List<Map<String, Object?>> currentSets,
    List<Map<String, dynamic>> history,
  ) {
    ({double kg, int reps})? from(Iterable<Map<String, Object?>> sets) {
      for (final s in sets.toList().reversed) {
        final kg = s['weight_kg'], reps = s['reps'];
        if (s['exercise_id'] == exerciseId &&
            s['set_kind'] != 'warmup' &&
            kg is num &&
            reps is int) {
          return (kg: kg.toDouble(), reps: reps);
        }
      }
      return null;
    }

    final here = from(currentSets);
    if (here != null) return here;
    final sessions = [...history]
      ..sort((a, b) => '${b['started_at']}'.compareTo('${a['started_at']}'));
    for (final row in sessions) {
      final sets = row['sets'];
      if (sets is! List) continue;
      final found = from(sets.whereType<Map<String, Object?>>());
      if (found != null) return found;
    }
    return null;
  }
}

import '../../models/training.dart';

/// Segundos aproximados de trabajo por serie (ejecución, sin el descanso).
const secondsPerSet = 40;

/// Minutos aproximados de una sesión: series × (trabajo + descanso), redondeado
/// a 5 min hacia arriba. `null` si el día no tiene series.
int? estimatedSessionMinutes(TrainingDay day) {
  final seconds = day.items.fold<int>(
    0,
    (total, item) => total + item.sets * (secondsPerSet + item.restSeconds),
  );
  if (seconds <= 0) return null;
  return ((seconds / 60) / 5).ceil() * 5;
}

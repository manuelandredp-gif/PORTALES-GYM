/// Deterministic, non-clinical summary of sessions the member actually logged.
/// Warm-up sets are retained in history but excluded from workload calculations.
class CompletedTrainingSet {
  const CompletedTrainingSet({
    required this.exerciseId,
    required this.exerciseName,
    required this.reps,
    required this.weightKg,
    this.effort,
    this.kind = TrainingSetKind.work,
  });

  final String exerciseId;
  final String exerciseName;
  final int reps;
  final double weightKg;
  final String? effort;
  final TrainingSetKind kind;

  double get volumeKg => kind == TrainingSetKind.work ? reps * weightKg : 0;
}

enum TrainingSetKind { work, warmup }

class CompletedTrainingSession {
  const CompletedTrainingSession({
    required this.id,
    required this.startedAt,
    required this.finishedAt,
    this.notes = '',
    this.adjustmentReason = '',
    this.sets = const [],
  });

  final String id;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final String notes;
  final String adjustmentReason;
  final List<CompletedTrainingSet> sets;

  bool get completed => finishedAt != null;
}

class TrainingPeriodMetrics {
  const TrainingPeriodMetrics({
    required this.start,
    required this.end,
    required this.completedSessions,
    required this.trainingDays,
    required this.workSets,
    required this.volumeKg,
    required this.volumeByExercise,
  });

  final DateTime start;
  final DateTime end;
  final int completedSessions;
  final int trainingDays;
  final int workSets;
  final double volumeKg;
  final Map<String, double> volumeByExercise;

  bool get hasEnoughData => completedSessions > 0 && workSets > 0;
}

class TrainingPeriodComparison {
  const TrainingPeriodComparison({
    required this.current,
    required this.previous,
    required this.isComparable,
  });

  final TrainingPeriodMetrics current;
  final TrainingPeriodMetrics previous;
  final bool isComparable;

  /// A descriptive change, never a recommendation or result claim.
  double? get volumeChangePercent {
    if (!isComparable || previous.volumeKg <= 0) return null;
    return ((current.volumeKg - previous.volumeKg) / previous.volumeKg) * 100;
  }
}

class TrainingHistoryReport {
  const TrainingHistoryReport._();

  static TrainingPeriodMetrics summarize(
    Iterable<CompletedTrainingSession> sessions, {
    required DateTime start,
    required DateTime end,
  }) {
    final from = _day(start), to = _day(end);
    if (to.isBefore(from)) {
      throw ArgumentError.value(
        end,
        'end',
        'Debe ser igual o posterior al inicio.',
      );
    }
    final accepted = sessions.where(
      (session) =>
          session.completed &&
          !_day(session.startedAt).isBefore(from) &&
          !_day(session.startedAt).isAfter(to),
    );
    var count = 0;
    var workSets = 0;
    var volume = 0.0;
    final days = <DateTime>{};
    final byExercise = <String, double>{};
    for (final session in accepted) {
      count++;
      days.add(_day(session.startedAt));
      for (final set in session.sets.where(
        (set) => set.kind == TrainingSetKind.work,
      )) {
        workSets++;
        volume += set.volumeKg;
        byExercise.update(
          set.exerciseName,
          (current) => current + set.volumeKg,
          ifAbsent: () => set.volumeKg,
        );
      }
    }
    return TrainingPeriodMetrics(
      start: from,
      end: to,
      completedSessions: count,
      trainingDays: days.length,
      workSets: workSets,
      volumeKg: volume,
      volumeByExercise: Map.unmodifiable(byExercise),
    );
  }

  static TrainingPeriodComparison compareEquivalentPeriods(
    Iterable<CompletedTrainingSession> sessions, {
    required DateTime currentStart,
    required DateTime currentEnd,
  }) {
    final current = summarize(sessions, start: currentStart, end: currentEnd);
    final days = current.end.difference(current.start).inDays + 1;
    final previousEnd = current.start.subtract(const Duration(days: 1));
    final previousStart = previousEnd.subtract(Duration(days: days - 1));
    final previous = summarize(
      sessions,
      start: previousStart,
      end: previousEnd,
    );
    return TrainingPeriodComparison(
      current: current,
      previous: previous,
      isComparable: current.hasEnoughData && previous.hasEnoughData,
    );
  }

  /// Exports only the member's training entries. Private progress photos and
  /// health/onboarding information cannot enter this report by construction.
  static String toCsv(Iterable<CompletedTrainingSession> sessions) {
    final buffer = StringBuffer(
      'fecha_inicio,fecha_fin,ejercicio,tipo_serie,peso_kg,repeticiones,esfuerzo,notas,motivo_ajuste\n',
    );
    for (final session in sessions.where((session) => session.completed)) {
      for (final set in session.sets) {
        buffer.writeln(
          [
            session.startedAt.toUtc().toIso8601String(),
            session.finishedAt!.toUtc().toIso8601String(),
            set.exerciseName,
            set.kind == TrainingSetKind.work ? 'trabajo' : 'aproximación',
            set.weightKg.toStringAsFixed(2),
            set.reps,
            set.effort ?? '',
            session.notes,
            session.adjustmentReason,
          ].map(_csv).join(','),
        );
      }
    }
    return buffer.toString();
  }

  static String _csv(Object value) =>
      '"${value.toString().replaceAll('"', '""')}"';

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

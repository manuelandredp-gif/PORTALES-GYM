import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/services/training_history_report.dart';

void main() {
  CompletedTrainingSession session({
    required DateTime day,
    bool completed = true,
    List<CompletedTrainingSet> sets = const [],
  }) => CompletedTrainingSession(
    id: day.toIso8601String(),
    startedAt: day,
    finishedAt: completed ? day.add(const Duration(hours: 1)) : null,
    notes: 'Sin molestias',
    adjustmentReason: 'Técnica primero',
    sets: sets,
  );

  const press = CompletedTrainingSet(
    exerciseId: 'press',
    exerciseName: 'Press',
    reps: 10,
    weightKg: 20,
  );

  test('counts only completed work sets, never warm-ups', () {
    final summary = TrainingHistoryReport.summarize(
      [
        session(
          day: DateTime(2026, 11, 10),
          sets: [
            press,
            const CompletedTrainingSet(
              exerciseId: 'press',
              exerciseName: 'Press',
              reps: 10,
              weightKg: 10,
              kind: TrainingSetKind.warmup,
            ),
          ],
        ),
        session(day: DateTime(2026, 11, 11), completed: false, sets: [press]),
      ],
      start: DateTime(2026, 11, 1),
      end: DateTime(2026, 11, 30),
    );

    expect(summary.completedSessions, 1);
    expect(summary.trainingDays, 1);
    expect(summary.workSets, 1);
    expect(summary.volumeKg, 200);
    expect(summary.volumeByExercise, {'Press': 200});
  });

  test('compares only equivalent periods and requires usable data', () {
    final sessions = [
      session(day: DateTime(2026, 11, 1), sets: [press]),
      session(day: DateTime(2026, 11, 8), sets: [press, press]),
    ];
    final comparison = TrainingHistoryReport.compareEquivalentPeriods(
      sessions,
      currentStart: DateTime(2026, 11, 8),
      currentEnd: DateTime(2026, 11, 14),
    );
    expect(comparison.isComparable, isTrue);
    expect(comparison.volumeChangePercent, 100);
  });

  test('CSV is escaped and contains no private-photo field', () {
    final csv = TrainingHistoryReport.toCsv([
      CompletedTrainingSession(
        id: 'one',
        startedAt: DateTime.utc(2026, 11, 18, 10),
        finishedAt: DateTime.utc(2026, 11, 18, 11),
        notes: 'Nota, con coma',
        sets: [press],
      ),
    ]);
    expect(csv, contains('"Nota, con coma"'));
    expect(csv, isNot(contains('foto')));
  });
}

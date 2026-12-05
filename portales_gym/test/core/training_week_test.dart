import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/services/training_schedule.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/training_week.dart';
import 'package:portales_gym/core/models/weight_trend.dart';

TrainingRoutine routineOf(int count) => TrainingRoutine(
  id: 'r',
  title: 'Plan',
  source: 'plantilla',
  days: [
    for (var i = 1; i <= count; i++)
      TrainingDay(id: 'day-$i', name: 'Entreno $i', index: i, items: const []),
  ],
);
void main() {
  test('every frequency preserves all actual days and adds recovery slots', () {
    for (var n = 0; n <= 7; n++) {
      final routine = routineOf(n), week = TrainingWeek(routine, null);
      expect(week.slots.length, 7);
      expect(week.slots.where((s) => !s.recovery).length, n);
      expect(
        week.slots.where((s) => !s.recovery).map((s) => s.day),
        orderedEquals(routine.days),
      );
      expect(
        TrainingWeek(routine, null).slots.length,
        7,
      ); // fallback must remain reusable/immutable.
    }
    expect(
      TrainingWeek(
        routineOf(5),
        null,
      ).slots.where((s) => !s.recovery).map((s) => s.weekday),
      [1, 2, 3, 5, 6],
    );
  });
  test('respects chosen days and sorts actual days without mutating them', () {
    final r = routineOf(3),
        reverse = TrainingRoutine(
          id: 'r',
          title: 'Plan',
          source: 'coach',
          days: r.days.reversed.toList(),
        );
    final week = TrainingWeek(
      reverse,
      OnboardingDraft(
        answers: {
          'training_schedule': {'6': 'manana', '2': 'tarde', '4': 'noche'},
        },
      ),
    );
    expect(week.suggested, isFalse);
    expect(week.slots.where((s) => !s.recovery).map((s) => s.weekday), [
      2,
      4,
      6,
    ]);
    expect(week.slots.where((s) => !s.recovery).map((s) => s.day!.id), [
      'day-1',
      'day-2',
      'day-3',
    ]);
    expect(reverse.days.first.id, 'day-3');
  });
  test('malformed/mismatched schedules use a clearly suggested fallback', () {
    for (final raw in [
      {'8': 'noche'},
      {'1': 'manana'},
      {'one': 'tarde'},
      ['1', '2'],
    ]) {
      expect(
        TrainingWeek(
          routineOf(2),
          OnboardingDraft(answers: {'training_schedule': raw}),
        ).suggested,
        isTrue,
      );
    }
    expect(TrainingWeek(routineOf(9), null).additionalDays.map((d) => d.id), [
      'day-8',
      'day-9',
    ]);
  });

  test('una sesión reprogramada ocupa la nueva fecha civil del gimnasio', () {
    final week = TrainingWeek(
      routineOf(2),
      null,
      date: DateTime.utc(2026, 12, 1, 20),
      calendar: [
        PlannedTrainingSession(
          id: 'moved',
          dayId: 'day-1',
          originalDate: DateTime(2026, 11, 30),
          date: DateTime(2026, 12, 2),
          state: PlannedSessionState.rescheduled,
        ),
        PlannedTrainingSession(
          id: 'skipped',
          dayId: 'day-2',
          date: DateTime(2026, 12, 4),
          state: PlannedSessionState.skipped,
        ),
      ],
    );
    expect(week.dated, isTrue);
    expect(week.slots[0].day, isNull);
    expect(week.slots[2].day?.id, 'day-1');
    expect(week.slots[4].day, isNull);
    expect(week.upcoming?.day?.id, 'day-1');
  });
  test(
    'weight goal measures change against actual baseline for loss and gain',
    () {
      WeightTrend trend(double first, double last) => WeightTrend.fromRows([
        {'measured_on': '2026-11-10', 'weight_kg': last},
        {'measured_on': '2026-10-01', 'weight_kg': first},
      ]);
      expect(trend(125, 120).progressTo(95), closeTo(1 / 6, .0001));
      expect(trend(70, 75).progressTo(80), .5);
      expect(trend(70, 65).progressTo(80), 0);
      expect(trend(70, 85).progressTo(80), 1);
      expect(trend(70, 70).progressTo(70), 1);
      expect(trend(70, 71).progressTo(70), 0);
      expect(trend(70, 71).progressTo(null), isNull);
      expect(WeightTrend.fromRows([]).current, isNull);
      expect(WeightTrend.fromRows([]).progressTo(80), isNull);
      expect(
        () => WeightTrend.fromRows([
          {'measured_on': 'bad', 'weight_kg': double.nan},
        ]),
        throwsFormatException,
      );
    },
  );
}

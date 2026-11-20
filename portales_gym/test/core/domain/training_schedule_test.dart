import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/services/training_schedule.dart';

void main() {
  final scheduled = PlannedTrainingSession(
    id: 'monday',
    dayId: 'push',
    date: DateTime(2026, 11, 23),
    state: PlannedSessionState.scheduled,
  );

  test(
    'planned rest preserves adherence and completed sessions cannot move',
    () {
      final schedule = TrainingSchedule([
        scheduled,
        PlannedTrainingSession(
          id: 'rest',
          dayId: 'rest',
          date: DateTime(2026, 11, 24),
          state: PlannedSessionState.plannedRest,
        ),
      ]);
      expect(schedule.adherenceEligible, 1);
      expect(schedule.adherenceCompleted, 1);
      expect(
        schedule.canReschedule(
          target: PlannedTrainingSession(
            id: 'done',
            dayId: 'push',
            date: DateTime(2026, 11, 23),
            state: PlannedSessionState.completed,
          ),
          nextDate: DateTime(2026, 11, 28),
          conflictingRecoveryDates: const [],
        ),
        isFalse,
      );
    },
  );

  test('reschedule rejects consecutive conflicting recovery loads', () {
    withClock(Clock.fixed(DateTime(2026, 11, 20)), () {
      const schedule = TrainingSchedule([]);
      expect(
        schedule.canReschedule(
          target: scheduled,
          nextDate: DateTime(2026, 11, 24),
          conflictingRecoveryDates: [DateTime(2026, 11, 23)],
        ),
        isFalse,
      );
      expect(
        schedule.canReschedule(
          target: scheduled,
          nextDate: DateTime(2026, 11, 26),
          conflictingRecoveryDates: [DateTime(2026, 11, 23)],
        ),
        isTrue,
      );
    });
  });
}

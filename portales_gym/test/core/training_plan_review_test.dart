import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/training_plan_review.dart';
import 'package:portales_gym/core/models/training_pattern.dart';
import 'package:portales_gym/core/models/training_week.dart';

TrainingItem item(
  String id,
  String zone, {
  String source = '',
  String pattern = '',
  int sets = 3,
  int restSeconds = 90,
}) => TrainingItem(
  id: id,
  exerciseId: id,
  name: id,
  sets: sets,
  reps: 10,
  instructions: '',
  zone: zone,
  sourceId: source,
  pattern: pattern,
  restSeconds: restSeconds,
);
TrainingDay day(String id, List<TrainingItem> items, int index) =>
    TrainingDay(id: id, name: id, index: index, items: items);
TrainingPlanReview review(
  List<TrainingDay> days, [
  Map<String, String>? schedule,
]) => TrainingPlanReview(
  TrainingRoutine(id: 'r', title: 'r', source: 'coach', days: days),
  schedule == null
      ? null
      : OnboardingDraft(answers: {'training_schedule': schedule}),
);

void main() {
  test(
    'a saved recovery day uses mobility artwork without losing its exercises',
    () {
      final recovery = day('recovery', [
        item('1', 'hombros', source: 'base-wall-slide'),
      ], 1);
      final named = TrainingDay(
        id: recovery.id,
        name: 'Movilidad y recuperación',
        index: 1,
        items: recovery.items,
      );
      final slot = TrainingWeekSlot(weekday: 7, day: named);
      expect(slot.focus, TrainingFocus.mobility);
      expect(slot.day!.items.single.exerciseId, '1');
      expect(
        slot.recovery,
        isFalse,
      ); // A light session, not an empty rest slot.
    },
  );
  test(
    'classifies direct work, conservative overlap, recovery and duration',
    () {
      final result = review(
        [
          day('a', [
            item('1', 'pecho', pattern: 'push', sets: 2),
            item('2', 'espalda', pattern: 'pull_horizontal', sets: 3),
            item('3', 'piernas', pattern: 'knee', sets: 2),
          ], 1),
          day('b', [item('4', 'piernas', pattern: 'hinge', sets: 2)], 2),
        ],
        {'1': 'manana', '2': 'tarde'},
      );

      expect(result.setsByPattern[TrainingPattern.push], 2);
      expect(result.indirectSetsByZone, {'hombros': 5, 'brazos': 5});
      expect(result.missingFoundationalPatterns, isEmpty);
      expect(result.consecutiveRecoveryLoads, {'lower'});
      expect(result.estimatedMinutesByDay['a'], 21);
      expect(result.estimatedMinutesByDay['b'], 11);
    },
  );
  test('counts a zone once per session and sums all its prescribed sets', () {
    final result = review([
      day('a', [item('1', 'pecho'), item('2', 'pecho', sets: 2)], 1),
      day('b', [item('3', 'pecho')], 2),
    ]);
    expect(result.sessionsByZone['pecho'], 2);
    expect(result.setsByZone['pecho'], 8);
    expect(result.lowFrequencyRegions, ['Espalda', 'Piernas']);
  });
  test(
    'activation and mobility cannot masquerade as back/shoulder strength',
    () {
      final result = review([
        day('a', [
          item('1', 'espalda', source: 'base-scapula'),
          item('2', 'hombros', source: 'base-wall-slide'),
          item('3', ''),
        ], 1),
      ]);
      expect(result.sessionsByZone, isEmpty);
      expect(result.unclassifiedItems, 1);
      expect(result.lowFrequencyRegions, ['Pecho', 'Espalda', 'Piernas']);
    },
  );
  test('detects Sunday–Monday overlap in the real repeating calendar', () {
    final result = review(
      [
        day('a', [item('1', 'piernas')], 1),
        day('b', [item('2', 'piernas')], 2),
      ],
      {'1': 'manana', '7': 'tarde'},
    );
    expect(result.scheduleSuggested, isFalse);
    expect(result.consecutiveZones, {'piernas'});
  });
  test('separated sessions and unscheduled slots do not create overlaps', () {
    final result = review(
      [
        day('a', [item('1', 'piernas')], 1),
        day('b', [item('2', 'piernas')], 2),
      ],
      {'2': 'manana', '5': 'tarde'},
    );
    expect(result.consecutiveZones, isEmpty);
  });
  test(
    'legacy missing metadata remains unknown, never inferred from a title',
    () {
      final result = review([
        day('Pierna', [item('1', '')], 1),
      ]);
      expect(result.unclassifiedItems, 1);
      expect(result.sessionsByZone, isEmpty);
      expect(result.scheduleSuggested, isTrue);
    },
  );
}

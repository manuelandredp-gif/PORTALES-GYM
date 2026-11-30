import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/services/nutrition_calculator.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';

void main() {
  NutritionEstimate? estimate({
    double w = 84.5,
    double h = 172,
    int age = 29,
    String sex = 'masculino',
    double activity = 1.375,
    String goal = 'grasa',
  }) => NutritionCalculator.estimate(
    weightKg: w,
    heightCm: h,
    age: age,
    sex: sex,
    activity: activity,
    goal: goal,
  );
  test('hand calculated male: no early rounding, fixed deficit', () {
    final p = estimate()!;
    expect(p.bmr, 1780);
    expect(p.expenditure, 2447.5);
    expect(p.kcal, 1947.5);
    expect(p.protein, 169);
    expect(p.fat, 63.375);
    expect(p.carbs, 175.28125);
  });
  test('hand calculated female: fixed surplus', () {
    final p = estimate(
      w: 61,
      h: 158,
      age: 34,
      sex: 'femenino',
      goal: 'musculo',
    )!;
    expect(p.bmr, 1266.5);
    expect(p.expenditure, 1741.4375);
    expect(p.kcal, 2041.4375);
    expect(p.carbs, closeTo(297.621875, 1e-9));
  });
  test('maintenance and toning use same expenditure', () {
    for (final goal in ['mantener', 'tonificar', 'salud', 'rendimiento']) {
      expect(estimate(goal: goal)!.kcal, 2447.5);
    }
  });
  test('five activity factors are exact, independent of training days', () {
    for (final factor in NutritionCalculator.activityFactors) {
      expect(estimate(activity: factor, goal: 'mantener')!.kcal, 1780 * factor);
    }
  });
  test('configured minima are visible; invalid inputs return null', () {
    final male = estimate(w: 45, h: 150, age: 70)!;
    final female = estimate(w: 45, h: 150, age: 70, sex: 'femenino')!;
    expect(male.kcal, 1800);
    expect(female.kcal, 1500);
    expect(male.floorApplied, true);
    expect(estimate(w: double.nan), isNull);
    expect(estimate(activity: 1.3), isNull);
    expect(estimate(sex: 'unknown'), isNull);
    expect(estimate(age: 17), isNull);
  });
  test('metric/imperial round trips and macro conservation, seeded inputs', () {
    final rng = Random(81);
    for (var i = 0; i < 500; i++) {
      final w = 45 + rng.nextDouble() * 70, h = 150 + rng.nextDouble() * 45;
      expect(
        NutritionCalculator.poundsToKg(NutritionCalculator.kgToPounds(w)),
        closeTo(w, 1e-9),
      );
      expect(
        NutritionCalculator.inchesToCm(NutritionCalculator.cmToInches(h)),
        closeTo(h, 1e-9),
      );
      final p = estimate(w: w, h: h, activity: 1.55)!;
      expect(
        4 * p.protein + 4 * p.carbs + 9 * p.fat,
        closeTo(p.kcal, 1e-9),
        reason: 'w=$w h=$h',
      );
    }
  });
  test('calendar requires exact count, valid weekday and each time slot', () {
    var draft = OnboardingDraft(
      answers: {'workflow_version': 2, 'days_per_week': 2},
    );
    expect(draft.validateStep(5), isNotNull);
    draft = draft.change('training_schedule', {'1': 'manana', '3': 'noche'});
    expect(draft.validateStep(5), isNull);
    expect(
      draft.change('training_schedule', {'1': 'manana'}).validateStep(5),
      isNotNull,
    );
    expect(
      draft
          .change('training_schedule', {'1': 'manana', '3': ''})
          .validateStep(5),
      isNotNull,
    );
    expect(
      draft
          .change('training_schedule', {'1': 'manana', '8': 'noche'})
          .validateStep(5),
      isNotNull,
    );
    expect(draft.change('days_per_week', 1.5).validateStep(5), isNotNull);
  });
  test('el piso no se ofrece como mantenimiento, ni exagera el superávit', () {
    for (final goal in const [
      'mantener',
      'salud',
      'tonificar',
      'rendimiento',
      'grasa',
    ]) {
      final result = estimate(
        w: 55,
        h: 155,
        age: 60,
        sex: 'femenino',
        activity: 1.2,
        goal: goal,
      )!;
      expect(result.expenditure, closeTo(1269.3, 0.0001));
      expect(result.requiresProfessional, isTrue);
    }
    expect(
      estimate(
        w: 45,
        h: 150,
        age: 65,
        sex: 'femenino',
        activity: 1.2,
        goal: 'musculo',
      )!.requiresProfessional,
      isTrue,
    );
    expect(
      estimate(
        w: 55,
        h: 155,
        age: 60,
        sex: 'femenino',
        activity: 1.2,
        goal: 'musculo',
      )!.requiresProfessional,
      isFalse,
    );
    final reducedDeficit = estimate(
      w: 70,
      h: 170,
      age: 30,
      sex: 'femenino',
      activity: 1.2,
      goal: 'grasa',
    )!;
    expect(reducedDeficit.floorApplied, isTrue);
    expect(reducedDeficit.kcal, lessThan(reducedDeficit.expenditure));
    expect(reducedDeficit.requiresProfessional, isFalse);
  });
}

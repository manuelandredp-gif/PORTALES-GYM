import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/nutrition_plan_review.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/core/models/meal_extra.dart';

void main() {
  NutritionPlan plan(double kcal, {bool extra = false}) => NutritionPlan(
    id: 'p',
    targetKcal: kcal,
    targetProtein: 20,
    targetCarbs: 20,
    targetFat: 2,
    policyId: 'test',
    policyVersion: 1,
    meals: [
      PlannedMeal(
        id: 'm',
        type: 'desayuno',
        multiplier: 2,
        recipe: Recipe.fromJson({
          'id': 'r',
          'name': 'Fixture',
          'kcal': 100,
          'protein_g': 10,
          'carbs_g': 10,
          'fat_g': 1,
        }),
        extras: extra
            ? [
                const MealExtra(
                  gramHundredths: 1000,
                  food: ExtraFood(
                    id: 'oil',
                    name: 'Aceite',
                    group: 'Aceites',
                    state: 'Listo',
                    source: 'https://test.example',
                    kcal: 883,
                    protein: 0,
                    carbs: 0,
                    fat: 99.8,
                  ),
                ),
              ]
            : [],
      ),
    ],
  );
  test(
    'comparison includes the scaled dish and personal extra ingredients',
    () {
      final result = NutritionPlanReview(plan(200, extra: true));
      expect(result.nutrients[0].planned, closeTo(288.3, 1e-9));
      expect(result.nutrients[1].planned, 20);
      expect(result.nutrients[2].planned, closeTo(11.98, 1e-9));
      expect(result.nutrients.map((row) => row.label), [
        'Energía',
        'Proteína',
        'Grasas',
      ]);
      expect(result.outsideEnergyTolerance, isTrue);
    },
  );
  test('five percent product tolerance is inclusive on both sides', () {
    expect(
      NutritionPlanReview(plan(200 / 1.05)).outsideEnergyTolerance,
      isFalse,
    );
    expect(
      NutritionPlanReview(plan(200 / .95)).outsideEnergyTolerance,
      isFalse,
    );
    expect(
      NutritionPlanReview(plan(200 / 1.051)).outsideEnergyTolerance,
      isTrue,
    );
    expect(NutritionPlanReview(plan(0)).outsideEnergyTolerance, isTrue);
  });
  test('an energy match says nothing about a protein shortfall', () {
    const kcal = NutrientComparison('Energía', 'kcal', 2000, 2000);
    const protein = NutrientComparison('Proteína', 'g', 80, 150);
    expect(kcal.differencePercent, 0);
    expect(protein.difference, -70);
    expect(protein.differencePercent, closeTo(-46.6666666667, 1e-8));
  });
  test(
    'over target remains visible instead of being clamped to a full bar',
    () {
      const extra = NutrientComparison('Energía', 'kcal', 2400, 2000);
      expect(extra.difference, 400);
      expect(extra.differencePercent, 20);
    },
  );
  test('invalid or absent targets cannot produce a misleading percentage', () {
    for (final target in [0.0, -1.0, double.nan, double.infinity]) {
      expect(
        NutrientComparison('x', 'g', 100, target).differencePercent,
        isNull,
      );
    }
    expect(
      const NutrientComparison('x', 'g', double.nan, 100).differencePercent,
      isNull,
    );
    expect(
      const NutrientComparison('x', 'g', -1, 100).differencePercent,
      isNull,
    );
  });
}

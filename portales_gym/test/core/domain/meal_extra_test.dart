import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/meal_extra.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/core/models/shopping_ingredient.dart';

const oil = ExtraFood(
  id: 'oil',
  name: 'Aceite de oliva',
  group: 'Aceites',
  state: 'Listo para consumir',
  source: 'https://test.example',
  kcal: 883,
  protein: 0,
  carbs: 0,
  fat: 99.8,
);
void main() {
  test('quantities use visible hundredths, comma input and bounded grams', () {
    expect(parseExtraGrams('13,25'), 1325);
    expect(parseExtraGrams(' 13.2 '), 1320);
    expect(parseExtraGrams('0,01'), 1);
    expect(parseExtraGrams('2000'), 200000);
    for (final value in [
      '0',
      '-1',
      '2000.01',
      '2.001',
      'NaN',
      'Infinity',
      '1e2',
      '1,2.3',
      '',
    ]) {
      expect(parseExtraGrams(value), isNull, reason: value);
    }
  });
  test('numeric rounding matches two-decimal per-ingredient calculations', () {
    const extra = MealExtra(food: oil, gramHundredths: 1325);
    expect(extra.kcal, 117.00);
    expect(extra.fat, 13.22);
    expect(const MealExtra(food: oil, gramHundredths: 1).kcal, .09);
    const half = ExtraFood(
      id: 'half',
      name: 'Fixture',
      group: 'Fixture',
      state: 'Fixture',
      source: 'https://test.example',
      kcal: .5,
      protein: .5,
      carbs: .5,
      fat: .5,
    );
    expect(const MealExtra(food: half, gramHundredths: 100).kcal, .01);
    expect(extra.toWriteJson(), {'food_id': 'oil', 'grams': 13.25});
    expect(extra.toWriteJson().containsKey('kcal'), isFalse);
    expect(
      MealExtra.fromJson({...extra.toJson(), 'kcal': 117, 'fat_g': 13.22}).kcal,
      117,
    );
    expect(
      () => MealExtra.fromJson({...extra.toJson(), 'kcal': 1}),
      throwsFormatException,
    );
    expect(
      () => MealExtra.fromJson({...extra.toJson(), 'grams': 2.001}),
      throwsFormatException,
    );
  });
  test(
    'saved additions affect only the matching date, plan, meal and recipe',
    () {
      final monday = DateTime(2026, 10, 26);
      final recipe = {
        'id': 'recipe',
        'name': 'Fixture',
        'kcal': 100,
        'protein_g': 10,
        'carbs_g': 10,
        'fat_g': 1,
      };
      final plan = NutritionPlan(
        id: 'plan',
        targetKcal: 200,
        targetProtein: 20,
        targetCarbs: 20,
        targetFat: 2,
        policyId: 'test',
        policyVersion: 1,
        meals: [],
        week: [
          {
            'weekday': 1,
            'meals': [
              {
                'id': '1:1',
                'type': 'desayuno',
                'portion_multiplier': 1,
                'recipe': recipe,
              },
            ],
          },
          {
            'weekday': 2,
            'meals': [
              {
                'id': '2:1',
                'type': 'desayuno',
                'portion_multiplier': 2,
                'recipe': recipe,
              },
            ],
          },
        ],
      );
      Map<String, dynamic> row(String date, String meal, int grams) => {
        'plan_id': 'plan',
        'date': date,
        'meal_id': meal,
        'recipe_id': 'recipe',
        'grams': grams,
        'food': oil.toJson(),
      };
      final rows = [
        row('2026-10-26', '1:1', 10),
        row('2026-10-27', '2:1', 20),
        {...row('2026-10-26', '1:1', 100), 'plan_id': 'old-plan'},
        {...row('2026-10-26', '1:1', 100), 'recipe_id': 'old-recipe'},
        row('2026-11-02', '1:1', 100),
      ];
      final daily = personalPlanForDate(plan, monday, rows);
      expect(daily.meals.single.kcal, 188.3);
      expect(
        personalPlanForDate(
          plan,
          DateTime(2026, 10, 27),
          rows,
        ).meals.single.kcal,
        376.6,
      );
      expect(
        personalPlanForDate(
          plan,
          DateTime(2026, 11, 9),
          rows,
        ).meals.single.kcal,
        100,
      );
      expect(daily.targetKcal, 200);
      expect(shoppingIngredients(daily).single.grams, 30);
      expect(plan.forDay(1).meals.single.extras, isEmpty);
      expect(
        nutritionDateKey(nutritionWeekStart(DateTime(2027, 1, 1))),
        '2026-12-28',
      );
    },
  );
}

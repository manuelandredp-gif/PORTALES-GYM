import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/core/models/recipe_filter.dart';
import 'package:portales_gym/core/models/shopping_ingredient.dart';

void main() {
  final recipe = Recipe(
    id: 'r',
    name: 'Pollo',
    kcal: 500,
    protein: 35,
    carbs: 50,
    fat: 15,
    minutes: 20,
    instructions: ['Preparar'],
    mealTypes: ['almuerzo'],
    tags: ['sin_gluten'],
    ingredients: [
      const RecipeIngredient(
        foodId: 'f',
        name: 'Pollo',
        grams: 100,
        source: 'INS',
        state: 'Crudo',
        kcal: 150,
      ),
    ],
  );
  test('recipe filters compose and favorites restrict results', () {
    expect(
      const RecipeFilter(
        search: 'pol',
        maxMinutes: 25,
        minKcal: 400,
        maxKcal: 600,
        category: 'almuerzo',
        tag: 'sin_gluten',
        favoritesOnly: true,
      ).matches(recipe, {'r'}),
      true,
    );
    expect(const RecipeFilter(maxMinutes: 10).matches(recipe, {}), false);
    expect(const RecipeFilter(minKcal: 600).matches(recipe, {}), false);
    expect(const RecipeFilter(favoritesOnly: true).matches(recipe, {}), false);
  });
  test(
    'recovery follows the selected training slot and preserves all meals',
    () {
      final meals = [
        for (final type in ['desayuno', 'almuerzo', 'snack', 'cena'])
          PlannedMeal(id: type, type: type, recipe: recipe, multiplier: 1),
      ];
      expect(orderMealsForSlot(meals, 'manana').map((m) => m.type), [
        'desayuno',
        'snack',
        'almuerzo',
        'cena',
      ]);
      expect(orderMealsForSlot(meals, 'noche').map((m) => m.type), [
        'desayuno',
        'almuerzo',
        'cena',
        'snack',
      ]);
      expect(meals.map((m) => m.type), [
        'desayuno',
        'almuerzo',
        'snack',
        'cena',
      ]);
    },
  );
  test(
    'shopping sums scaled portions and excludes declared pantry ingredients',
    () {
      NutritionPlan plan(List<String> pantry) => NutritionPlan(
        id: 'p',
        targetKcal: 1500,
        targetProtein: 100,
        targetCarbs: 200,
        targetFat: 40,
        policyId: 'test',
        policyVersion: 1,
        pantryFoodIds: pantry,
        meals: [
          PlannedMeal(
            id: 'm1',
            type: 'almuerzo',
            recipe: recipe,
            multiplier: 2,
          ),
          PlannedMeal(id: 'm2', type: 'cena', recipe: recipe, multiplier: .5),
        ],
      );
      expect(shoppingIngredients(plan([])).single.grams, 250);
      expect(shoppingIngredients(plan(['f'])), isEmpty);
    },
  );
}

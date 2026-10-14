import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/nutrition.dart';

void main() {
  Recipe recipe(List<RecipeIngredient> ingredients) => Recipe(
    id: 'r',
    name: 'Receta',
    kcal: 999,
    protein: 0,
    carbs: 0,
    fat: 0,
    minutes: 10,
    instructions: ['Preparar'],
    mealTypes: ['almuerzo'],
    ingredients: ingredients,
  );
  test('el total suma los gramos y las kcal visibles, sin cifras ocultas', () {
    final rows = [
      const RecipeIngredient(
        name: 'Pollo',
        grams: 150,
        kcal: 178.5,
        source: 'INS',
        state: 'Crudo',
      ),
      const RecipeIngredient(
        name: 'Aceite',
        grams: 7,
        kcal: 61.81,
        source: 'INS',
        state: 'Listo',
      ),
    ];
    final r = recipe(rows);
    final rng = Random(250);
    for (var n = 0; n < 1000; n++) {
      final multiplier = .5 + rng.nextDouble() * 2;
      var expectedCents = 0;
      for (var i = 0; i < rows.length; i++) {
        final ingredient = rows[i];
        final shownGrams = double.parse(
          (ingredient.grams * multiplier).toStringAsFixed(2),
        );
        // Oráculo racional con hechos 119/883 kcal por 100 g, independiente
        // de reconstruir la densidad a partir del aporte de la API.
        final quantity = BigInt.from((shownGrams * 100).round());
        final basis = BigInt.from(i == 0 ? 119 : 883);
        final shownEnergy =
            ((quantity * basis + BigInt.from(50)) ~/ BigInt.from(100)).toInt() /
            100;
        expect(ingredient.portionGrams(multiplier), shownGrams);
        expect(ingredient.portionKcal(multiplier), shownEnergy);
        expectedCents += (shownEnergy * 100).round();
      }
      expect(r.kcalForPortion(multiplier), expectedCents / 100);
      expect(
        PlannedMeal(
          id: 'm',
          type: 'almuerzo',
          recipe: r,
          multiplier: multiplier,
        ).kcal,
        expectedCents / 100,
      );
    }
    expect(r.kcalForPortion(1), 240.31);
    // Casos calculados a mano: las cantidades visibles cambian al redondear.
    expect(rows[0].portionGrams(1.333333), 200);
    expect(rows[1].portionGrams(1.333333), 9.33);
    expect(r.kcalForPortion(1.333333), 320.38);
    expect(r.kcalForPortion(1.125), 270.39);
    expect(rows[0].portionKcal(80.5 / 150), 95.80);
  });
  test('un resumen sin ingredientes conserva las calorías recibidas', () {
    expect(recipe([]).kcalForPortion(1.5), 1498.5);
  });
}

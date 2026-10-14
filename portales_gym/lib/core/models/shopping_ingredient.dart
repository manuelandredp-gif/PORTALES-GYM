import 'nutrition.dart';

class ShoppingIngredient {
  const ShoppingIngredient(this.name, this.state, this.grams);
  final String name, state;
  final double grams;
}

List<ShoppingIngredient> shoppingIngredients(NutritionPlan plan) {
  final quantities = <String, ShoppingIngredient>{};
  for (final meal in plan.allMeals) {
    for (final ingredient in meal.recipe.ingredients) {
      if (ingredient.foodId != null &&
          plan.pantryFoodIds.contains(ingredient.foodId)) {
        continue;
      }
      final key = '${ingredient.foodId ?? ingredient.name}:${ingredient.state}';
      final grams =
          (quantities[key]?.grams ?? 0) +
          ingredient.portionGrams(meal.multiplier);
      quantities[key] = ShoppingIngredient(
        ingredient.name,
        ingredient.state,
        grams,
      );
    }
  }
  return quantities.values.toList()..sort((a, b) => a.name.compareTo(b.name));
}

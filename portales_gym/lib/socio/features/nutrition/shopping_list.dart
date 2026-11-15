import '../../../core/models/shopping_ingredient.dart';

import 'package:flutter/material.dart';

import '../../../core/models/nutrition.dart';
import 'food_art.dart';

class ShoppingList extends StatelessWidget {
  const ShoppingList({super.key, required this.plan});
  final NutritionPlan plan;
  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text(
      plan.week.isEmpty ? 'Ingredientes del día' : 'Lista de compras semanal',
    ),
    subtitle: const Text(
      'Cantidades de preparación; revisa las existencias reales',
    ),
    children: [_ShoppingItems(plan: plan)],
  );
}

/// ExpansionTile mounts this subtree only when its contents are opened.
class _ShoppingItems extends StatelessWidget {
  const _ShoppingItems({required this.plan});
  final NutritionPlan plan;
  @override
  Widget build(BuildContext context) {
    final ingredients = shoppingIngredients(plan);
    return Column(
      children: [
        if (ingredients.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Marcaste disponibles todos los ingredientes. Comprueba que tengas cantidad suficiente.',
            ),
          ),
        for (final ingredient in ingredients)
          ListTile(
            leading: FoodArt(tile: ingredientArt(ingredient.name), size: 40),
            title: Text(ingredient.name),
            subtitle: Text(
              '${ingredient.grams.toStringAsFixed(2)} g · ${ingredient.state}',
            ),
          ),
      ],
    );
  }
}

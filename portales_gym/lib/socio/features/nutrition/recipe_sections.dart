import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'food_art.dart';
import 'nutrition_design.dart';
import 'recipe_ingredient_row.dart';
import 'recipe_presentation.dart';

class RecipeIngredientsAndGoals extends StatelessWidget {
  const RecipeIngredientsAndGoals({super.key, required this.data});
  final RecipePresentation data;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final ingredients = _IngredientsPanel(data: data);
      final goals = _GoalsPanel(data: data);
      if (constraints.maxWidth >= 600 &&
          MediaQuery.textScalerOf(context).scale(16) <= 24) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: ingredients),
            const SizedBox(width: 16),
            Expanded(flex: 2, child: goals),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [ingredients, const SizedBox(height: 16), goals],
      );
    },
  );
}

class _IngredientsPanel extends StatelessWidget {
  const _IngredientsPanel({required this.data});
  final RecipePresentation data;
  @override
  Widget build(BuildContext context) => NutritionPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NutritionSectionTitle(
          title: 'Ingredientes',
          icon: Icons.shopping_basket_outlined,
          trailing: Text(
            '${data.portion} porc.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (data.recipe.ingredients.isEmpty)
          const Text('Ingredientes detallados pendientes.'),
        for (final ingredient in data.recipe.ingredients) ...[
          const Divider(height: 1),
          RecipeIngredientRow(
            ingredient: ingredient,
            multiplier: data.multiplier,
          ),
        ],
        if (data.hasExtras) ...[
          const Divider(),
          Text(
            'Tus ingredientes extra',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final extra in data.meal!.extras)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  FoodArt(tile: ingredientArt(extra.food.name), size: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${extra.food.name}\n${extra.grams.toStringAsFixed(2)} g · ${extra.kcal.toStringAsFixed(2)} kcal\n${extra.food.state}',
                    ),
                  ),
                ],
              ),
            ),
        ],
        const Divider(),
        Text(
          'Receta base en esta porción: ${data.recipe.kcalForPortion(data.multiplier).toStringAsFixed(2)} kcal',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 6),
        const Text(
          'Suma de los ingredientes mostrados · Fuente: tablas INS',
          style: TextStyle(fontSize: 11),
        ),
        const SizedBox(height: 6),
        const Text(
          'Imágenes ilustrativas por grupo de alimento. Respeta el estado de pesado indicado.',
          style: TextStyle(fontSize: 11),
        ),
      ],
    ),
  );
}

class _GoalsPanel extends StatelessWidget {
  const _GoalsPanel({required this.data});
  final RecipePresentation data;
  @override
  Widget build(BuildContext context) => NutritionPanel(
    child: Stack(
      children: [
        Positioned.fill(
          child: Opacity(
            opacity: .12,
            child: Image.asset(
              GymImages.background,
              fit: BoxFit.cover,
              cacheWidth: 360,
              excludeFromSemantics: true,
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const NutritionSectionTitle(
              title: 'Metas de la receta',
              icon: Icons.track_changes,
            ),
            for (final goal in data.goals)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: Theme.of(context).colorScheme.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(goal)),
                  ],
                ),
              ),
            Text(
              data.goals.isEmpty
                  ? 'Consulta la selección de tu plan personalizado.'
                  : 'La porción y el conjunto de tu plan determinan cómo encaja en tu objetivo.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ],
    ),
  );
}

import 'package:flutter/material.dart';

import '../../../core/models/nutrition.dart';
import 'food_art.dart';

class RecipeIngredientRow extends StatelessWidget {
  const RecipeIngredientRow({
    super.key,
    required this.ingredient,
    required this.multiplier,
  });
  final RecipeIngredient ingredient;
  final double multiplier;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      showDragHandle: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FoodArt(tile: ingredientArt(ingredient.name), size: 92),
            Text(
              ingredient.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              '${ingredient.portionGrams(multiplier).toStringAsFixed(2)} g · ${ingredient.portionKcal(multiplier).toStringAsFixed(2)} kcal',
            ),
            Text(
              'Base INS: ${ingredient.kcalPer100Grams.toStringAsFixed(2)} kcal por 100 g',
            ),
            if (ingredient.state.isNotEmpty) Text(ingredient.state),
            if (ingredient.source.isNotEmpty) ...[
              const SizedBox(height: 12),
              SelectableText(ingredient.source),
            ],
          ],
        ),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FoodArt(tile: ingredientArt(ingredient.name), size: 48),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ingredient.name,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontSize: 14),
                ),
                Text(
                  '${ingredient.portionGrams(multiplier).toStringAsFixed(2)} g · '
                  '${ingredient.portionKcal(multiplier).toStringAsFixed(2)} kcal',
                ),
                if (ingredient.state.isNotEmpty)
                  Text(
                    ingredient.state,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

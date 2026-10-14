import 'package:flutter/material.dart';

import '../../../core/models/nutrition.dart';

class RecipeIngredientRow extends StatelessWidget {
  const RecipeIngredientRow({
    super.key,
    required this.ingredient,
    required this.multiplier,
  });
  final RecipeIngredient ingredient;
  final double multiplier;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(ingredient.name, style: Theme.of(context).textTheme.titleSmall),
        Text(
          '${ingredient.portionGrams(multiplier).toStringAsFixed(2)} g · '
          '${ingredient.portionKcal(multiplier).toStringAsFixed(2)} kcal',
        ),
        Text(
          'Base INS: ${ingredient.kcalPer100Grams.toStringAsFixed(2)} kcal por 100 g',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (ingredient.state.isNotEmpty)
          Text(ingredient.state, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

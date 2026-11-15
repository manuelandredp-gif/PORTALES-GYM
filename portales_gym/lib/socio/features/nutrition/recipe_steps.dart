import 'package:flutter/material.dart';

import 'nutrition_design.dart';
import 'recipe_presentation.dart';
import 'food_art.dart';
import 'recipe_photo.dart';

class RecipeSteps extends StatelessWidget {
  const RecipeSteps({super.key, required this.data});
  final RecipePresentation data;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const NutritionSectionTitle(
        title: 'Cómo preparar',
        icon: Icons.soup_kitchen_outlined,
      ),
      if (data.recipe.instructions.isEmpty)
        const Text('Preparación pendiente de completar.'),
      LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(16);
          final columns = scale > 24
              ? 1
              : constraints.maxWidth >= 840
              ? 3
              : constraints.maxWidth >= 600
              ? 2
              : 1;
          final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var i = 0; i < data.recipe.instructions.length; i++)
                SizedBox(
                  width: width,
                  child: _RecipeStep(data: data, index: i),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _RecipeStep extends StatelessWidget {
  const _RecipeStep({required this.data, required this.index});
  final RecipePresentation data;
  final int index;
  @override
  Widget build(BuildContext context) => NutritionPanel(
    padding: const EdgeInsets.all(14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 82,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 4),
                child: index == data.recipe.instructions.length - 1
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          width: 78,
                          child: RecipePhoto(recipe: data.recipe, height: 68),
                        ),
                      )
                    : FoodArt(
                        tile: preparationArt(data.recipe.instructions[index]),
                        size: 72,
                      ),
              ),
              PositionedDirectional(
                top: 0,
                start: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      bottomRight: Radius.circular(12),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    child: Text(
                      '${index + 1}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            data.recipe.instructions[index],
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    ),
  );
}

import 'package:flutter/material.dart';

import '../../../core/models/nutrition.dart';
import 'nutrition_design.dart';
import 'recipe_hero.dart';
import 'recipe_photo_credits.dart';
import 'recipe_presentation.dart';
import 'recipe_sections.dart';
import 'recipe_steps.dart';
import 'recipe_notes.dart';

export 'recipe_hero.dart' show RecipeTitle;

class RecipePreparation extends StatelessWidget {
  const RecipePreparation({
    super.key,
    required this.recipe,
    this.multiplier = 1,
    this.meal,
    this.customization,
  });
  final Recipe recipe;
  final double multiplier;
  final PlannedMeal? meal;
  final Widget? customization;
  @override
  Widget build(BuildContext context) {
    final data = RecipePresentation(recipe, multiplier: multiplier, meal: meal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RecipeHero(data: data),
        RecipeNutrientRibbon(data: data),
        const SizedBox(height: 14),
        if (data.tags.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in data.tags)
                NutritionBadge(label: tag, icon: Icons.check_circle_outline),
            ],
          ),
          const SizedBox(height: 18),
        ],
        if (customization != null) ...[
          customization!,
          const SizedBox(height: 18),
        ],
        RecipeIngredientsAndGoals(data: data),
        const SizedBox(height: 24),
        RecipeSteps(data: data),
        const SizedBox(height: 24),
        RecipeNotes(data: data),
        const SizedBox(height: 10),
        RecipePhotoNotice(recipe: recipe),
      ],
    );
  }
}

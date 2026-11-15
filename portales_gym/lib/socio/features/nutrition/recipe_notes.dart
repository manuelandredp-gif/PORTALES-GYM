import 'package:flutter/material.dart';

import 'nutrition_design.dart';
import 'recipe_presentation.dart';
import 'recipe_actions.dart';

class RecipeNotes extends StatelessWidget {
  const RecipeNotes({super.key, required this.data});
  final RecipePresentation data;
  @override
  Widget build(BuildContext context) => NutritionPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Notas: Pesa según el estado indicado: crudo y cocido no son intercambiables. Las kcal son estimaciones; registra el aceite, las salsas y otros ingredientes que añadas.',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Align(
          alignment: AlignmentDirectional.centerEnd,
          child: RecipeSourceButton(),
        ),
        if (data.recipe.ingredients.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Fuentes de los ingredientes'),
            children: [
              for (final source
                  in data.recipe.ingredients
                      .map((i) => i.source)
                      .where((s) => s.isNotEmpty)
                      .toSet())
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SelectableText(
                    source,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
      ],
    ),
  );
}

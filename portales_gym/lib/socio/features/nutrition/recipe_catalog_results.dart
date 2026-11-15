import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/nutrition.dart';
import 'favorite_button.dart';
import 'recipe_photo.dart';

class RecipeCatalogResults extends StatelessWidget {
  const RecipeCatalogResults({super.key, required this.recipes});
  final List<Recipe> recipes;
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final columns =
          constraints.crossAxisExtent >= 840 &&
              MediaQuery.textScalerOf(context).scale(16) <= 24
          ? 2
          : 1;
      return SliverPadding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 24),
        sliver: SliverList.builder(
          itemCount: (recipes.length / columns).ceil() + 1,
          itemBuilder: (context, row) {
            if (row == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    recipes.length == 1
                        ? '1 receta encontrada'
                        : '${recipes.length} recetas encontradas',
                  ),
                ),
              );
            }
            final start = (row - 1) * columns;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var column = 0; column < columns; column++) ...[
                  if (column > 0) const SizedBox(width: 18),
                  Expanded(
                    child: start + column < recipes.length
                        ? _CatalogRecipe(recipe: recipes[start + column])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            );
          },
        ),
      );
    },
  );
}

class _CatalogRecipe extends StatelessWidget {
  const _CatalogRecipe({required this.recipe});
  final Recipe recipe;
  @override
  Widget build(BuildContext context) => RecipePhotoCard(
    key: ValueKey(recipe.id),
    recipe: recipe,
    trailingAction: FavoriteButton(recipeId: recipe.id),
    detail:
        '${recipe.kcalForPortion(1).toStringAsFixed(2)} kcal · ${recipe.minutes} min${recipe.vegan
            ? ' · Vegana'
            : recipe.vegetarian
            ? ' · Vegetariana'
            : ''}',
    onTap: () => context.push('/recetas/${recipe.id}'),
  );
}

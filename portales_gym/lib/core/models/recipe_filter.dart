import 'nutrition.dart';
import 'pantry.dart';

class RecipeFilter {
  const RecipeFilter({
    this.search = '',
    this.maxMinutes,
    this.minKcal = 0,
    this.maxKcal = double.infinity,
    this.category,
    this.tag,
    this.goal,
    this.favoritesOnly = false,
  });
  final String search;
  final int? maxMinutes;
  final double minKcal, maxKcal;
  final String? category, tag, goal;
  final bool favoritesOnly;
  bool matches(Recipe recipe, Set<String> favorites) => matchesNormalized(
    recipe,
    favorites,
    name: search.isEmpty ? '' : pantrySearchText(recipe.name),
    query: pantrySearchText(search),
  );
  bool matchesNormalized(
    Recipe recipe,
    Set<String> favorites, {
    required String name,
    required String query,
  }) =>
      (query.isEmpty || name.contains(query)) &&
      (maxMinutes == null || recipe.minutes <= maxMinutes!) &&
      recipe.kcal >= minKcal &&
      recipe.kcal <= maxKcal &&
      (category == null || recipe.mealTypes.contains(category)) &&
      (goal == null || recipe.recommendedGoals.contains(goal)) &&
      (!favoritesOnly || favorites.contains(recipe.id)) &&
      (tag == null ||
          recipe.tags.contains(tag) ||
          tag == 'vegetariana' && recipe.vegetarian ||
          tag == 'alta_proteina' && recipe.protein >= 20);
}

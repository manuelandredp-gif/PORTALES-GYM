import '../../models/nutrition.dart';
import '../../models/pantry.dart';
import '../../models/recipe_filter.dart';

/// Names and dish families are normalized once per immutable catalog snapshot.
class RecipeSearchIndex {
  RecipeSearchIndex(Iterable<Recipe> recipes)
    : _entries = List.unmodifiable(
        recipes.map((r) {
          final name = pantrySearchText(r.name);
          return (
            recipe: r,
            name: name,
            family: name.split(_spaces).first.replaceAll(_nonLetters, ''),
          );
        }),
      );
  static final _spaces = RegExp(r'\s+'), _nonLetters = RegExp('[^a-z]');
  final List<({Recipe recipe, String name, String family})> _entries;
  List<Recipe> search(RecipeFilter filter, Set<String> favorites) {
    final query = pantrySearchText(filter.search);
    final groups = <String, List<Recipe>>{};
    for (final row in _entries) {
      if (filter.matchesNormalized(
        row.recipe,
        favorites,
        name: row.name,
        query: query,
      )) {
        groups.putIfAbsent(row.family, () => []).add(row.recipe);
      }
    }
    final result = <Recipe>[];
    for (var round = 0; ; round++) {
      var added = false;
      for (final group in groups.values) {
        if (round < group.length) {
          result.add(group[round]);
          added = true;
        }
      }
      if (!added) break;
    }
    return result;
  }
}

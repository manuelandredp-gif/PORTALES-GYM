import '../../models/nutrition.dart';
import '../../models/pantry.dart';

/// Interleave dish types instead of presenting dozens of near-name variants.
List<Recipe> diversifyRecipes(Iterable<Recipe> recipes) {
  final groups = <String, List<Recipe>>{};
  for (final recipe in recipes) {
    final key = pantrySearchText(recipe.name)
        .split(RegExp(r'\s+'))
        .first
        .replaceAll(RegExp('[^a-z]'), '');
    groups.putIfAbsent(key, () => []).add(recipe);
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

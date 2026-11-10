import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/core/models/recipe_filter.dart';
import 'package:portales_gym/core/domain/services/recipe_discovery.dart';
import 'package:portales_gym/core/domain/services/recipe_search_index.dart';

Recipe recipe(
  String id,
  String name, {
  double kcal = 400,
  int minutes = 15,
  bool vegetarian = false,
  List<String> tags = const [],
  List<String> goals = const [],
  List<String> meals = const ['almuerzo'],
}) => Recipe(
  id: id,
  name: name,
  kcal: kcal,
  protein: 25,
  carbs: 40,
  fat: 10,
  minutes: minutes,
  vegetarian: vegetarian,
  instructions: const [],
  mealTypes: meals,
  tags: tags,
  recommendedGoals: goals,
);
void main() {
  final data = [
    recipe('1', 'Arroz con pollo', goals: ['musculo']),
    recipe('2', 'Arroz con verduras', vegetarian: true),
    recipe('3', 'Batido de plátano', kcal: 250, meals: ['desayuno']),
    recipe('4', 'Batido de fresa', minutes: 30),
    recipe('5', 'Ensalada de frejoles', tags: ['sin_gluten']),
    recipe('6', 'Ensalada de atún', kcal: 600),
  ];
  test('indexed filters keep the same recipes AND diverse ordering', () {
    final index = RecipeSearchIndex(data), favorites = {'2', '3', '5'};
    for (final query in [
      '',
      'ARROZ',
      'plátano',
      'frijoles',
      '  atún  ',
      'missing',
    ]) {
      for (final only in [false, true]) {
        for (final tag in [
          null,
          'vegetariana',
          'alta_proteina',
          'sin_gluten',
        ]) {
          final filter = RecipeFilter(
            search: query,
            favoritesOnly: only,
            tag: tag,
          );
          expect(
            index.search(filter, favorites).map((r) => r.id),
            diversifyRecipes(data.where((r) => filter.matches(r, favorites)))
                .map((r) => r.id),
          );
        }
      }
    }
    for (final filter in [
      const RecipeFilter(minKcal: 300, maxKcal: 500),
      const RecipeFilter(maxMinutes: 15),
      const RecipeFilter(goal: 'musculo'),
      const RecipeFilter(category: 'desayuno'),
    ]) {
      expect(
        index.search(filter, favorites).map((r) => r.id),
        diversifyRecipes(data.where((r) => filter.matches(r, favorites)))
            .map((r) => r.id),
      );
    }
    // Removing the first member of a family must NOT filter a pre-diversified list.
    final filter = const RecipeFilter(favoritesOnly: true);
    expect(index.search(filter, favorites).map((r) => r.id), ['2', '3', '5']);
  });
  test('snapshot is immutable and caller favorites are never modified', () {
    final source = [...data], favorites = {'2', '5'};
    final index = RecipeSearchIndex(source);
    source.clear();
    expect(index.search(const RecipeFilter(), favorites), hasLength(6));
    expect(favorites, {'2', '5'});
  });
}

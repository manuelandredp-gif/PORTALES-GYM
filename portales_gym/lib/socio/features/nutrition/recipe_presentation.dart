import '../../../core/domain/services/nutrition_calculator.dart';
import '../../../core/models/nutrition.dart';
import '../../../core/models/meal_extra.dart';

/// Presentation derived from the same portion arithmetic used by the plan.
class RecipePresentation {
  RecipePresentation(this.recipe, {double multiplier = 1, this.meal})
    : multiplier = meal?.multiplier ?? multiplier;
  final Recipe recipe;
  final double multiplier;
  final PlannedMeal? meal;
  String get energy =>
      (meal?.kcal ?? recipe.kcalForPortion(multiplier)).toStringAsFixed(2);
  String get protein =>
      (meal?.protein ?? recipe.protein * multiplier).toStringAsFixed(1);
  String get carbs =>
      (meal?.carbs ?? recipe.carbs * multiplier).toStringAsFixed(1);
  String get fat => (meal?.fat ?? recipe.fat * multiplier).toStringAsFixed(1);
  String get portion => multiplier == 1 ? '1' : multiplier.toStringAsFixed(2);
  bool get hasExtras => meal?.extras.isNotEmpty == true;
  List<String> get goals => [
    for (final goal in recipe.recommendedGoals)
      NutritionCalculator.goals[goal] ?? goal.replaceAll('_', ' '),
  ];
  List<String> get tags => {
    if (recipe.vegan) 'Vegana' else if (recipe.vegetarian) 'Vegetariana',
    for (final tag in recipe.tags)
      switch (tag) {
        'alta_proteina' => 'Alta proteína',
        'sin_gluten' => 'Sin gluten',
        'economica' => 'Económica',
        'vegetariana' => 'Vegetariana',
        'vegana' => 'Vegana',
        _ => tag.replaceAll('_', ' '),
      },
  }.toList();

  String get copyText => [
    recipe.name,
    '$energy kcal · P $protein g · C $carbs g · G $fat g',
    '${recipe.minutes} min · $portion porciones base${hasExtras ? ' + extras' : ''}',
    '',
    'Ingredientes:',
    for (final ingredient in recipe.ingredients)
      '• ${ingredient.name}: ${ingredient.portionGrams(multiplier).toStringAsFixed(2)} g (${ingredient.state})',
    for (final extra in meal?.extras ?? const <MealExtra>[])
      '• Extra: ${extra.food.name}: ${extra.grams.toStringAsFixed(2)} g (${extra.food.state})',
    '',
    'Preparación:',
    for (var i = 0; i < recipe.instructions.length; i++)
      '${i + 1}. ${recipe.instructions[i]}',
    '',
    'Las kcal son estimaciones. Respeta el estado de pesado indicado.',
    'Portales Gym · Fuente de composición: tablas INS',
  ].join('\n');
}

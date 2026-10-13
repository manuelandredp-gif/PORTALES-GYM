class RecipeIngredient {
  const RecipeIngredient({
    required this.name,
    required this.grams,
    required this.source,
    required this.state,
    required this.kcal,
  });
  final String name, source, state;
  final double grams, kcal;
  factory RecipeIngredient.fromJson(Map<String, dynamic> json) =>
      RecipeIngredient(
        name: json['name'] as String,
        grams: _number(json['grams']),
        source: json['source_url'] as String? ?? '',
        state: json['preparation_state'] as String? ?? '',
        kcal: _number(json['kcal']),
      );
}

class Recipe {
  Recipe({
    required this.id,
    required this.name,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.minutes,
    required List<String> instructions,
    required List<String> mealTypes,
    List<RecipeIngredient> ingredients = const [],
    this.vegan = false,
    this.vegetarian = false,
    this.imageUrl,
  }) : instructions = List.unmodifiable(instructions),
       mealTypes = List.unmodifiable(mealTypes),
       ingredients = List.unmodifiable(ingredients);
  final String id, name;
  final String? imageUrl;
  final double kcal, protein, carbs, fat;
  final int minutes;
  final bool vegan, vegetarian;
  final List<String> instructions, mealTypes;
  final List<RecipeIngredient> ingredients;
  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
    id: json['id'] as String,
    name: json['name'] as String,
    imageUrl: json['image_url'] as String?,
    kcal: _number(json['kcal']),
    protein: _number(json['protein_g']),
    carbs: _number(json['carbs_g']),
    fat: _number(json['fat_g']),
    minutes: (json['minutes'] as num?)?.toInt() ?? 0,
    vegan: json['vegan'] == true,
    vegetarian: json['vegetarian'] == true,
    instructions:
        (json['instructions'] as List?)?.whereType<String>().toList() ?? [],
    mealTypes:
        (json['meal_types'] as List?)?.whereType<String>().toList() ?? [],
    ingredients:
        (json['ingredients'] as List?)
            ?.map(
              (e) => RecipeIngredient.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList() ??
        [],
  );
}

class PlannedMeal {
  const PlannedMeal({
    required this.id,
    required this.type,
    required this.recipe,
    required this.multiplier,
  });
  final String id, type;
  final Recipe recipe;
  final double multiplier;
  double get kcal => recipe.kcal * multiplier;
  double get protein => recipe.protein * multiplier;
  double get carbs => recipe.carbs * multiplier;
  double get fat => recipe.fat * multiplier;
  factory PlannedMeal.fromJson(Map<String, dynamic> json) => PlannedMeal(
    id: json['id'] as String,
    type: json['type'] as String,
    multiplier: _number(json['portion_multiplier']),
    recipe: Recipe.fromJson(Map<String, dynamic>.from(json['recipe'] as Map)),
  );
}

class NutritionPlan {
  NutritionPlan({
    required this.id,
    required this.targetKcal,
    required this.targetProtein,
    required this.targetCarbs,
    required this.targetFat,
    required List<PlannedMeal> meals,
    required this.policyId,
    required this.policyVersion,
  }) : meals = List.unmodifiable(meals);
  final String id, policyId;
  final int policyVersion;
  final double targetKcal, targetProtein, targetCarbs, targetFat;
  final List<PlannedMeal> meals;
  double get actualKcal => meals.fold(0.0, (sum, meal) => sum + meal.kcal);
  double get actualProtein =>
      meals.fold(0.0, (sum, meal) => sum + meal.protein);
  double get actualCarbs => meals.fold(0.0, (sum, meal) => sum + meal.carbs);
  double get actualFat => meals.fold(0.0, (sum, meal) => sum + meal.fat);
  factory NutritionPlan.fromJson(Map<String, dynamic> json) => NutritionPlan(
    id: json['id'] as String,
    targetKcal: _number(json['kcal_target']),
    targetProtein: _number(json['protein_g']),
    targetCarbs: _number(json['carbs_g']),
    targetFat: _number(json['fat_g']),
    policyId: json['policy_id'] as String? ?? '',
    policyVersion: (json['policy_version'] as num?)?.toInt() ?? 0,
    meals:
        (json['meals'] as List?)
            ?.map(
              (e) => PlannedMeal.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList() ??
        [],
  );
}

double _number(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

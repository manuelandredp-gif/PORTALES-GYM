class RecipeIngredient {
  const RecipeIngredient({
    required this.name,
    this.foodId,
    required this.grams,
    required this.source,
    required this.state,
    required this.kcal,
  });
  final String name, source, state;
  final String? foodId;
  final double grams, kcal;

  /// La balanza y la interfaz comparten la misma precisión, sin gramos ocultos.
  double portionGrams(double multiplier) =>
      double.parse((grams * multiplier).toStringAsFixed(2));

  /// Recupera la base INS (dos decimales) del aporte y peso de la porción.
  double get kcalPer100Grams =>
      grams <= 0 ? 0 : (kcal * 10000 / grams).round() / 100;
  double portionKcal(double multiplier) {
    final basisCents = (kcalPer100Grams * 100).round();
    final gramHundredths = (portionGrams(multiplier) * 100).round();
    // Centésimas enteras: 95.795 se redondea a 95.80, no a 95.79 por IEEE.
    return ((basisCents * gramHundredths + 5000) ~/ 10000) / 100;
  }

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) =>
      RecipeIngredient(
        name: json['name'] as String,
        foodId: json['food_id'] as String?,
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
    this.thumbnailUrl,
    this.difficulty = 'Sin especificar',
    List<String> tags = const [],
    List<String> recommendedGoals = const [],
  }) : instructions = List.unmodifiable(instructions),
       mealTypes = List.unmodifiable(mealTypes),
       ingredients = List.unmodifiable(ingredients),
       tags = List.unmodifiable(tags),
       recommendedGoals = List.unmodifiable(recommendedGoals);
  final String id, name;
  final String? imageUrl, thumbnailUrl;
  final String difficulty;
  final List<String> tags, recommendedGoals;
  final double kcal, protein, carbs, fat;
  final int minutes;
  final bool vegan, vegetarian;
  final List<String> instructions, mealTypes;
  final List<RecipeIngredient> ingredients;
  double kcalForPortion(double multiplier) => ingredients.isEmpty
      ? kcal * multiplier
      : ingredients.fold<int>(
              0,
              (sum, ingredient) =>
                  sum + (ingredient.portionKcal(multiplier) * 100).round(),
            ) /
            100;
  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
    id: json['id'] as String,
    name: json['name'] as String,
    imageUrl: json['image_url'] as String?,
    thumbnailUrl: json['thumbnail_url'] as String?,
    difficulty: json['difficulty'] as String? ?? 'Sin especificar',
    tags: (json['tags'] as List?)?.whereType<String>().toList() ?? [],
    recommendedGoals:
        (json['recommended_goals'] as List?)?.whereType<String>().toList() ??
        [],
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
  double get kcal => recipe.kcalForPortion(multiplier);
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
    List<Map<String, dynamic>> week = const [],
    this.pantryFoodIds = const [],
  }) : meals = List.unmodifiable(meals),
       week = List.unmodifiable(week);
  final String id, policyId;
  final int policyVersion;
  final double targetKcal, targetProtein, targetCarbs, targetFat;
  final List<PlannedMeal> meals;
  final List<Map<String, dynamic>> week;
  final List<String> pantryFoodIds;
  Iterable<PlannedMeal> get allMeals => week.isEmpty
      ? meals
      : week.expand((d) => forDay(d['weekday'] as int).meals);
  Map<String, dynamic>? day(int weekday) =>
      week.where((d) => d['weekday'] == weekday).firstOrNull;
  NutritionPlan forDay(int weekday) {
    final daily = day(weekday);
    if (daily == null) return this;
    return NutritionPlan(
      id: id,
      targetKcal: targetKcal,
      targetProtein: targetProtein,
      targetCarbs: targetCarbs,
      targetFat: targetFat,
      policyId: policyId,
      policyVersion: policyVersion,
      week: week,
      pantryFoodIds: pantryFoodIds,
      meals: orderMealsForSlot(
        (daily['meals'] as List)
            .map(
              (m) => PlannedMeal.fromJson(Map<String, dynamic>.from(m as Map)),
            )
            .toList(),
        daily['training'] == true ? daily['slot'] as String? : null,
      ),
    );
  }

  double get actualKcal => meals.fold(0.0, (sum, meal) => sum + meal.kcal);
  double get actualProtein =>
      meals.fold(0.0, (sum, meal) => sum + meal.protein);
  double get actualCarbs => meals.fold(0.0, (sum, meal) => sum + meal.carbs);
  double get actualFat => meals.fold(0.0, (sum, meal) => sum + meal.fat);
  factory NutritionPlan.fromJson(Map<String, dynamic> json) => NutritionPlan(
    id: json['id'] as String,
    pantryFoodIds:
        (json['pantry_food_ids'] as List?)?.whereType<String>().toList() ?? [],
    week:
        (json['week'] as List?)
            ?.map((d) => Map<String, dynamic>.from(d as Map))
            .toList() ??
        [],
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

List<PlannedMeal> orderMealsForSlot(List<PlannedMeal> meals, String? slot) {
  final order = switch (slot) {
    'manana' => const ['desayuno', 'snack', 'almuerzo', 'cena'],
    'noche' => const ['desayuno', 'almuerzo', 'cena', 'snack'],
    _ => const ['desayuno', 'almuerzo', 'snack', 'cena'],
  };
  return [...meals]
    ..sort((a, b) => order.indexOf(a.type).compareTo(order.indexOf(b.type)));
}

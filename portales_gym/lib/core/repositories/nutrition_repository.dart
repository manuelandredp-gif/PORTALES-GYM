import '../errors/result.dart';
import '../models/nutrition.dart';

abstract interface class NutritionRepository {
  Future<Result<NutritionPlan?>> loadPlan();

  /// Último plan guardado en el teléfono, sin usar la red; null si no hay.
  /// Cada cambio de plan, despensa, peso o cuestionario lo borra.
  Future<NutritionPlan?> cachedPlan();
  Future<Result<void>> generatePlan();
  Future<Result<List<Recipe>>> recommendations(String mealType);
  Future<Result<List<Recipe>>> catalog();

  /// Último catálogo guardado en el teléfono, sin usar la red; null si no hay.
  Future<List<Recipe>?> cachedCatalog();
  Future<Result<Recipe>> recipe(String id);
  Future<Result<void>> substitute({
    required String planId,
    required String mealId,
    required String currentRecipeId,
    required String recipeId,
    required DateTime date,
  });
}

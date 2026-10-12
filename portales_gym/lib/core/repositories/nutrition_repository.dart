import '../errors/result.dart';
import '../models/nutrition.dart';

abstract interface class NutritionRepository {
  Future<Result<NutritionPlan?>> loadPlan();
  Future<Result<void>> generatePlan();
  Future<Result<List<Recipe>>> recommendations(String mealType);
  Future<Result<List<Recipe>>> catalog();
  Future<Result<Recipe>> recipe(String id);
  Future<Result<void>> substitute(String mealId, String recipeId);
}

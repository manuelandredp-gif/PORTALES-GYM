import '../errors/result.dart';
import '../models/pantry.dart';
import '../models/meal_extra.dart';

abstract interface class NutritionExtrasRepository {
  Future<Result<List<Map<String, dynamic>>>> foods();
  Future<Result<PantrySelection>> loadPantry();
  Future<Result<void>> savePantry(PantrySelection selection);
  Future<Result<List<ExtraFood>>> extraFoods();
  Future<Result<List<Map<String, dynamic>>>> mealExtras(String weekStart);
  Future<Result<void>> saveMealExtras({
    required String planId,
    required String date,
    required String mealId,
    required String recipeId,
    required List<MealExtra> extras,
  });
  Future<Result<List<Map<String, dynamic>>>> weights();
  Future<Result<void>> recordWeight(String date, double kg);
  Future<Result<Set<String>>> favorites();
  Future<Result<void>> favorite(String id, bool selected);
  Future<Result<Set<String>>> completed(String date);
  Future<Result<void>> completeMeal(String date, String id, bool selected);
}

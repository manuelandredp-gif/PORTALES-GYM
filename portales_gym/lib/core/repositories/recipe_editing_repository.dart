import '../errors/result.dart';

abstract interface class RecipeEditingRepository {
  Future<Result<Map<String, dynamic>>> editor(String? id);
  Future<Result<void>> saveRecipe(String? id, Map<String, Object?> data);
}

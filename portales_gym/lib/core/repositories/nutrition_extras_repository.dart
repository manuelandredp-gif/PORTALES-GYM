import '../errors/result.dart';

abstract interface class NutritionExtrasRepository {
  Future<Result<List<Map<String, dynamic>>>> foods();
  Future<Result<List<Map<String, dynamic>>>> weights();
  Future<Result<void>> recordWeight(String date, double kg);
  Future<Result<Set<String>>> favorites();
  Future<Result<void>> favorite(String id, bool selected);
  Future<Result<Set<String>>> completed(String date);
  Future<Result<void>> completeMeal(String date, String id, bool selected);
}

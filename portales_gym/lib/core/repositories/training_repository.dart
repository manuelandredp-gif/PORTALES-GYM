import '../errors/result.dart';
import '../models/training.dart';

abstract interface class TrainingRepository {
  Future<Result<TrainingRoutine?>> loadRoutine();
  Future<Result<void>> generateRoutine();
  Future<Result<WorkoutLog?>> loadWorkout(String dayId);
  Future<Result<void>> saveWorkout(WorkoutLog workout);
  Future<int> pendingCount();
  Future<void> synchronize();
  Future<Result<List<Map<String, dynamic>>>> history();
  Future<Result<List<Map<String, dynamic>>>> records();
}

import '../errors/result.dart';
import '../models/training.dart';
import '../models/training_catalog_exercise.dart';
import '../models/workout_sync.dart';

abstract interface class TrainingRepository {
  Future<Result<TrainingRoutine?>> loadRoutine();
  Future<Result<void>> generateRoutine();
  Future<Result<WorkoutLog?>> loadWorkout(String dayId);
  Future<Result<void>> saveWorkout(WorkoutLog workout);

  /// Abandona una sesión sin terminar: se borra aquí y en el servidor.
  Future<Result<void>> discardWorkout(WorkoutLog workout);
  Future<int> pendingCount();
  Stream<List<PendingWorkoutSync>> watchPendingWorkouts();
  Future<void> synchronize({bool retryRejected = false});
  Future<Result<List<Map<String, dynamic>>>> history();
  Future<Result<List<Map<String, dynamic>>>> records();
}

abstract interface class TrainingCatalogRepository {
  Future<Result<List<TrainingCatalogExercise>>> loadExerciseCatalog();
  Future<Result<void>> addRoutineExercise({
    required String dayId,
    required String exerciseId,
  });
}

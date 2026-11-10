import '../errors/result.dart';
import '../models/workout_summary.dart';

abstract interface class WorkoutSummaryRepository {
  Future<Result<WorkoutSummary>> load(
    DateTime monthStartUtc,
    DateTime monthEndUtc,
  );
}

import '../errors/result.dart';
import '../models/achievement.dart';

abstract interface class AchievementRepository {
  Future<Result<List<Achievement>>> catalog();

  /// Desbloquea en el servidor lo alcanzado y devuelve el progreso actual.
  Future<Result<List<AchievementStatus>>> refresh({required String memberId});

  Future<Result<void>> recordEvent({
    required String memberId,
    required AchievementEvent event,
    String? recipeId,
  });
}

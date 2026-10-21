import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/achievement.dart';
import '../../core/repositories/achievement_repository.dart';

class SupabaseAchievementRepository implements AchievementRepository {
  SupabaseAchievementRepository(this.client);
  final SupabaseClient client;

  @override
  Future<Result<List<Achievement>>> catalog() async {
    try {
      final rows = await client
          .from('achievements')
          .select()
          .order('difficulty')
          .timeout(const Duration(seconds: 10));
      return Exito(List.unmodifiable(rows.map(Achievement.fromJson)));
    } on PostgrestException {
      return const Fallo(
        DatosInvalidos('Los logros no están disponibles. Inténtalo de nuevo.'),
      );
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<List<AchievementStatus>>> refresh({
    required String memberId,
  }) async {
    if (client.auth.currentUser?.id != memberId) {
      return const Fallo(SesionNecesaria());
    }
    try {
      final Object? rows = await client
          .rpc('refresh_my_achievements', params: {'p_member': memberId})
          .timeout(const Duration(seconds: 15));
      if (client.auth.currentUser?.id != memberId) {
        return const Fallo(SesionNecesaria());
      }
      return Exito(
        List.unmodifiable(
          (rows as List? ?? const []).map(
            (row) => AchievementStatus.fromJson(
              Map<String, dynamic>.from(row as Map),
            ),
          ),
        ),
      );
    } on PostgrestException catch (error) {
      return Fallo(
        DatosInvalidos(
          error.code == '42501'
              ? 'No se pudo verificar el acceso a tus logros.'
              : 'Tus logros no están disponibles. Inténtalo de nuevo.',
        ),
      );
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<void>> recordEvent({
    required String memberId,
    required AchievementEvent event,
    String? recipeId,
  }) async {
    if (client.auth.currentUser?.id != memberId) {
      return const Fallo(SesionNecesaria());
    }
    try {
      await client
          .rpc(
            'record_achievement_event',
            params: {
              'p_member': memberId,
              'p_kind': event.key,
              'p_recipe': ?recipeId,
            },
          )
          .timeout(const Duration(seconds: 10));
      return Result.ok();
    } on PostgrestException {
      return const Fallo(DatosInvalidos('No se pudo registrar la actividad.'));
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }
}

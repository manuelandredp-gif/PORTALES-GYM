import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';

class MachineRepository {
  MachineRepository(
    this.client, {
    this.requestTimeout = const Duration(seconds: 12),
  });
  final SupabaseClient client;
  final Duration requestTimeout;
  Future<Result<List<Map<String, dynamic>>>> workoutTargets(String code) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      final Object? rows = await client
          .rpc(
            'machine_workout_targets',
            params: {'p_member': uid, 'p_qr': code},
          )
          .timeout(requestTimeout);
      if (client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      return Exito((rows as List).cast<Map<String, dynamic>>());
    } on PostgrestException catch (_) {
      return const Fallo(
        DatosInvalidos('Esta máquina no está disponible en tu gimnasio.'),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  Future<Result<Map<String, dynamic>?>> byCode(String code) async {
    try {
      final rows = await client
          .rpc('machine_by_qr', params: {'p_qr': code})
          .timeout(requestTimeout);
      return Exito(
        (rows as List).isEmpty
            ? null
            : Map<String, dynamic>.unmodifiable(
                rows.first as Map<String, dynamic>,
              ),
      );
    } on PostgrestException catch (error) {
      if (error.code == 'PGRL1') {
        return const Fallo(LimiteDeConsultasAlcanzado());
      }
      return const Fallo(
        DatosInvalidos(
          'No se pudo consultar esta máquina. Inténtalo de nuevo.',
        ),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  Future<Result<void>> checkIn(String slug, {String? code}) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      await client
          .rpc(
            'check_in',
            params: {'p_member': uid, 'p_gym_slug': slug, 'p_code': ?code},
          )
          .timeout(requestTimeout);
      return client.auth.currentUser?.id == uid
          ? Result.ok()
          : const Fallo(SesionNecesaria());
    } on PostgrestException catch (e) {
      if (MembresiaNoVigente.matches(e.code, e.message)) {
        return const Fallo(MembresiaNoVigente());
      }
      return Fallo(
        DatosInvalidos(
          e.code == '22023'
              ? e.message
              : 'No puedes registrar asistencia en este gimnasio.',
        ),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }
}

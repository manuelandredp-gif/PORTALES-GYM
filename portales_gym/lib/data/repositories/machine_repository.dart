import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';

class MachineRepository {
  MachineRepository(this.client);
  final SupabaseClient client;
  Future<Result<Map<String, dynamic>?>> byCode(String code) async {
    try {
      final rows = await client.rpc('machine_by_qr', params: {'p_qr': code});
      return Exito(
        (rows as List).isEmpty
            ? null
            : Map<String, dynamic>.unmodifiable(
                rows.first as Map<String, dynamic>,
              ),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  Future<Result<void>> checkIn(String slug) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      await client.rpc(
        'check_in',
        params: {'p_member': uid, 'p_gym_slug': slug},
      );
      return client.auth.currentUser?.id == uid
          ? Result.ok()
          : const Fallo(SesionNecesaria());
    } on PostgrestException catch (e) {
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

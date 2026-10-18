import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/repositories/attendance_repository.dart';

class SupabaseAttendanceRepository implements AttendanceRepository {
  SupabaseAttendanceRepository(this.client);
  final SupabaseClient client;

  @override
  Future<Result<List<DateTime>>> visits({
    required String memberId,
    required String gymId,
    required DateTime since,
    required DateTime until,
  }) async {
    if (client.auth.currentUser?.id != memberId) {
      return const Fallo(SesionNecesaria());
    }
    try {
      final visits = <DateTime>[];
      // Un año, máximo ocho entradas/día por la regla de tres horas del servidor.
      for (var offset = 0; offset < 4000; offset += 500) {
        final rows = await client
            .from('check_ins')
            .select('id,checked_in_at')
            .eq('member_id', memberId)
            .eq('gym_id', gymId)
            .gte('checked_in_at', since.toUtc().toIso8601String())
            .lt('checked_in_at', until.toUtc().toIso8601String())
            .order('checked_in_at')
            .order('id')
            .range(offset, offset + 499)
            .timeout(const Duration(seconds: 12));
        if (client.auth.currentUser?.id != memberId) {
          return const Fallo(SesionNecesaria());
        }
        visits.addAll(
          rows.map((row) => DateTime.parse(row['checked_in_at'] as String)),
        );
        if (rows.length < 500) return Exito(List.unmodifiable(visits));
      }
      return const Fallo(
        DatosInvalidos(
          'Hay demasiadas entradas para mostrar el periodo completo. Consulta a recepción.',
        ),
      );
    } on PostgrestException catch (error) {
      return Fallo(
        DatosInvalidos(
          error.code == '42501'
              ? 'No se pudo verificar el acceso a tu asistencia. Vuelve a iniciar sesión.'
              : 'Tu historial de asistencia no está disponible. Inténtalo de nuevo.',
        ),
      );
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }
}

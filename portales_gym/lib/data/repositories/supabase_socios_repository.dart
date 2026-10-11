import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/socio_resumen.dart';
import '../../core/repositories/socios_repository.dart';

/// Implementación de [SociosRepository] con Supabase.
///
/// Consulta la tabla `profiles` filtrando por `role = 'socio'`. El filtro por
/// gimnasio lo aplica RLS con el `gym_id` del token; por eso, hasta que el hook
/// del token esté activado, esta consulta devuelve vacío (no es un error).
class SupabaseSociosRepository implements SociosRepository {
  SupabaseSociosRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Result<List<SocioResumen>>> listarSocios({String? busqueda}) async {
    try {
      var consulta = _client
          .from('profiles')
          .select('id, full_name, member_code, email, onboarding_done')
          .eq('role', 'socio')
          .isFilter('deleted_at', null);

      final texto = busqueda?.trim() ?? '';
      if (texto.isNotEmpty) {
        final patron = '%$texto%';
        consulta = consulta.or('full_name.ilike.$patron,member_code.ilike.$patron');
      }

      final filas = await consulta.order('full_name');
      final socios = (filas as List)
          .map((f) => SocioResumen.desdeJson(f as Map<String, dynamic>))
          .toList();
      return Exito<List<SocioResumen>>(socios);
    } on PostgrestException catch (e) {
      return Fallo(FallaDesconocida(e.message));
    } on SocketException {
      return const Fallo(SinConexion());
    } on TimeoutException {
      return const Fallo(SinConexion());
    } catch (e) {
      return Fallo(FallaDesconocida(e.toString()));
    }
  }
}

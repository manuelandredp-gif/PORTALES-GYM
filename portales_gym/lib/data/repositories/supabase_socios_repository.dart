import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/socio_resumen.dart';
import '../../core/repositories/socios_repository.dart';
import '../../shared/utils/busqueda.dart';

/// Implementación de [SociosRepository] con Supabase.
///
/// Consulta la tabla `profiles` filtrando por `role = 'socio'`. El filtro por
/// gimnasio lo aplica RLS con el `gym_id` del token; por eso, hasta que el hook
/// del token esté activado, esta consulta devuelve vacío (no es un error).
class SupabaseSociosRepository implements SociosRepository {
  SupabaseSociosRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Result<PaginaSocios>> listarSocios({
    String? busqueda,
    int pagina = 0,
    int porPagina = 20,
  }) async {
    try {
      var consulta = _client
          .from('profiles')
          .select('id, full_name, member_code, email, onboarding_done')
          .eq('role', 'socio')
          .isFilter('deleted_at', null);

      final patron = Busqueda.patronIlikeSeguro(busqueda);
      if (patron != null) {
        // Nombre O código. El patrón ya viene saneado (Busqueda.patronIlikeSeguro).
        consulta = consulta.or(
          'full_name.ilike.$patron,member_code.ilike.$patron',
        );
      }

      final desde = pagina * porPagina;
      final hasta = desde + porPagina - 1;

      // Orden estable: nombre y, como desempate, id. Sin el id, dos socios con
      // el mismo nombre podrían barajarse entre páginas y repetirse/saltarse.
      final respuesta = await consulta
          .order('full_name')
          .order('id')
          .range(desde, hasta)
          .count(CountOption.exact);

      final socios = respuesta.data
          .map((f) => SocioResumen.desdeJson(f))
          .toList();

      return Exito<PaginaSocios>(
        PaginaSocios(
          socios: socios,
          total: respuesta.count,
          pagina: pagina,
          porPagina: porPagina,
        ),
      );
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

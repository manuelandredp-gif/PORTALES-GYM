import '../errors/result.dart';
import '../models/socio_resumen.dart';

/// Contrato para consultar los socios del gimnasio (panel admin, §7).
///
/// La implementación con Supabase se apoya en RLS: cada usuario del staff solo
/// ve los socios de SU gimnasio (filtrado por `gym_id` en el token). La app
/// nunca pasa el `gym_id` a mano.
abstract interface class SociosRepository {
  /// Lista los socios del gimnasio, ordenados por nombre.
  ///
  /// Si [busqueda] no está vacío, filtra por nombre o código de socio.
  Future<Result<List<SocioResumen>>> listarSocios({String? busqueda});
}

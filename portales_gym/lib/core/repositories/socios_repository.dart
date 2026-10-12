import '../errors/result.dart';
import '../models/socio_resumen.dart';

/// Una página de socios con el total que cumple el filtro (para paginar).
class PaginaSocios {
  const PaginaSocios({
    required this.socios,
    required this.total,
    required this.pagina,
    required this.porPagina,
  });

  final List<SocioResumen> socios;

  /// Total de filas que cumplen el filtro en el servidor (no solo esta página).
  final int total;

  /// Página actual (base 0).
  final int pagina;

  /// Tamaño de página.
  final int porPagina;

  /// `true` si hay una página siguiente.
  bool get hayMas => (pagina + 1) * porPagina < total;

  /// `true` si hay una página anterior.
  bool get hayPrevia => pagina > 0;
}

/// Contrato para consultar los socios del gimnasio (panel admin, §7).
///
/// La implementación con Supabase se apoya en RLS: cada usuario del staff solo
/// ve los socios de SU gimnasio (filtrado por `gym_id` en el token). La app
/// nunca pasa el `gym_id` a mano.
abstract interface class SociosRepository {
  /// Lista una página de socios del gimnasio, ordenados por nombre.
  ///
  /// Si [busqueda] no está vacío, filtra por nombre o código de socio (el texto
  /// se sanea para no romper el filtro del servidor ni inyectar).
  Future<Result<PaginaSocios>> listarSocios({
    String? busqueda,
    int pagina = 0,
    int porPagina = 20,
  });
}

import '../errors/result.dart';

/// Contrato para leer el perfil del usuario con sesión activa.
///
/// Por ahora solo expone el rol, que el panel admin necesita para decidir si
/// deja entrar. Crecerá en la Fase IV con los datos del socio (ver/editar perfil).
abstract interface class PerfilRepository {
  /// Rol del usuario con sesión activa: `socio`, `coach`, `admin` u `owner`.
  /// Devuelve `null` dentro de un [Exito] si no hay sesión o no tiene perfil.
  Future<Result<String?>> miRol();
}

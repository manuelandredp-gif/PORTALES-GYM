import '../errors/result.dart';

/// Contrato de autenticación (§3.3): la app solo sabe *qué* puede pedir, no
/// *cómo* se cumple. La implementación real vive en
/// `data/repositories/supabase_auth_repository.dart`; las pruebas usan una falsa.
abstract interface class AuthRepository {
  /// Identidad estable para descartar datos de una cuenta anterior.
  String? get userId;

  /// Correo del socio con sesión activa, o `null` si no hay sesión.
  String? get correoActual;

  /// `true` si hay una sesión iniciada.
  bool get haySesion;

  /// Emite `true`/`false` cada vez que cambia el estado de sesión
  /// (login, logout, token renovado). Para redirigir entre login y la app.
  Stream<bool> get cambiosSesion;

  /// Inicia sesión con correo y contraseña.
  Future<Result<void>> iniciarSesion({
    required String correo,
    required String password,
  });

  /// Cierra la sesión actual.
  Future<Result<void>> cerrarSesion();

  /// Envía el correo con el enlace para restablecer la contraseña.
  Future<Result<void>> enviarCorreoRecuperacion(String correo);

  /// Define una nueva contraseña (tras abrir el enlace de recuperación).
  Future<Result<void>> definirNuevaPassword(String nuevaPassword);
}

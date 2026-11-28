/// Errores del negocio, con un mensaje en español listo para mostrar al socio.
///
/// La capa de datos traduce las excepciones técnicas (de Supabase, red, etc.)
/// a uno de estos `Failure`; la UI solo lee `mensaje`.
sealed class Failure {
  const Failure(this.mensaje);

  /// Texto en español para enseñar al usuario.
  final String mensaje;

  @override
  String toString() => '$runtimeType: $mensaje';
}

class SesionNecesaria extends Failure {
  const SesionNecesaria() : super('Inicia sesión para continuar.');
}

class NoSePudoGuardar extends Failure {
  const NoSePudoGuardar()
    : super('No se pudo guardar en el dispositivo. Inténtalo de nuevo.');
}

class DatosInvalidos extends Failure {
  const DatosInvalidos(super.mensaje);
}

/// Correo o contraseña incorrectos.
class CredencialesInvalidas extends Failure {
  const CredencialesInvalidas() : super('Correo o contraseña incorrectos.');
}

/// La cuenta existe pero el correo aún no fue verificado.
class CorreoNoVerificado extends Failure {
  const CorreoNoVerificado()
    : super('Revisa tu correo y confirma tu cuenta antes de entrar.');
}

/// No hay internet o el servidor no respondió.
class SinConexion extends Failure {
  const SinConexion()
    : super('Sin conexión. Revisa tu internet e inténtalo de nuevo.');
}

/// Demasiados intentos seguidos; Supabase pide esperar.
class DemasiadosIntentos extends Failure {
  const DemasiadosIntentos()
    : super('Demasiados intentos. Espera un momento e inténtalo de nuevo.');
}

/// El servidor rechazó la operación porque la membresía venció o no empezó.
class MembresiaNoVigente extends Failure {
  const MembresiaNoVigente()
    : super(
        'Tu membresía no está vigente. Acércate a recepción para renovarla.',
      );

  /// El servidor responde 42501 «Membresía no vigente» (require_active_member).
  static bool matches(String? code, String? message) =>
      code == '42501' && (message ?? '').contains('Membresía no vigente');
}

/// Límite del servidor al consultar códigos QR públicos.
class LimiteDeConsultasAlcanzado extends Failure {
  const LimiteDeConsultasAlcanzado()
    : super('Demasiados intentos. Espera un minuto e inténtalo de nuevo.');
}

/// La cuenta es válida pero no tiene permiso para entrar al panel admin
/// (p. ej. un socio que intenta abrir el panel). Se cierra su sesión.
class SinAccesoAlPanel extends Failure {
  const SinAccesoAlPanel()
    : super('Esta cuenta no tiene acceso al panel. Usa la app del socio.');
}

/// Cualquier otro error inesperado. Lleva un detalle técnico para registrar,
/// pero muestra un mensaje genérico.
class FallaDesconocida extends Failure {
  const FallaDesconocida([this.detalle])
    : super('Ocurrió un error. Inténtalo de nuevo.');

  final String? detalle;

  @override
  String toString() =>
      'FallaDesconocida: $mensaje${detalle == null ? '' : ' ($detalle)'}';
}

/// Validaciones de formularios, con mensajes en español.
///
/// Devuelven `null` si el valor es válido, o el texto de error para mostrar
/// debajo del campo (compatibles con `TextFormField.validator`).
abstract final class Validadores {
  static final _correoRegex = RegExp(r'^[\w.\-+]+@([\w\-]+\.)+[\w\-]{2,}$');

  /// Contraseña mínima de 8 caracteres (§11.3).
  static const int passwordMinimo = 8;

  static String? correo(String? valor) {
    final texto = valor?.trim() ?? '';
    if (texto.isEmpty) return 'Escribe tu correo.';
    if (!_correoRegex.hasMatch(texto)) return 'Correo no válido.';
    return null;
  }

  static String? password(String? valor) {
    final texto = valor ?? '';
    if (texto.isEmpty) return 'Escribe tu contraseña.';
    if (texto.length < passwordMinimo) {
      return 'Debe tener al menos $passwordMinimo caracteres.';
    }
    return null;
  }

  /// Para confirmar la nueva contraseña: debe coincidir con [original].
  static String? confirmarPassword(String? valor, String original) {
    if ((valor ?? '').isEmpty) return 'Repite la contraseña.';
    if (valor != original) return 'Las contraseñas no coinciden.';
    return null;
  }

  static String? requerido(String? valor, {String campo = 'Este campo'}) {
    if ((valor?.trim() ?? '').isEmpty) return '$campo es obligatorio.';
    return null;
  }
}

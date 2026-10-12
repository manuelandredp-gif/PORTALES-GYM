/// Código de socio del torniquete (p. ej. `PG 01 428` o `PG-01-428`).
///
/// Portado de `src/domain/value-objects/membercode.js`: normaliza quitando
/// espacios/guiones/guiones bajos y pasando a mayúsculas; exige el formato
/// `PG` seguido de 3 o más dígitos. Lanza [ArgumentError] si no cumple.
class MemberCode {
  MemberCode._(this.normalized);

  /// Construye el VO normalizando y validando el formato.
  factory MemberCode(String code) {
    if (code.trim().isEmpty) {
      throw ArgumentError('El código de socio es requerido');
    }
    final clean = code.trim().toUpperCase().replaceAll(RegExp(r'[\s\-_]'), '');
    if (!RegExp(r'^PG\d{3,}$').hasMatch(clean)) {
      throw ArgumentError(
        'Código de socio no válido: $code. Formato esperado: PG-XX-XXX',
      );
    }
    return MemberCode._(clean);
  }

  /// Código normalizado sin separadores, p. ej. `PG01428`.
  final String normalized;

  /// Texto para mostrar, p. ej. `PG · 01 · 428`.
  String format() {
    final numPart = normalized.substring(2);
    if (numPart.length == 5) {
      return 'PG · ${numPart.substring(0, 2)} · ${numPart.substring(2)}';
    }
    return 'PG · $numPart';
  }

  @override
  String toString() => format();

  @override
  bool operator ==(Object other) =>
      other is MemberCode && other.normalized == normalized;

  @override
  int get hashCode => normalized.hashCode;
}

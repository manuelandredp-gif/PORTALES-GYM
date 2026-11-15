/// Peso corporal o de gimnasio en kilogramos, con los límites biológicos del MVP.
///
/// Portado fielmente de `src/domain/value-objects/weightkg.js`. Lanza
/// [ArgumentError] si el valor está fuera de rango; la UI valida antes de
/// construirlo (el VO protege la invariante, no reemplaza la validación del
/// formulario). Se guarda redondeado a 2 decimales, como en el MVP.
class WeightKg {
  WeightKg._(this.value);

  /// Construye el VO validando el rango [minKg]–[maxKg].
  factory WeightKg(num value) {
    final n = value.toDouble();
    if (n.isNaN) {
      throw ArgumentError(
        'El peso debe ser un número válido. Recibido: $value',
      );
    }
    if (n < minKg || n > maxKg) {
      throw ArgumentError(
        'El peso debe estar comprendido entre ${minKg.toInt()} kg y ${maxKg.toInt()} kg.',
      );
    }
    return WeightKg._(double.parse(n.toStringAsFixed(2)));
  }

  static const double minKg = 20;
  static const double maxKg = 400;

  /// Valor en kilogramos (2 decimales).
  final double value;

  /// Texto para mostrar, p. ej. `84.5 kg`.
  String format() => '${value.toStringAsFixed(1)} kg';

  @override
  String toString() => format();

  @override
  bool operator ==(Object other) => other is WeightKg && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

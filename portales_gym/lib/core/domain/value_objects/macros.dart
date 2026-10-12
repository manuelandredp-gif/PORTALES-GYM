/// Macronutrientes (proteína, carbohidratos, grasa) en gramos y su suma calórica.
///
/// Portado de `src/domain/value-objects/macros.js`: valores no negativos
/// (los negativos se recortan a 0) y 4·P + 4·C + 9·G kcal.
class Macros {
  Macros._(this.p, this.c, this.g);

  /// Construye los macros recortando cualquier valor negativo a 0.
  factory Macros({required num p, required num c, required num g}) {
    if (!p.isFinite || !c.isFinite || !g.isFinite) {
      throw ArgumentError('Los macronutrientes deben ser finitos.');
    }
    return Macros._(
      p < 0 ? 0 : p.toDouble(),
      c < 0 ? 0 : c.toDouble(),
      g < 0 ? 0 : g.toDouble(),
    );
  }

  /// Proteína en gramos.
  final double p;

  /// Carbohidratos en gramos.
  final double c;

  /// Grasa en gramos.
  final double g;

  /// Calorías totales: 4 kcal/g de proteína y carbohidrato, 9 kcal/g de grasa.
  double get totalCalories => (p * 4) + (c * 4) + (g * 9);

  /// Texto para mostrar, p. ej. `P 170g · C 180g · G 62g`.
  String format() => 'P ${_grams(p)}g · C ${_grams(c)}g · G ${_grams(g)}g';
  static String _grams(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

  @override
  String toString() => format();

  @override
  bool operator ==(Object other) =>
      other is Macros && other.p == p && other.c == c && other.g == g;

  @override
  int get hashCode => Object.hash(p, c, g);
}

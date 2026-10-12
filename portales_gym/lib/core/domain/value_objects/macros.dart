/// Macronutrientes (proteína, carbohidratos, grasa) en gramos y su suma calórica.
///
/// Portado de `src/domain/value-objects/macros.js`: valores no negativos
/// (los negativos se recortan a 0) y 4·P + 4·C + 9·G kcal.
class Macros {
  Macros._(this.p, this.c, this.g);

  /// Construye los macros recortando cualquier valor negativo a 0.
  factory Macros({required int p, required int c, required int g}) {
    return Macros._(
      p < 0 ? 0 : p,
      c < 0 ? 0 : c,
      g < 0 ? 0 : g,
    );
  }

  /// Proteína en gramos.
  final int p;

  /// Carbohidratos en gramos.
  final int c;

  /// Grasa en gramos.
  final int g;

  /// Calorías totales: 4 kcal/g de proteína y carbohidrato, 9 kcal/g de grasa.
  int get totalCalories => (p * 4) + (c * 4) + (g * 9);

  /// Texto para mostrar, p. ej. `P 170g · C 180g · G 62g`.
  String format() => 'P ${p}g · C ${c}g · G ${g}g';

  @override
  String toString() => format();

  @override
  bool operator ==(Object other) =>
      other is Macros && other.p == p && other.c == c && other.g == g;

  @override
  int get hashCode => Object.hash(p, c, g);
}

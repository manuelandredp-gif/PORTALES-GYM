/// Plan metabólico: calorías objetivo, macros en gramos, BMR y factor usado.
class MetabolicPlan {
  const MetabolicPlan({
    required this.kcal,
    required this.p,
    required this.c,
    required this.g,
    required this.bmr,
    required this.factor,
  });

  /// Calorías objetivo del día (redondeadas a la decena).
  final int kcal;

  /// Proteína objetivo en gramos.
  final int p;

  /// Carbohidratos objetivo en gramos.
  final int c;

  /// Grasa objetivo en gramos.
  final int g;

  /// Metabolismo basal en kcal.
  final int bmr;

  /// Factor de actividad aplicado.
  final double factor;
}

/// Cálculos fisiológicos (BMR, TDEE, calorías y macros) con Mifflin-St Jeor.
///
/// Portado fielmente de `src/domain/services/metaboliccalculator.js`,
/// conservando fórmulas, constantes y redondeos.
abstract final class MetabolicCalculator {
  /// Multiplicadores de actividad física fuera del gimnasio.
  static const Map<int, double> activityMultipliers = {
    1: 1.2, // Sedentario
    2: 1.375, // Ligeramente activo
    3: 1.55, // Activo
  };

  /// Ajuste calórico según el objetivo.
  static const Map<String, double> goalMultipliers = {
    'grasa': 0.80, // déficit del 20 %
    'musculo': 1.12, // superávit controlado del 12 %
    'mantener': 1.00,
    'rendimiento': 1.00,
    'salud': 1.00,
  };

  /// Calcula el metabolismo basal (BMR) en kcal. [sexo] es `'M'` o `'F'`.
  static int calculateBMR({
    required num peso,
    required num talla,
    required num edad,
    required String sexo,
  }) {
    final w = peso.toDouble();
    final h = talla.toDouble();
    final a = edad.toDouble();

    // Corrección respecto al MVP: se exige que las entradas sean FINITAS además
    // de positivas. En Dart, `double.infinity.round()` lanza excepción, así que
    // sin esta guarda un valor infinito rompería el cálculo en vez de dar un
    // error de dominio claro.
    if (!w.isFinite || w <= 0) {
      throw ArgumentError('El peso debe ser un número positivo');
    }
    if (!h.isFinite || h <= 0) {
      throw ArgumentError('La talla debe ser un número positivo');
    }
    if (!a.isFinite || a <= 0) {
      throw ArgumentError('La edad debe ser un número positivo');
    }

    final sexOffset = sexo == 'M' ? 5 : -161;
    final bmr = 10 * w + 6.25 * h - 5 * a + sexOffset;
    return bmr.round();
  }

  /// Calcula el plan completo (kcal objetivo y macros P/C/G en gramos).
  static MetabolicPlan calculatePlan({
    required num peso,
    required num talla,
    required num edad,
    required String sexo,
    int act = 2,
    String goal = 'grasa',
  }) {
    final w = peso.toDouble();
    final bmr = calculateBMR(peso: peso, talla: talla, edad: edad, sexo: sexo);
    final factor = activityMultipliers[act] ?? 1.375;
    final goalMult = goalMultipliers[goal] ?? 1.0;

    // Calorías objetivo redondeadas a la decena más cercana.
    final rawTdee = bmr * factor * goalMult;
    final kcal = (rawTdee / 10).round() * 10;

    // Proteína: 2.0 g/kg en déficit (preserva masa magra), 1.8 g/kg en superávit.
    final proteinRatio = goal == 'grasa' ? 2.0 : 1.8;
    final p = (w * proteinRatio).round();

    // Grasa: 0.75 g/kg de peso corporal.
    final g = (w * 0.75).round();

    // Carbohidratos: calorías restantes / 4.
    final caloriesUsed = (p * 4) + (g * 9);
    final cRaw = ((kcal - caloriesUsed) / 4).round();
    final c = cRaw < 0 ? 0 : cRaw;

    return MetabolicPlan(kcal: kcal, p: p, c: c, g: g, bmr: bmr, factor: factor);
  }
}

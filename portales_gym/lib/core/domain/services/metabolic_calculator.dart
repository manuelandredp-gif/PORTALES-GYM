import 'nutrition_calculator.dart';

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

  /// Calorías para presentación, redondeadas a la unidad.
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
/// Adaptador de la API del MVP al cálculo estricto compartido con el formulario.
/// NutritionCalculator conserva precisión hasta la presentación.
abstract final class MetabolicCalculator {
  /// Multiplicadores de actividad física fuera del gimnasio.
  static const Map<int, double> activityMultipliers = {
    1: 1.2, // Sedentario
    2: 1.375, // Ligeramente activo
    3: 1.55, // Moderado
    4: 1.725,
    5: 1.9,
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
    if (a != a.roundToDouble()) {
      throw ArgumentError('La edad debe ser un número entero');
    }
    if (sexo != 'M' && sexo != 'F') {
      throw ArgumentError('El sexo debe ser M o F');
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
    calculateBMR(peso: peso, talla: talla, edad: edad, sexo: sexo);
    final estimate = NutritionCalculator.estimate(
      weightKg: peso.toDouble(),
      heightCm: talla.toDouble(),
      age: edad.toInt(),
      sex: sexo == 'M'
          ? 'masculino'
          : sexo == 'F'
          ? 'femenino'
          : '',
      activity: activityMultipliers[act] ?? 1.375,
      goal: goal,
    );
    if (estimate == null || estimate.requiresProfessional) {
      throw ArgumentError('Las medidas requieren revisión profesional');
    }
    return MetabolicPlan(
      kcal: estimate.kcal.round(),
      p: estimate.protein.round(),
      c: estimate.carbs.round(),
      g: estimate.fat.round(),
      bmr: estimate.bmr.round(),
      factor: activityMultipliers[act] ?? 1.375,
    );
  }
}

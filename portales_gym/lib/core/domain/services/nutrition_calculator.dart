import 'dart:math' as math;

/// Exact Mifflin-St Jeor arithmetic; rounding occurs only for display.
class NutritionEstimate {
  const NutritionEstimate(
    this.bmr,
    this.expenditure,
    this.rawKcal,
    this.kcal,
    this.protein,
    this.carbs,
    this.fat,
    this.floorApplied,
    this.requiresProfessional,
  );
  final double bmr, expenditure, rawKcal, kcal, protein, carbs, fat;
  final bool floorApplied, requiresProfessional;
}

abstract final class NutritionCalculator {
  static const activityFactors = [1.2, 1.375, 1.55, 1.725, 1.9];
  static const activityLabels = [
    'Sedentario',
    'Ligero',
    'Moderado',
    'Muy activo',
    'Actividad muy elevada',
  ];
  static const activityDescriptions = [
    'Pasas casi todo el día sentado y te desplazas poco.',
    'Día mayormente sentado, con caminatas y movimiento ligero.',
    'Caminas y te mueves con frecuencia, además de entrenar.',
    'Trabajo físico o mucho movimiento durante gran parte del día.',
    'Trabajo físico exigente y entrenamiento de gran volumen.',
  ];

  /// Mismos nombres en el cuestionario, el resumen, Entreno y las recetas.
  static const goals = {
    'grasa': 'Reducir grasa',
    'musculo': 'Ganar músculo',
    'mantener': 'Mantener peso',
    'tonificar': 'Tonificar',
    'rendimiento': 'Rendimiento',
    'salud': 'Bienestar',
  };

  /// Null means invalid inputs or insufficient macro budget; never NaN/negative.
  static NutritionEstimate? estimate({
    required double weightKg,
    required double heightCm,
    required int age,
    required String sex,
    required double activity,
    required String goal,
    double femaleFloor = 1500,
    double maleFloor = 1800,
  }) {
    if (!weightKg.isFinite ||
        weightKg < 20 ||
        weightKg > 400 ||
        !heightCm.isFinite ||
        heightCm < 100 ||
        heightCm > 250 ||
        age < 18 ||
        age > 100 ||
        !['masculino', 'femenino'].contains(sex) ||
        !activityFactors.contains(activity) ||
        !goals.containsKey(goal) ||
        !femaleFloor.isFinite ||
        femaleFloor < 1500 ||
        !maleFloor.isFinite ||
        maleFloor < 1800) {
      return null;
    }
    // Igual que nutrition_targets (20261130000100): bajo peso o déficit con IMC < 20
    // van a revisión profesional, sin estimación.
    final bmi = weightKg / ((heightCm / 100) * (heightCm / 100));
    if (bmi < 18.5 ||
        (age >= 65 && bmi < 22) ||
        (goal == 'grasa' && bmi < 20)) {
      return null;
    }
    final bmr =
        10 * weightKg +
        6.25 * heightCm -
        5 * age +
        (sex == 'masculino' ? 5 : -161);
    final expenditure = bmr * activity;
    final raw =
        expenditure +
        switch (goal) {
          'grasa' => -500,
          'musculo' => 300,
          _ => 0,
        };
    final floor = sex == 'masculino' ? maleFloor : femaleFloor;
    final kcal = raw < floor ? floor : raw;
    // Con IMC ≥ 30, proteína y grasa sobre el peso ajustado (IMC 25 + 40 % del exceso).
    final healthy = 25 * (heightCm / 100) * (heightCm / 100);
    final reference = bmi >= 30
        ? healthy + .4 * (weightKg - healthy)
        : weightKg;
    final protein = reference * (goal == 'grasa' ? 2 : 1.8);
    final fat = math.max(reference * .6, kcal * .25 / 9);
    final carbs = (kcal - protein * 4 - fat * 9) / 4;
    if (bmr <= 0 || carbs < 130) return null;
    final conflictsWithGoal = switch (goal) {
      'grasa' => kcal >= expenditure,
      _ => kcal > raw,
    };
    return NutritionEstimate(
      bmr,
      expenditure,
      raw,
      kcal,
      protein,
      carbs,
      fat,
      raw < floor,
      conflictsWithGoal,
    );
  }

  static double kgToPounds(double kg) => kg / .45359237;
  static double poundsToKg(double pounds) => pounds * .45359237;
  static double cmToInches(double cm) => cm / 2.54;
  static double inchesToCm(double inches) => inches * 2.54;
}

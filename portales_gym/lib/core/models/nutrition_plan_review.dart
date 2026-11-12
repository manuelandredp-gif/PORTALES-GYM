import 'nutrition.dart';

class NutrientComparison {
  const NutrientComparison(this.label, this.unit, this.planned, this.target);
  final String label, unit;
  final double planned, target;
  double? get differencePercent =>
      planned.isFinite && target.isFinite && target > 0 && planned >= 0
      ? (planned - target) / target * 100
      : null;
  double get difference => planned - target;
}

/// Compares the selected day's dishes, scaled ingredients and personal extras
/// with the server's targets. This is not an intake or diet-quality score.
class NutritionPlanReview {
  NutritionPlanReview(NutritionPlan plan)
    : nutrients = List.unmodifiable([
        NutrientComparison('Energía', 'kcal', plan.actualKcal, plan.targetKcal),
        NutrientComparison(
          'Proteína',
          'g',
          plan.actualProtein,
          plan.targetProtein,
        ),
        NutrientComparison(
          'Carbohidratos',
          'g',
          plan.actualCarbs,
          plan.targetCarbs,
        ),
        NutrientComparison('Grasas', 'g', plan.actualFat, plan.targetFat),
      ]);
  final List<NutrientComparison> nutrients;

  /// Product tolerance for plan matching, not a medical threshold. Macro
  /// differences remain visible even when the energy target is matched.
  bool get outsideEnergyTolerance =>
      (nutrients.first.differencePercent?.abs() ?? double.infinity) > 5 + 1e-8;
}

/// Registro diario de agua: sumar volumen, porcentaje y consejo local.
///
/// Portado de `src/domain/services/hydrationservice.js`.
abstract final class HydrationService {
  /// Meta diaria por defecto en mililitros.
  static const int defaultGoalMl = 3000;

  /// Tope del contador del producto; no representa una ingesta clínica segura.
  static const int maxSafeIntakeMl = 6000;

  /// Suma [deltaMl] al registro actual, acotando a [0, maxSafeIntakeMl].
  static int addWater(int currentMl, int deltaMl) {
    final curr = currentMl < 0 ? 0 : currentMl;
    final sum = curr + deltaMl;
    final floored = sum < 0 ? 0 : sum;
    return floored > maxSafeIntakeMl ? maxSafeIntakeMl : floored;
  }

  /// Porcentaje de cumplimiento (0–100) sobre la meta.
  static int calculatePercentage(int currentMl, [int goalMl = defaultGoalMl]) {
    final curr = currentMl < 0 ? 0 : currentMl;
    final goal = goalMl < 1 ? 1 : goalMl;
    final pct = (curr / goal * 100).round();
    return pct > 100 ? 100 : pct;
  }

  /// Consejo de hidratación para el clima seco de Tacna.
  ///
  /// Corrección respecto al MVP: el texto original prometía "mejora la fuerza de
  /// empuje en un 12%" (dato sin fuente, promesa cuasi-médica). Se reemplaza por
  /// una recomendación neutral, sin porcentajes ni promesas no verificadas.
  static String getLocalHydrationAdvice() =>
      'En el clima seco de Tacna conviene hidratarse bien: toma agua antes y '
      'durante tu entrenamiento en Portales Gym.';
}

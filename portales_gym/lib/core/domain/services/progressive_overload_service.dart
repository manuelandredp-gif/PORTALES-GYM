/// Acción recomendada tras evaluar las series registradas.
enum ProgresionAccion { ninguna, aumentar, mantener }

/// Una serie registrada: si se completó y su esfuerzo percibido (RPE).
class SerieRegistrada {
  const SerieRegistrada({required this.done, this.rpe});

  /// `true` si la serie se marcó como completada.
  final bool done;

  /// Esfuerzo percibido: `'Fácil'`, `'Justo'` o `'Al límite'`; `null` si no se marcó.
  final String? rpe;
}

/// Resultado de la evaluación de sobrecarga progresiva.
class ProgresionResultado {
  const ProgresionResultado({
    required this.recommendationText,
    required this.nextWeightKg,
    required this.action,
  });

  /// Texto para mostrar al socio (vacío si no hay recomendación).
  final String recommendationText;

  /// Peso sugerido para la próxima sesión, en kg (múltiplos de 0.5).
  final double nextWeightKg;

  /// Qué hacer con la carga.
  final ProgresionAccion action;
}

/// Prescribe la progresión de carga según las series y el RPE registrados.
///
/// Portado de `src/domain/services/progressiveoverloadservice.js`, conservando
/// los pasos (mín. 2.5 kg) y el redondeo a múltiplos de 0.5 kg.
abstract final class ProgressiveOverloadService {
  static const effortOptions = {'Fácil', 'Justo', 'Al límite'};
  static double _aMedioKilo(double kg) => (kg * 2).round() / 2;

  /// Formatea un peso como lo hace el MVP (JS): sin `.0` cuando es entero.
  static String _num(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  /// Evalúa las series completadas de un ejercicio y recomienda el próximo peso.
  static ProgresionResultado evaluateProgression({
    required double currentKg,
    List<SerieRegistrada> sets = const [],
  }) {
    // Corrección respecto al MVP: además de NaN, se descartan valores no finitos
    // (Infinity rompía el redondeo a 0.5) y negativos (un peso < 0 no tiene
    // sentido). Cualquiera de esos casos se trata como 0.
    final validKg = (currentKg.isFinite && currentKg > 0) ? currentKg : 0.0;
    final completedSets = sets.where((s) => s.done).toList();

    if (completedSets.isEmpty) {
      final paso = validKg * 0.04;
      final suggested = _aMedioKilo(validKg + (paso < 2.5 ? 2.5 : paso));
      return ProgresionResultado(
        recommendationText: '',
        nextWeightKg: suggested,
        action: ProgresionAccion.ninguna,
      );
    }

    // Una serie antigua o dañada sin un esfuerzo reconocible no es evidencia
    // suficiente para subir la carga. Es más seguro pedir que se registre de
    // nuevo que asumir que fue fácil.
    if (completedSets.any((s) => !effortOptions.contains(s.rpe))) {
      return ProgresionResultado(
        recommendationText:
            'Registra el esfuerzo de cada serie antes de cambiar la carga.',
        nextWeightKg: validKg,
        action: ProgresionAccion.ninguna,
      );
    }

    // Todas "Fácil" → sobrecarga progresiva.
    if (completedSets.every((s) => s.rpe == 'Fácil')) {
      final crudo = validKg * 0.05;
      final step = crudo < 2.5 ? 2.5 : crudo;
      final next = _aMedioKilo(validKg + step);
      return ProgresionResultado(
        recommendationText:
            'Marcaste todas las series como fáciles. La próxima sesión sube a ${_num(next)} kg.',
        nextWeightKg: next,
        action: ProgresionAccion.aumentar,
      );
    }

    // Alguna "Al límite" → mantener y buscar una repetición más.
    if (completedSets.any((s) => s.rpe == 'Al límite')) {
      return ProgresionResultado(
        recommendationText:
            'Llegaste al límite. Mantén ${_num(validKg)} kg la próxima y busca una repetición más antes de subir.',
        nextWeightKg: validKg,
        action: ProgresionAccion.mantener,
      );
    }

    // Incremento estándar.
    final crudo = validKg * 0.025;
    final next = _aMedioKilo(validKg + (crudo < 2.5 ? 2.5 : crudo));
    return ProgresionResultado(
      recommendationText:
          'Buen ritmo constante. Próximo objetivo: ${_num(next)} kg.',
      nextWeightKg: next,
      action: ProgresionAccion.aumentar,
    );
  }
}

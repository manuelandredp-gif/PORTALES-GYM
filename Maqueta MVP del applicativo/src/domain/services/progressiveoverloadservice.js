/**
 * ProgressiveOverloadService - Domain Service
 * Evaluates completed sets and RPE (Rate of Perceived Exertion) to prescribe
 * intelligent weight progression for future sessions.
 */

class ProgressiveOverloadService {
  /**
   * Recommend weight adjustments based on logged set performances
   * @param {Object} params
   * @param {string} params.exerciseName - Name of the exercise
   * @param {number} params.currentKg - Current working weight in kg
   * @param {Array<{ done: boolean, rpe?: 'Fácil'|'Justo'|'Al límite', kg?: number, reps?: number }>} params.sets - Logged sets
   * @returns {{
   *   recommendationText: string,
   *   nextWeightKg: number,
   *   action: 'increase' | 'maintain' | 'none'
   * }}
   */
  static evaluateProgression({ exerciseName, currentKg, sets = [] }) {
    const validKg = parseFloat(currentKg) || 0;
    const completedSets = sets.filter(s => s && s.done && s.rpe);

    if (completedSets.length === 0) {
      const suggested = Math.round((validKg + Math.max(2.5, validKg * 0.04)) * 2) / 2;
      return {
        recommendationText: '',
        nextWeightKg: suggested,
        action: 'none'
      };
    }

    // If ALL completed sets were perceived as "Fácil", trigger progressive overload
    if (completedSets.every(s => s.rpe === 'Fácil')) {
      const step = Math.max(2.5, validKg * 0.05);
      const nextWeight = Math.round((validKg + step) * 2) / 2;
      return {
        recommendationText: `Marcaste todas las series como fáciles. La próxima sesión sube a ${nextWeight} kg.`,
        nextWeightKg: nextWeight,
        action: 'increase'
      };
    }

    // If ANY set reached the absolute limit ("Al límite"), maintain weight and push reps
    if (completedSets.some(s => s.rpe === 'Al límite')) {
      return {
        recommendationText: `Llegaste al límite. Mantén ${validKg} kg la próxima y busca una repetición más antes de subir.`,
        nextWeightKg: validKg,
        action: 'maintain'
      };
    }

    // Standard baseline increment
    const nextWeight = Math.round((validKg + Math.max(2.5, validKg * 0.025)) * 2) / 2;
    return {
      recommendationText: `Buen ritmo constante. Próximo objetivo: ${nextWeight} kg.`,
      nextWeightKg: nextWeight,
      action: 'increase'
    };
  }
}

if (typeof window !== 'undefined') {
  window.ProgressiveOverloadService = ProgressiveOverloadService;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = ProgressiveOverloadService;
}

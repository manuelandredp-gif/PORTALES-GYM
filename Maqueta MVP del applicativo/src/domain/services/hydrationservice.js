/**
 * HydrationService - Domain Service
 * Manages daily water intake calculations, percentages, and environmental hydration tips.
 */

class HydrationService {
  static DEFAULT_GOAL_ML = 3000;
  static MAX_SAFE_INTAKE_ML = 6000;

  /**
   * Add volume to current water log
   * @param {number} currentMl
   * @param {number} deltaMl
   * @returns {number}
   */
  static addWater(currentMl, deltaMl) {
    const curr = Math.max(0, parseInt(currentMl, 10) || 0);
    const delta = parseInt(deltaMl, 10) || 0;
    return Math.min(this.MAX_SAFE_INTAKE_ML, Math.max(0, curr + delta));
  }

  /**
   * Calculate hydration percentage
   * @param {number} currentMl
   * @param {number} goalMl
   * @returns {number} 0-100+
   */
  static calculatePercentage(currentMl, goalMl = this.DEFAULT_GOAL_ML) {
    const curr = Math.max(0, parseInt(currentMl, 10) || 0);
    const goal = Math.max(1, parseInt(goalMl, 10) || this.DEFAULT_GOAL_ML);
    return Math.min(100, Math.round((curr / goal) * 100));
  }

  /**
   * Contextual fitness hydration advice for Tacna dry desert climate
   */
  static getLocalHydrationAdvice() {
    return 'En el clima seco de Tacna, tomar 500 ml de agua 30 minutos antes de tu entrenamiento en Portales Gym previene calambres y mejora la fuerza de empuje en un 12%.';
  }
}

if (typeof window !== 'undefined') {
  window.HydrationService = HydrationService;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = HydrationService;
}

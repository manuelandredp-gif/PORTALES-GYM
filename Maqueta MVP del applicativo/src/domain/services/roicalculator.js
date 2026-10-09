/**
 * RoiCalculator - Domain Service
 * Retorno de inversión del primer año para Portales Gym: cada socio retenido en el mes m
 * aporta su cuota durante los meses que le quedan al año (tope: meses que permanece).
 * Función pura; extraída del simulador interactivo de la propuesta ejecutiva.
 */

class RoiCalculator {
  /** S/ 500 implementación + S/ 240 único + 12 × S/ 200 de mantenimiento. */
  static COST_YEAR_1 = 3140;
  static MONTHS_IN_YEAR = 12;

  /**
   * @param {Object} params
   * @param {number} params.fee - Cuota mensual promedio (S/)
   * @param {number} params.retainedPerMonth - Socios retenidos cada mes
   * @param {number} params.monthsPerRetained - Meses promedio que permanece un socio retenido
   * @returns {{ recoveredYear1: number, costYear1: number, netProfit: number, roiPct: number, isProfitable: boolean }}
   */
  static calculate({ fee, retainedPerMonth, monthsPerRetained }) {
    const monthlyFee = parseInt(fee, 10) || 0;
    const retained = parseInt(retainedPerMonth, 10) || 0;
    const stay = parseInt(monthsPerRetained, 10) || 0;

    let billableMonths = 0;
    for (let m = 1; m <= this.MONTHS_IN_YEAR; m++) {
      billableMonths += Math.min(this.MONTHS_IN_YEAR - m + 1, stay);
    }

    const recoveredYear1 = billableMonths * monthlyFee * retained;
    const netProfit = recoveredYear1 - this.COST_YEAR_1;
    const roiPct = Math.round((netProfit / this.COST_YEAR_1) * 100);

    return {
      recoveredYear1,
      costYear1: this.COST_YEAR_1,
      netProfit,
      roiPct,
      isProfitable: netProfit > 0
    };
  }
}

if (typeof window !== 'undefined') {
  window.RoiCalculator = RoiCalculator;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = RoiCalculator;
}

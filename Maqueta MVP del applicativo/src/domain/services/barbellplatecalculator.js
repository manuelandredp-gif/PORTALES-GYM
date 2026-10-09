/**
 * BarbellPlateCalculator - Domain Service
 * Solves optimal distribution of Olympic barbell weight plates per sleeve.
 */

class BarbellPlateCalculator {
  static BARBELL_WEIGHT_KG = 20;
  static AVAILABLE_PLATES_KG = [25, 20, 15, 10, 5, 2.5, 1.25];

  /**
   * Determine plate stack required per side for a given total barbell load.
   * @param {number} totalKg - Total weight including the 20kg bar
   * @returns {{
   *   platesPerSide: Array<{ plate: number, count: number, color: string, stack: number[] }>,
   *   remainderKg: number,
   *   message: string,
   *   isOnlyBar: boolean
   * }}
   */
  static calculate(totalKg) {
    const total = parseFloat(totalKg);

    if (isNaN(total) || total < this.BARBELL_WEIGHT_KG) {
      return {
        platesPerSide: [],
        remainderKg: 0,
        message: `Solo la barra de ${this.BARBELL_WEIGHT_KG} kg.`,
        isOnlyBar: true
      };
    }

    if (total === this.BARBELL_WEIGHT_KG) {
      return {
        platesPerSide: [],
        remainderKg: 0,
        message: `Solo la barra olímpica de ${this.BARBELL_WEIGHT_KG} kg.`,
        isOnlyBar: true
      };
    }

    let perSide = (total - this.BARBELL_WEIGHT_KG) / 2;
    const platesPerSide = [];

    for (const plate of this.AVAILABLE_PLATES_KG) {
      let count = 0;
      while (perSide >= plate - 0.001) {
        perSide = parseFloat((perSide - plate).toFixed(3));
        count++;
      }

      if (count > 0) {
        const color = plate >= 20 ? '#F2D307' : plate >= 10 ? '#38E1FF' : '#8a8a90';
        // Virtual height stack representation
        const stack = Array.from({ length: count }, () => Math.round(38 + plate * 2.6));
        platesPerSide.push({ plate, count, color, stack, p: plate, n: count, c: color });
      }
    }

    const remainderTotal = parseFloat((perSide * 2).toFixed(2));
    const message = remainderTotal > 0.01
      ? `Sobran ${remainderTotal} kg: ajusta al disco más cercano.`
      : `Barra de ${this.BARBELL_WEIGHT_KG} kg + estos discos por lado:`;

    return {
      platesPerSide,
      remainderKg: remainderTotal,
      message,
      isOnlyBar: false
    };
  }
}

if (typeof window !== 'undefined') {
  window.BarbellPlateCalculator = BarbellPlateCalculator;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = BarbellPlateCalculator;
}

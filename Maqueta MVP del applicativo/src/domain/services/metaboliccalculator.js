/**
 * MetabolicCalculator - Domain Service
 * Encapsulates physiological calculations (BMR, TDEE, Calorie targets and Macronutrient distribution)
 * Grounded in Mifflin-St Jeor / Harris-Benedict formulas.
 */

class MetabolicCalculator {
  /**
   * Activity multipliers for physical activity outside the gym
   */
  static ACTIVITY_MULTIPLIERS = {
    1: 1.2,    // Sedentary (office / sitting)
    2: 1.375,  // Lightly active (light walking / moving)
    3: 1.55    // Active (standing / physical work)
  };

  /**
   * Caloric objective adjustment multipliers
   */
  static GOAL_MULTIPLIERS = {
    grasa: 0.80,       // 20% caloric deficit for fat loss
    musculo: 1.12,     // 12% controlled caloric surplus for muscle gain
    mantener: 1.00,    // Maintenance calories (recomposition)
    rendimiento: 1.00, // Athletic performance
    salud: 1.00        // General health
  };

  /**
   * Calculate Basal Metabolic Rate (BMR)
   * @param {Object} params
   * @param {number} params.peso - Weight in kg
   * @param {number} params.talla - Height in cm
   * @param {number} params.edad - Age in years
   * @param {'M'|'F'} params.sexo - Biological sex ('M' or 'F')
   * @returns {number} BMR in kcal
   */
  static calculateBMR({ peso, talla, edad, sexo }) {
    const w = parseFloat(peso);
    const h = parseFloat(talla);
    const a = parseFloat(edad);

    if (isNaN(w) || w <= 0) throw new Error('El peso debe ser un número positivo');
    if (isNaN(h) || h <= 0) throw new Error('La talla debe ser un número positivo');
    if (isNaN(a) || a <= 0) throw new Error('La edad debe ser un número positivo');

    const sexOffset = sexo === 'M' ? 5 : -161;
    const bmr = 10 * w + 6.25 * h - 5 * a + sexOffset;
    return Math.round(bmr);
  }

  /**
   * Calculate full nutrition plan (Kcal target and P/C/G macros in grams)
   * @param {Object} params
   * @param {number} params.peso - Weight in kg
   * @param {number} params.talla - Height in cm
   * @param {number} params.edad - Age in years
   * @param {'M'|'F'} params.sexo - Biological sex
   * @param {number} params.act - Activity level (1, 2, or 3)
   * @param {string} params.goal - Fitness goal ('grasa', 'musculo', 'mantener', etc.)
   * @returns {{ kcal: number, p: number, c: number, g: number, bmr: number, factor: number }}
   */
  static calculatePlan({ peso, talla, edad, sexo, act = 2, goal = 'grasa' }) {
    const w = parseFloat(peso);
    const bmr = this.calculateBMR({ peso, talla, edad, sexo });
    const factor = this.ACTIVITY_MULTIPLIERS[act] || 1.375;
    const goalMult = this.GOAL_MULTIPLIERS[goal] || 1.0;

    // Target calories rounded to the nearest 10
    const rawTdee = bmr * factor * goalMult;
    const kcal = Math.round(rawTdee / 10) * 10;

    // Macronutrient targets:
    // Protein: 2.0 g/kg in deficit (preserve lean mass), 1.8 g/kg in surplus
    const proteinRatio = goal === 'grasa' ? 2.0 : 1.8;
    const p = Math.round(w * proteinRatio);

    // Fats: 0.75 g/kg of bodyweight
    const g = Math.round(w * 0.75);

    // Carbohydrates: Remaining calories / 4 (4 kcal per gram of carbs/protein, 9 kcal per gram of fat)
    const caloriesUsed = (p * 4) + (g * 9);
    const c = Math.max(0, Math.round((kcal - caloriesUsed) / 4));

    return {
      kcal,
      p,
      c,
      g,
      bmr,
      factor
    };
  }
}

if (typeof window !== 'undefined') {
  window.MetabolicCalculator = MetabolicCalculator;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = MetabolicCalculator;
}

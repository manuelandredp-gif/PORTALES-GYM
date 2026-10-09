/**
 * Macros - Value Object
 * Enforces non-negative values and calculates caloric sum.
 */

class Macros {
  constructor({ p, c, g }) {
    const protein = Math.max(0, parseInt(p, 10) || 0);
    const carbs = Math.max(0, parseInt(c, 10) || 0);
    const fats = Math.max(0, parseInt(g, 10) || 0);

    this._p = protein;
    this._c = carbs;
    this._g = fats;
    Object.freeze(this);
  }

  get p() { return this._p; }
  get c() { return this._c; }
  get g() { return this._g; }

  get totalCalories() {
    return (this._p * 4) + (this._c * 4) + (this._g * 9);
  }

  format() {
    return `P ${this._p}g · C ${this._c}g · G ${this._g}g`;
  }

  toString() {
    return this.format();
  }
}

module.exports = Macros;

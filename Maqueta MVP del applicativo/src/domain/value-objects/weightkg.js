/**
 * WeightKg - Value Object
 * Enforces biological invariant bounds and formatting for bodyweight or gym weight.
 */

class WeightKg {
  static MIN_KG = 20;
  static MAX_KG = 400;

  constructor(value) {
    const num = parseFloat(value);
    if (isNaN(num)) {
      throw new Error(`El peso debe ser un número válido. Recibido: ${value}`);
    }
    if (num < WeightKg.MIN_KG || num > WeightKg.MAX_KG) {
      throw new Error(`El peso debe estar comprendido entre ${WeightKg.MIN_KG} kg y ${WeightKg.MAX_KG} kg.`);
    }
    this._value = parseFloat(num.toFixed(2));
    Object.freeze(this);
  }

  get value() {
    return this._value;
  }

  format() {
    return `${this._value.toFixed(1)} kg`;
  }

  toString() {
    return this.format();
  }

  equals(other) {
    return other instanceof WeightKg && this._value === other.value;
  }
}

module.exports = WeightKg;

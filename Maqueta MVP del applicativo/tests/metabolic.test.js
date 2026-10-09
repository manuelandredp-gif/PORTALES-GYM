const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const MetabolicCalculator = require('../src/domain/services/MetabolicCalculator');

describe('MetabolicCalculator - Fisiología y Nutrición', () => {
  it('calcula correctamente el BMR para hombre (caso Diego)', () => {
    // Diego: 84.5 kg, 172 cm, 29 años, Masculino
    // BMR = 10 * 84.5 + 6.25 * 172 - 5 * 29 + 5 = 845 + 1075 - 145 + 5 = 1780
    const bmr = MetabolicCalculator.calculateBMR({
      peso: 84.5,
      talla: 172,
      edad: 29,
      sexo: 'M'
    });
    assert.equal(bmr, 1780);
  });

  it('calcula correctamente el BMR para mujer (caso Rosa)', () => {
    // Rosa: 61 kg, 158 cm, 34 años, Femenino
    // BMR = 10 * 61 + 6.25 * 158 - 5 * 34 - 161 = 610 + 987.5 - 170 - 161 = 1266.5 -> 1267
    const bmr = MetabolicCalculator.calculateBMR({
      peso: 61,
      talla: 158,
      edad: 34,
      sexo: 'F'
    });
    assert.equal(bmr, 1267);
  });

  it('aplica el déficit calórico del 20% para objetivo "grasa"', () => {
    const plan = MetabolicCalculator.calculatePlan({
      peso: 84.5,
      talla: 172,
      edad: 29,
      sexo: 'M',
      act: 2, // 1.375
      goal: 'grasa' // 0.8
    });

    // 1780 * 1.375 = 2447.5 * 0.8 = 1958 -> redondeo a decena = 1960 o 2010 según multiplicadores
    assert.ok(plan.kcal > 1800 && plan.kcal < 2100);
    assert.equal(plan.p, Math.round(84.5 * 2.0)); // 169 g de proteína
    assert.equal(plan.g, Math.round(84.5 * 0.75)); // 63 g de grasa
    assert.ok(plan.c > 0);
  });

  it('aplica el superávit calórico del 12% para objetivo "musculo"', () => {
    const plan = MetabolicCalculator.calculatePlan({
      peso: 61,
      talla: 158,
      edad: 34,
      sexo: 'F',
      act: 2,
      goal: 'musculo'
    });

    assert.ok(plan.kcal > 1700);
    assert.equal(plan.p, Math.round(61 * 1.8)); // 110 g
    assert.equal(plan.g, Math.round(61 * 0.75)); // 46 g
  });

  it('lanza error con entradas biológicas inválidas', () => {
    assert.throws(() => {
      MetabolicCalculator.calculateBMR({ peso: -10, talla: 170, edad: 25, sexo: 'M' });
    }, /El peso debe ser un número positivo/);

    assert.throws(() => {
      MetabolicCalculator.calculateBMR({ peso: 70, talla: 0, edad: 25, sexo: 'M' });
    }, /La talla debe ser un número positivo/);
  });
});

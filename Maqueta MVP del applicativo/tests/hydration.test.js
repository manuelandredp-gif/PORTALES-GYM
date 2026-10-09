const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const HydrationService = require('../src/domain/services/HydrationService');

describe('HydrationService - Registro de Agua', () => {
  it('incrementa correctamente el agua en vasos (250 ml) y botellas (500 ml)', () => {
    let water = 0;
    water = HydrationService.addWater(water, 250);
    assert.equal(water, 250);

    water = HydrationService.addWater(water, 500);
    assert.equal(water, 750);
  });

  it('no permite valores negativos al restar', () => {
    let water = 100;
    water = HydrationService.addWater(water, -250);
    assert.equal(water, 0);
  });

  it('calcula el porcentaje de cumplimiento sobre la meta de 3000 ml', () => {
    const pct = HydrationService.calculatePercentage(2250, 3000);
    assert.equal(pct, 75);
  });

  it('no excede el 100% de la barra visual básica', () => {
    const pct = HydrationService.calculatePercentage(3500, 3000);
    assert.equal(pct, 100);
  });
});

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const BarbellPlateCalculator = require('../src/domain/services/BarbellPlateCalculator');

describe('BarbellPlateCalculator - Distribución de Carga en Barra Olímpica', () => {
  it('identifica cuando solo se usa la barra de 20 kg', () => {
    const res = BarbellPlateCalculator.calculate(20);
    assert.equal(res.isOnlyBar, true);
    assert.equal(res.platesPerSide.length, 0);
    assert.match(res.message, /Solo la barra/);
  });

  it('calcula la carga correcta para 60 kg (20 kg por lado -> 1 disco de 20 kg)', () => {
    // 60 kg total: barra 20kg + 40kg en discos = 20kg por lado
    const res = BarbellPlateCalculator.calculate(60);
    assert.equal(res.isOnlyBar, false);
    assert.equal(res.platesPerSide.length, 1);
    assert.equal(res.platesPerSide[0].plate, 20);
    assert.equal(res.platesPerSide[0].count, 1);
    assert.equal(res.platesPerSide[0].color, '#F2D307'); // Oro
    assert.equal(res.remainderKg, 0);
  });

  it('calcula la carga correcta para 140 kg en prensa (60 kg por lado -> 2x25kg + 1x10kg)', () => {
    // 140 kg total: barra 20kg + 120kg en discos = 60kg por lado
    // 60kg = 25kg * 2 (50kg) + 10kg * 1 (10kg)
    const res = BarbellPlateCalculator.calculate(140);
    assert.equal(res.isOnlyBar, false);
    assert.equal(res.remainderKg, 0);

    const plate25 = res.platesPerSide.find(p => p.plate === 25);
    const plate10 = res.platesPerSide.find(p => p.plate === 10);

    assert.ok(plate25);
    assert.equal(plate25.count, 2);
    assert.equal(plate25.color, '#F2D307');

    assert.ok(plate10);
    assert.equal(plate10.count, 1);
    assert.equal(plate10.color, '#38E1FF'); // Cyan
  });

  it('detecta pesos con fracciones imposibles y notifica sobrante', () => {
    // 61 kg total: 20kg bar + 41kg -> 20.5kg per side (20kg + 0.5kg leftover)
    const res = BarbellPlateCalculator.calculate(61);
    assert.ok(res.remainderKg > 0);
    assert.match(res.message, /Sobran/);
  });
});

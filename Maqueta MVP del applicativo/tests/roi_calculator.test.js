const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const RoiCalculator = require('../src/domain/services/RoiCalculator');

// Valores de caracterización: calculados con la fórmula inline original de la propuesta
// (sum_{m=1..12} min(13 - m, meses) × cuota × retenidos; coste fijo S/ 3 140).
describe('RoiCalculator - Retorno de inversión año 1', () => {
  it('escenario por defecto del simulador (S/ 100, 2 socios/mes, 6 meses)', () => {
    const r = RoiCalculator.calculate({ fee: 100, retainedPerMonth: 2, monthsPerRetained: 6 });
    assert.equal(r.recoveredYear1, 11400); // 57 meses facturables × 100 × 2
    assert.equal(r.costYear1, 3140);
    assert.equal(r.netProfit, 8260);
    assert.equal(r.roiPct, 263);
    assert.equal(r.isProfitable, true);
  });

  it('permanencia de 12 meses factura los 78 meses-socio del año', () => {
    const r = RoiCalculator.calculate({ fee: 160, retainedPerMonth: 10, monthsPerRetained: 12 });
    assert.equal(r.recoveredYear1, 124800);
    assert.equal(r.netProfit, 121660);
    assert.equal(r.roiPct, 3875);
  });

  it('parámetros mínimos no alcanzan el punto de equilibrio', () => {
    const r = RoiCalculator.calculate({ fee: 60, retainedPerMonth: 1, monthsPerRetained: 3 });
    assert.equal(r.recoveredYear1, 1980); // 33 × 60 × 1
    assert.equal(r.netProfit, -1160);
    assert.equal(r.roiPct, -37);
    assert.equal(r.isProfitable, false);
  });

  it('acepta valores en texto, como los devuelve un <input type=range>', () => {
    const r = RoiCalculator.calculate({ fee: '100', retainedPerMonth: '2', monthsPerRetained: '6' });
    assert.equal(r.netProfit, 8260);
  });
});

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const WeightKg = require('../src/domain/value-objects/WeightKg');
const Macros = require('../src/domain/value-objects/Macros');
const MemberCode = require('../src/domain/value-objects/MemberCode');

describe('Value Objects - Invariantes de Dominio', () => {
  describe('WeightKg', () => {
    it('acepta pesos biológicamente viables', () => {
      const w = new WeightKg(84.5);
      assert.equal(w.value, 84.5);
      assert.equal(w.format(), '84.5 kg');
    });

    it('rechaza pesos inferiores al límite seguro (20 kg)', () => {
      assert.throws(() => new WeightKg(15), /comprendido entre 20 kg y 400 kg/);
    });

    it('rechaza pesos superiores a 400 kg', () => {
      assert.throws(() => new WeightKg(450), /comprendido entre 20 kg y 400 kg/);
    });
  });

  describe('Macros', () => {
    it('calcula la suma calórica exacta (4*P + 4*C + 9*G)', () => {
      const m = new Macros({ p: 170, c: 180, g: 62 });
      // 170*4 = 680, 180*4 = 720, 62*9 = 558 -> 680 + 720 + 558 = 1958 kcal
      assert.equal(m.totalCalories, 1958);
      assert.equal(m.format(), 'P 170g · C 180g · G 62g');
    });
  });

  describe('MemberCode', () => {
    it('normaliza y formatea el carné para el torniquete', () => {
      const c1 = new MemberCode('PG 01 428');
      assert.equal(c1.format(), 'PG · 01 · 428');

      const c2 = new MemberCode('pg-01-428');
      assert.equal(c2.format(), 'PG · 01 · 428');
    });

    it('rechaza códigos con formato inválido', () => {
      assert.throws(() => new MemberCode('INVALID-CODE'), /Código de socio no válido/);
    });
  });
});

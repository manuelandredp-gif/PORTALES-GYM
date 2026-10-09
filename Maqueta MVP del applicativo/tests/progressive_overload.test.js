const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const ProgressiveOverloadService = require('../src/domain/services/ProgressiveOverloadService');

describe('ProgressiveOverloadService - Sobrecarga Progresiva RPE', () => {
  it('recomienda incremento de carga cuando todas las series fueron marcadas como "Fácil"', () => {
    const res = ProgressiveOverloadService.evaluateProgression({
      exerciseName: 'Bench Press (Barbell)',
      currentKg: 60,
      sets: [
        { done: true, rpe: 'Fácil' },
        { done: true, rpe: 'Fácil' },
        { done: true, rpe: 'Fácil' }
      ]
    });

    assert.equal(res.action, 'increase');
    assert.ok(res.nextWeightKg > 60);
    assert.match(res.recommendationText, /sube a/);
  });

  it('recomienda mantener la carga cuando alguna serie llegó "Al límite"', () => {
    const res = ProgressiveOverloadService.evaluateProgression({
      exerciseName: 'Leg Press (Machine)',
      currentKg: 140,
      sets: [
        { done: true, rpe: 'Justo' },
        { done: true, rpe: 'Al límite' },
        { done: true, rpe: 'Al límite' }
      ]
    });

    assert.equal(res.action, 'maintain');
    assert.equal(res.nextWeightKg, 140);
    assert.match(res.recommendationText, /Llegaste al límite/);
  });
});

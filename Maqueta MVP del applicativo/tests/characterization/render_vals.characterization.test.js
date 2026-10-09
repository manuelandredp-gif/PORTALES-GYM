/**
 * Characterization: renderVals() (login + 14 pasos del onboarding × Diego/Rosa).
 * Compara la proyección actual contra tests/characterization/__golden__/render_vals.golden.json.
 * Si falla, o se rompió algo o el cambio es intencional: en ese caso se regenera el golden
 * con scripts/capture_render_vals_golden.js y se revisa el diff en el PR.
 */
const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const path = require('path');
const { loadComponentClass, disposeComponent } = require('../helpers/dc-harness');
const { buildScenarios, projectRenderVals, STEPS } = require('./render_vals.projection');

const golden = require(path.join(__dirname, '__golden__', 'render_vals.golden.json'));

describe('Characterization: renderVals() golden master', () => {
  let scenarios;

  before(() => {
    scenarios = buildScenarios(loadComponentClass());
  });

  after(() => {
    Object.values(scenarios).forEach(({ comp }) => disposeComponent(comp));
  });

  it('cubre login + 14 pasos × 2 personas (29 escenarios)', () => {
    assert.equal(Object.keys(scenarios).length, 1 + STEPS.length * 2);
    assert.deepEqual(Object.keys(scenarios).sort(), Object.keys(golden).sort());
  });

  it('renderVals() no lanza y resuelve el plan con MetabolicCalculator', () => {
    const { vals } = scenarios['login'];
    assert.equal(vals.isLogin, true);
    assert.equal(typeof vals.kcal, 'number');
    assert.ok(vals.kcal > 0, 'plan() debe devolver kcal > 0 incluso en login');
    assert.equal(typeof vals.liveBmr, 'number');
  });

  for (const name of Object.keys(golden)) {
    it(`escenario ${name} coincide con el golden master`, () => {
      assert.deepEqual(projectRenderVals(scenarios[name].vals), golden[name]);
    });
  }
});

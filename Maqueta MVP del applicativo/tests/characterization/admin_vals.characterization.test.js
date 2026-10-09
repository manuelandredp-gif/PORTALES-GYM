/**
 * Characterization: renderVals() del panel admin (11 escenarios).
 * Compara contra tests/characterization/__golden__/admin_vals.golden.json.
 * Si falla, o se rompió algo o el cambio es intencional: en ese caso se regenera el golden
 * con scripts/capture_admin_vals_golden.js y se revisa el diff en el PR.
 */
const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const path = require('path');
const { loadComponentClass, disposeComponent } = require('../helpers/dc-harness');
const { SCENARIOS, projectScenario } = require('./admin_vals.projection');
const AdminDataRepository = require('../../src/infrastructure/api/AdminDataRepository');

const golden = require(path.join(__dirname, '__golden__', 'admin_vals.golden.json'));

describe('Characterization: panel admin renderVals() golden master', () => {
  let CompClass;
  let data;
  const created = [];

  before(() => {
    CompClass = loadComponentClass('project/Portales Gym Admin.dc.html');
    data = AdminDataRepository.fromFiles();
  });
  after(() => created.forEach(c => { disposeComponent(c); clearTimeout(c._t); }));

  it('el golden cubre todos los escenarios declarados', () => {
    assert.deepEqual(Object.keys(golden).sort(), Object.keys(SCENARIOS).sort());
  });

  it('el composition root inline del Admin tiene como máximo 10 líneas de código', () => {
    const fs = require('fs');
    const html = fs.readFileSync(path.join(__dirname, '..', '..', 'project', 'Portales Gym Admin.dc.html'), 'utf8');
    const m = html.match(/data-dc-script[^>]*>([\s\S]*?)<\/script>/);
    const codeLines = m[1].split('\n').filter(l => l.trim() && !l.trim().startsWith('//'));
    assert.ok(codeLines.length <= 10, `composition root con ${codeLines.length} líneas de código`);
  });

  it('antes de cargar los datos renderVals() no lanza y deja las listas vacías', () => {
    const comp = new CompClass();
    created.push(comp);
    const vals = comp.renderVals();
    assert.equal(vals.vPanel, true);
    assert.deepEqual(vals.members, []);
    assert.deepEqual(vals.nav, []);
  });

  for (const [name, patch] of Object.entries(SCENARIOS)) {
    it(`escenario ${name} coincide con el golden master`, () => {
      const comp = new CompClass();
      created.push(comp);
      assert.deepEqual(projectScenario(comp, patch, data), golden[name]);
    });
  }
});

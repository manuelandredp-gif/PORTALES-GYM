/**
 * capture_admin_vals_golden — escribe el golden master del renderVals() del panel admin.
 * Uso: node scripts/capture_admin_vals_golden.js
 * Solo se vuelve a ejecutar cuando un cambio de comportamiento es INTENCIONAL y revisado.
 */
const fs = require('fs');
const path = require('path');
const { loadComponentClass, disposeComponent } = require('../tests/helpers/dc-harness');
const { SCENARIOS, projectScenario } = require('../tests/characterization/admin_vals.projection');
const AdminDataRepository = require('../src/infrastructure/api/AdminDataRepository');

const OUT = path.resolve(__dirname, '..', 'tests', 'characterization', '__golden__', 'admin_vals.golden.json');

const CompClass = loadComponentClass('project/Portales Gym Admin.dc.html');
const data = AdminDataRepository.fromFiles();
const golden = {};
for (const [name, patch] of Object.entries(SCENARIOS)) {
  const comp = new CompClass();
  golden[name] = projectScenario(comp, patch, data);
  disposeComponent(comp);
  clearTimeout(comp._t);
}

fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, JSON.stringify(golden, null, 2) + '\n', 'utf8');
console.log(`Golden master admin escrito: ${Object.keys(golden).length} escenarios → ${path.relative(process.cwd(), OUT)}`);

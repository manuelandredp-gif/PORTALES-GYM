/**
 * capture_render_vals_golden — escribe el golden master de renderVals().
 * Uso: node scripts/capture_render_vals_golden.js
 * Solo se vuelve a ejecutar cuando un cambio de comportamiento es INTENCIONAL y revisado.
 */
const fs = require('fs');
const path = require('path');
const { loadComponentClass, disposeComponent } = require('../tests/helpers/dc-harness');
const { buildScenarios, projectRenderVals } = require('../tests/characterization/render_vals.projection');

const OUT = path.resolve(__dirname, '..', 'tests', 'characterization', '__golden__', 'render_vals.golden.json');

const CompClass = loadComponentClass();
const scenarios = buildScenarios(CompClass);
const golden = {};
for (const [name, { comp, vals }] of Object.entries(scenarios)) {
  golden[name] = projectRenderVals(vals);
  disposeComponent(comp);
}

fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, JSON.stringify(golden, null, 2) + '\n', 'utf8');
console.log(`Golden master escrito: ${Object.keys(golden).length} escenarios → ${path.relative(process.cwd(), OUT)}`);

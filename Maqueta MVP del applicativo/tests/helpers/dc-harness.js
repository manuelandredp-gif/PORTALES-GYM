/**
 * dc-harness — carga la clase Component embebida en un .dc.html dentro de Node.
 * Responsabilidad única: reproducir el entorno mínimo que el runtime dc le da al componente
 * (DCLogic, React.createElement, window/document stubs, servicios de dominio y datos).
 */
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..', '..');

function extractDcScript(htmlPath) {
  const content = fs.readFileSync(htmlPath, 'utf8');
  const startTag = '<script type="text/x-dc" data-dc-script';
  const startIndex = content.indexOf(startTag);
  if (startIndex === -1) throw new Error(`No hay <script data-dc-script> en ${htmlPath}`);
  const codeStart = content.indexOf('>', startIndex) + 1;
  const codeEnd = content.indexOf('</script>', codeStart);
  return content.substring(codeStart, codeEnd).trim();
}

function installGlobals() {
  global.DCLogic = class {
    constructor() {
      this.state = {};
      this.props = { accent: '#F2D307' };
    }
    setState(patch) {
      Object.assign(this.state, typeof patch === 'function' ? patch(this.state) : patch);
    }
  };
  const gymData = require(path.join(ROOT, 'project/data/gymData.js'));
  global._GD = gymData;
  global.PortalesGymData = gymData;
  global.MetabolicCalculator = require(path.join(ROOT, 'src/domain/services/MetabolicCalculator.js'));
  global.BarbellPlateCalculator = require(path.join(ROOT, 'src/domain/services/BarbellPlateCalculator.js'));
  global.HydrationService = require(path.join(ROOT, 'src/domain/services/HydrationService.js'));
  global.ProgressiveOverloadService = require(path.join(ROOT, 'src/domain/services/ProgressiveOverloadService.js'));
  global.React = { createElement: (tag, props, ...children) => ({ tag, props, children }) };
  global.window = {
    PortalesGymData: gymData,
    localStorage: { getItem: () => null, setItem: () => null }
  };
  global.document = { addEventListener: () => {}, removeEventListener: () => {} };
  global.requestAnimationFrame = (fn) => setTimeout(fn, 16);
  global.cancelAnimationFrame = (id) => clearTimeout(id);
}

/** Módulos que el composition root del panel admin espera como globales (classic scripts). */
const ADMIN_GLOBALS = {
  OccupancyService: 'src/domain/services/OccupancyService.js',
  MemberAdherenceService: 'src/domain/services/MemberAdherenceService.js',
  NoticeAudienceService: 'src/domain/services/NoticeAudienceService.js',
  QrPatternPreview: 'src/presentation/view-models/admin/QrPatternPreview.js',
  ToastController: 'src/presentation/controllers/ToastController.js',
  AdminDataRepository: 'src/infrastructure/api/AdminDataRepository.js',
  AdminState: 'src/presentation/view-models/admin/AdminState.js',
  AdminNavViewModel: 'src/presentation/view-models/admin/AdminNavViewModel.js',
  PanelViewModel: 'src/presentation/view-models/admin/PanelViewModel.js',
  MembersViewModel: 'src/presentation/view-models/admin/MembersViewModel.js',
  MachinesViewModel: 'src/presentation/view-models/admin/MachinesViewModel.js',
  NoticesAdminViewModel: 'src/presentation/view-models/admin/NoticesAdminViewModel.js',
  RetentionViewModel: 'src/presentation/view-models/admin/RetentionViewModel.js',
  AdminViewModel: 'src/presentation/view-models/admin/AdminViewModel.js'
};

function installAdminGlobals() {
  for (const [name, rel] of Object.entries(ADMIN_GLOBALS)) {
    global[name] = require(path.join(ROOT, rel));
  }
}

/** Devuelve la clase Component del .dc.html indicado (por defecto, la app del socio). */
function loadComponentClass(relativeHtmlPath = 'project/Portales Gym 2026.dc.html') {
  installGlobals();
  if (/Admin/.test(relativeHtmlPath)) installAdminGlobals();
  const rawScript = extractDcScript(path.join(ROOT, relativeHtmlPath));
  const factory = new Function(rawScript + '\nreturn Component;');
  return factory();
}

/** Libera los timers que appVals()/say()/tick() dejan vivos para que el proceso termine. */
function disposeComponent(comp) {
  if (!comp) return;
  clearInterval(comp._ti);
  clearTimeout(comp._t2);
  clearTimeout(comp._g);
  clearTimeout(comp._fs);
  cancelAnimationFrame(comp._raf);
}

module.exports = { loadComponentClass, disposeComponent, extractDcScript };

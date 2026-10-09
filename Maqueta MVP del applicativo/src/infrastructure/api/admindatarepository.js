/**
 * AdminDataRepository - Infrastructure
 * Carga los datasets del panel admin (src/infrastructure/data/admin/*.json).
 * En navegador los pide por fetch relativo al documento; en Node los lee del disco (tests/scripts).
 */
class AdminDataRepository {
  static FILES = ['dashboard', 'members', 'machines', 'risk', 'hours', 'notices', 'notice-options'];
  static DEFAULT_BASE = '../src/infrastructure/data/admin/';

  /** Datos vacíos para el primer render, antes de que llegue el fetch. */
  static EMPTY = Object.freeze({
    dashboard: { audiences: { total: 0, active: 0, atRisk: 0 }, nav: [], kpis: [], dropped: [], avisoKpis: [], riskKpis: [] },
    members: [], machines: [], risk: [], hours: [], notices: [],
    'notice-options': { tipos: [], publicos: [], tipoMeta: {} }
  });

  /** @param {{ fetch?: Function, baseUrl?: string }} deps */
  constructor(deps = {}) {
    this._fetch = deps.fetch || (typeof fetch !== 'undefined' ? fetch.bind(globalThis) : null);
    this._base = deps.baseUrl || AdminDataRepository.DEFAULT_BASE;
  }

  async load() {
    const entries = await Promise.all(AdminDataRepository.FILES.map(async (name) => {
      const res = await this._fetch(this._base + name + '.json');
      if (!res.ok) throw new Error(`No se pudo cargar ${name}.json (HTTP ${res.status})`);
      return [name, await res.json()];
    }));
    return Object.fromEntries(entries);
  }

  /** Lectura síncrona desde disco (solo Node). */
  static fromFiles(dir) {
    const fs = require('fs');
    const path = require('path');
    const base = dir || path.resolve(__dirname, '..', 'data', 'admin');
    return Object.fromEntries(AdminDataRepository.FILES.map(name => [
      name, JSON.parse(fs.readFileSync(path.join(base, name + '.json'), 'utf8'))
    ]));
  }
}

if (typeof window !== 'undefined') {
  window.AdminDataRepository = AdminDataRepository;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = AdminDataRepository;
}

/**
 * admin_vals.projection — escenarios y proyección serializable del renderVals() del panel admin.
 * Responsabilidad única: definir QUÉ se captura (vistas, búsqueda, formulario de aviso).
 * Las funciones (handlers) se sustituyen por el marcador '[fn]' para poder comparar.
 */

const SCENARIOS = {
  'panel':            { view: 'panel' },
  'panel/semana':     { view: 'panel', range: 'semana' },
  'socios':           { view: 'socios' },
  'socios/q=ros':     { view: 'socios', query: 'ros' },
  'socios/q=15':      { view: 'socios', query: '15' },
  'maquinas':         { view: 'maquinas' },
  'maquinas/video':   { view: 'maquinas', vids: { 'GYM-009': true } },
  'avisos':           { view: 'avisos' },
  'avisos/nuevo':     { view: 'avisos', nuevo: true, form: { t: 'Torneo', tipo: 'promo', cupos: '12', publico: 'Solo activos' } },
  'retencion':        { view: 'retencion' },
  'toast':            { view: 'panel', toast: 'Hola' }
};

/** Reemplaza funciones por '[fn]' recursivamente; deja el resto tal cual (JSON-friendly). */
function stripFunctions(value) {
  if (typeof value === 'function') return '[fn]';
  if (Array.isArray(value)) return value.map(stripFunctions);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, stripFunctions(v)]));
  }
  return value;
}

/**
 * Aplica un escenario sobre el estado inicial del componente y devuelve la proyección.
 * `data` (opcional) se inyecta como los datasets ya cargados, sin pasar por fetch.
 */
function projectScenario(comp, patch, data) {
  if (data) comp._data = data;
  Object.assign(comp.state, patch);
  return stripFunctions(comp.renderVals());
}

module.exports = { SCENARIOS, stripFunctions, projectScenario };

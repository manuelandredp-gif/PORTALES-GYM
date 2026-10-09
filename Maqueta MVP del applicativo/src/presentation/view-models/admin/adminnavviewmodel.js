/**
 * AdminNavViewModel — navegación lateral, banderas de vista y selector de rango.
 * Responsabilidad única: estado de la navegación. Emite clases de estado; el color vive en CSS.
 */
const AdminNavViewModel = {
  RANGES: [['hoy', 'Hoy'], ['semana', 'Semana'], ['mes', 'Mes']],

  build({ state: s, data, setState }) {
    return {
      nav: data.dashboard.nav.map(n => ({
        t: n.t, badge: n.badge,
        cls: s.view === n.k ? 'is-active' : '',
        badgeCls: n.k === 'retencion' ? 'tone-warn' : '',
        pick: () => setState({ view: n.k })
      })),
      vPanel: s.view === 'panel', vSocios: s.view === 'socios', vMaquinas: s.view === 'maquinas',
      vRetencion: s.view === 'retencion', vAvisos: s.view === 'avisos',
      ranges: AdminNavViewModel.RANGES.map(([k, t]) => ({
        t, cls: s.range === k ? 'is-active' : '',
        pick: () => setState({ range: k })
      }))
    };
  }
};

if (typeof window !== 'undefined') {
  window.AdminNavViewModel = AdminNavViewModel;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = AdminNavViewModel;
}

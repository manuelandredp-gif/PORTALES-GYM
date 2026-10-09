/**
 * PanelViewModel — vista "Panel": KPIs, afluencia por hora, máquinas más escaneadas y rutinas abandonadas.
 * Responsabilidad única: traducir datos y niveles del dominio a clases/variables de presentación.
 */
const PanelViewModel = {
  TOP_MACHINES: 5,

  build({ data }) {
    const Occupancy = typeof OccupancyService !== 'undefined' ? OccupancyService : require('../../../domain/services/OccupancyService');
    const hours = data.hours;
    const maxH = hours.length ? Math.max(...hours.map(h => h.members)) : 1;
    const machines = data.machines;
    const maxScans = machines.length ? Math.max(...machines.map(m => m.scans)) : 1;

    return {
      kpis: data.dashboard.kpis.map((k, i) => ({
        t: k.t, v: k.v, d: k.d, toneCls: 'tone-' + k.tone, dToneCls: 'tone-' + k.dTone, delay: (0.05 * i).toFixed(2) + 's'
      })),
      hours: hours.map((h, i) => ({
        h: h.hour, pct: Math.round(h.members / maxH * 100),
        levelCls: 'level-' + Occupancy.level(h.members),
        delay: (0.03 * i).toFixed(2) + 's'
      })),
      topMachines: machines.slice(0, PanelViewModel.TOP_MACHINES).map(m => ({
        t: m.name, n: m.scans, pct: Math.round(m.scans / maxScans * 100)
      })),
      dropped: data.dashboard.dropped.map(d => ({ t: d.t, pct: d.pct }))
    };
  }
};

if (typeof window !== 'undefined') {
  window.PanelViewModel = PanelViewModel;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = PanelViewModel;
}

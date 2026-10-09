/**
 * RetentionViewModel — vista "Retención": KPIs de riesgo y lista de socios en riesgo.
 * Responsabilidad única: presentación del nivel de riesgo ya clasificado en los datos.
 */
const RetentionViewModel = {
  build({ data, say }) {
    return {
      riskKpis: data.dashboard.riskKpis.map(k => ({ t: k.t, v: k.v, d: k.d, toneCls: 'tone-' + k.tone })),
      atRisk: data.risk.map(r => {
        const high = r.risk === 'Alto';
        const first = r.name.split(' ')[0];
        return {
          name: r.name, note: r.note, days: r.days, risk: r.risk,
          riskCls: high ? 'risk-alto' : 'risk-medio',
          btn: high ? 'Llamar' : 'Enviar aviso',
          act: () => say(high ? 'Llamada agendada con ' + first + '.' : 'Aviso enviado a ' + first + '.')
        };
      })
    };
  }
};

if (typeof window !== 'undefined') {
  window.RetentionViewModel = RetentionViewModel;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = RetentionViewModel;
}

/**
 * NoticesAdminViewModel — vista "Avisos": KPIs, lista de avisos y formulario de nuevo aviso.
 * Responsabilidad única: presentación; audiencia y tasa de lectura vienen de NoticeAudienceService.
 */
const NoticesAdminViewModel = {
  build({ state: s, data, setState, say }) {
    const Audience = typeof NoticeAudienceService !== 'undefined' ? NoticeAudienceService : require('../../../domain/services/NoticeAudienceService');
    const options = data['notice-options'];
    const counts = data.dashboard.audiences;

    return {
      avisoKpis: data.dashboard.avisoKpis.map(k => ({ t: k.t, v: k.v, d: k.d, toneCls: 'tone-' + k.tone })),
      avisos: data.notices.map(a => {
        const borr = a.estado === 'Borrador';
        const rate = Audience.readRatePct(a.leidos, a.alcance);
        return {
          t: a.title, cuando: a.cuando, estado: a.estado,
          tipo: options.tipoLabels[a.tipo] || a.tipo, tipoCls: 'tipo-' + a.tipo,
          estadoCls: borr ? 'is-draft' : '',
          lectura: a.alcance ? rate + '%' : '—',
          pct: rate,
          inscritos: a.inscritos ? a.inscritos + ' inscritos' : '—',
          btn: borr ? 'Publicar' : 'Ver detalle',
          btnCls: borr ? 'btn-publish' : 'btn-detail',
          act: () => say(borr
            ? '"' + a.title + '" publicado: notificación enviada a ' + counts.total + ' socios.'
            : 'Detalle de "' + a.title + '".')
        };
      }),
      nuevoOpen: s.nuevo,
      openNuevo: () => setState({ nuevo: true }),
      closeNuevo: e => { if (e && e.target !== e.currentTarget) return; setState({ nuevo: false }); },
      form: s.form,
      onT: e => setState({ form: Object.assign({}, s.form, { t: e.target.value }) }),
      onCupos: e => setState({ form: Object.assign({}, s.form, { cupos: e.target.value }) }),
      tipoOpts: options.tipos.map(o => ({
        t: o.t, cls: s.form.tipo === o.k ? 'is-active' : '',
        pick: () => setState({ form: Object.assign({}, s.form, { tipo: o.k }) })
      })),
      publicoOpts: options.publicos.map(t => ({
        t, cls: s.form.publico === t ? 'is-active' : '',
        pick: () => setState({ form: Object.assign({}, s.form, { publico: t }) })
      })),
      esEvento: s.form.tipo === 'evento',
      publicar: () => {
        setState({ nuevo: false });
        say((s.form.t || 'Aviso sin título') + ': enviado a ' + Audience.audienceSize(s.form.publico, counts) + ' socios.');
      },
      guardar: () => { setState({ nuevo: false }); say('Guardado como borrador.'); }
    };
  }
};

if (typeof window !== 'undefined') {
  window.NoticesAdminViewModel = NoticesAdminViewModel;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = NoticesAdminViewModel;
}

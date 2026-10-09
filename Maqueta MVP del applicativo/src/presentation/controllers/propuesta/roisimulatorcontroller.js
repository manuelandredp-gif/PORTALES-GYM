/**
 * RoiSimulatorController — simulador interactivo de ROI de la propuesta.
 * Responsabilidad única: leer los sliders, pedir el cálculo a RoiCalculator (dominio)
 * y volcar el resultado en el DOM con textContent y clases de estado.
 * El veredicto usa dos variantes ya escritas en el HTML ([data-verdict]); aquí solo se
 * elige cuál se muestra y se rellenan sus campos ([data-field]). Sin innerHTML, sin .style.
 */
document.addEventListener('DOMContentLoaded', () => {
  const $ = (id) => document.getElementById(id);
  const sliders = {
    members: $('rng-members'), fee: $('rng-fee'), retained: $('rng-retained'), months: $('rng-months')
  };
  if (Object.values(sliders).some(el => !el)) return;

  const labels = { members: $('lbl-members'), fee: $('lbl-fee'), retained: $('lbl-retained'), months: $('lbl-months') };
  const results = { recovered: $('res-recovered'), net: $('res-net'), roi: $('res-roi') };
  const verdicts = Array.from(document.querySelectorAll('#res-verdict [data-verdict]'));
  const money = (n) => 'S/ ' + n.toLocaleString('es-PE');

  function fillVerdict(kind, values) {
    verdicts.forEach(v => {
      const active = v.dataset.verdict === kind;
      v.hidden = !active;
      if (!active) return;
      v.querySelectorAll('[data-field]').forEach(f => { f.textContent = values[f.dataset.field] ?? ''; });
    });
  }

  function paintSign(el, positive) {
    el.classList.toggle('is-positive', positive);
    el.classList.toggle('is-negative', !positive);
  }

  function render() {
    const members = parseInt(sliders.members.value, 10);
    const fee = parseInt(sliders.fee.value, 10);
    const retainedPerMonth = parseInt(sliders.retained.value, 10);
    const monthsPerRetained = parseInt(sliders.months.value, 10);

    labels.members.textContent = members + ' socios';
    labels.fee.textContent = 'S/ ' + fee + ' / mes';
    labels.retained.textContent = retainedPerMonth + ' socios / mes';
    labels.months.textContent = monthsPerRetained + ' meses';

    const r = window.RoiCalculator.calculate({ fee, retainedPerMonth, monthsPerRetained });

    results.recovered.textContent = money(r.recoveredYear1);
    results.net.textContent = (r.netProfit >= 0 ? '+ ' : '') + money(r.netProfit);
    results.roi.textContent = (r.roiPct >= 0 ? '+ ' : '') + r.roiPct + ' %';
    paintSign(results.net, r.isProfitable);
    paintSign(results.roi, r.isProfitable);

    fillVerdict(r.isProfitable ? 'favorable' : 'atencion', {
      retained: retainedPerMonth + ' socio(s) al mes',
      net: money(r.netProfit),
      roi: r.roiPct + '%'
    });
  }

  Object.values(sliders).forEach(el => el.addEventListener('input', render));
  render();
});

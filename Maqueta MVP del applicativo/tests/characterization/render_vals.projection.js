/**
 * render_vals.projection — escenarios y proyección serializable de renderVals().
 * Responsabilidad única: definir QUÉ se captura del golden master de renderVals()
 * (login + los 14 pasos del onboarding para Diego y Rosa). No carga ni compara nada.
 */

const PERSONAS = {
  diego: { who: 'diego', sexo: 'M', peso: 84.5, talla: 172, edad: 29, act: 2, pesoObj: 78,
    goal: 'grasa', level: 'De 6 meses a 2 años', dias: 4, mins: '60',
    zones: ['Espalda'], limits: ['Rodilla'], pantry: ['Pollo', 'Huevos', 'Arroz', 'Avena', 'Palta', 'Lentejas'],
    presupuesto: 'medio', cocina: 'Lo básico' },
  rosa: { who: 'rosa', sexo: 'F', peso: 61, talla: 158, edad: 34, act: 1, pesoObj: 63,
    goal: 'musculo', level: 'Nunca he entrenado', dias: 3, mins: '45',
    zones: ['Piernas'], limits: ['Nada'], pantry: ['Lentejas', 'Quinua', 'Huevos'],
    presupuesto: 'bajo', cocina: 'Nada, algo rápido' }
};

/** Los 14 pasos tal como los produce steps() con trainMode 'generada' y dietMode 'generado'. */
const STEPS = ['welcome', 'goal', 'body', 'trainMode', 'level', 'days', 'zones', 'limits',
  'dietMode', 'pantry', 'food', 'summary', 'gen', 'result'];

function applyPersona(comp, persona) {
  Object.assign(comp.state, persona, { trainMode: 'generada', dietMode: 'generado' });
}

function currentStep(vals) {
  return Object.keys(vals.q).find(k => vals.q[k]) || null;
}

/** Proyección estable (sin funciones ni elementos React) de lo que renderVals() decide. */
function projectRenderVals(vals) {
  return {
    screen: vals.isLogin ? 'login' : vals.isOb ? 'ob' : vals.isApp ? 'app' : null,
    step: currentStep(vals),
    stepNum: vals.stepNum,
    obCount: vals.obCount,
    obPct: vals.obPct,
    stepPills: vals.stepPills.map(p => p.w),
    loginLabel: vals.loginLabel,
    email: vals.email,
    liveBmr: vals.liveBmr,
    kcal: vals.kcal,
    actFactor: vals.actFactor,
    actLabel: vals.actLabel,
    adjText: vals.adjText,
    macros: vals.macros.map(m => ({ t: m.t, g: m.g, pct: m.pct })),
    goals: vals.goals.map(g => ({ t: g.t, selected: g.bg === vals.acc })),
    pantryCount: vals.pantryCount,
    pantryHint: vals.pantryHint,
    pantryLabel: vals.pantryLabel,
    pantryGroups: vals.pantryGroups.map(g => ({ cat: g.cat, n: g.items.length })),
    zonesLabel: vals.zonesLabel,
    dayLetters: vals.dayLetters.map(d => d.bg === vals.acc),
    summaryRows: vals.summaryRows.map(r => [r.k, r.v]),
    previewDay: vals.previewDay,
    previewMeals: vals.previewMeals,
    summary: vals.summary,
    genSteps: vals.genSteps.map(g => g.mark),
    genMsg: vals.genMsg,
    kcalTarget: vals.kcalTarget,
    pName: vals.pName
  };
}

/** Construye todos los escenarios: login + 14 pasos × 2 personas. */
function buildScenarios(CompClass) {
  const scenarios = {};
  const login = new CompClass();
  scenarios['login'] = { comp: login, vals: login.renderVals() };

  for (const [name, persona] of Object.entries(PERSONAS)) {
    STEPS.forEach((step, si) => {
      const comp = new CompClass();
      applyPersona(comp, persona);
      comp.state.screen = 'ob';
      comp.state.si = si;
      scenarios[`${name}/${String(si).padStart(2, '0')}-${step}`] = { comp, vals: comp.renderVals() };
    });
  }
  return scenarios;
}

module.exports = { PERSONAS, STEPS, buildScenarios, projectRenderVals };

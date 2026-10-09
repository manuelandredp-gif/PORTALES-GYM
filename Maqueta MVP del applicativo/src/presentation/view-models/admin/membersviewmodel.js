/**
 * MembersViewModel — vista "Socios": buscador y tabla de socios.
 * Responsabilidad única: filtrar por texto y emitir el nivel (clase) que da MemberAdherenceService.
 */
const MembersViewModel = {
  build({ state: s, data, setState }) {
    const Adherence = typeof MemberAdherenceService !== 'undefined' ? MemberAdherenceService : require('../../../domain/services/MemberAdherenceService');
    const q = s.query.trim().toLowerCase();

    return {
      query: s.query,
      onQuery: e => setState({ query: e.target.value }),
      members: data.members
        .filter(m => !q || m.name.toLowerCase().includes(q) || String(m.id).includes(q))
        .map(m => ({
          name: m.name, id: m.id, goal: m.goal, plan: m.plan, visit: m.visit, adh: m.adh, coach: m.coach,
          visitCls: 'recency-' + Adherence.visitRecency(m.visit),
          adhCls: 'level-' + Adherence.level(m.adh)
        }))
    };
  }
};

if (typeof window !== 'undefined') {
  window.MembersViewModel = MembersViewModel;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = MembersViewModel;
}

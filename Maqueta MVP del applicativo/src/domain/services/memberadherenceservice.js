/**
 * MemberAdherenceService - Domain Service
 * Clasifica a un socio por adherencia (% de sesiones cumplidas) y por recencia de su última visita.
 * Reglas extraídas del panel administrativo (antes vivían como ternarios de color en la vista).
 */
class MemberAdherenceService {
  static HIGH_THRESHOLD = 75;
  static MEDIUM_THRESHOLD = 50;

  /** @returns {'alta'|'media'|'baja'} */
  static level(adherencePct) {
    const adh = Number(adherencePct) || 0;
    if (adh >= this.HIGH_THRESHOLD) return 'alta';
    if (adh >= this.MEDIUM_THRESHOLD) return 'media';
    return 'baja';
  }

  /**
   * @param {string} lastVisitLabel - texto relativo ('Hoy', 'Ayer', 'Hace 9 días'…)
   * @returns {'reciente'|'alerta'|'normal'}
   */
  static visitRecency(lastVisitLabel) {
    const label = String(lastVisitLabel || '');
    if (label.includes('Hoy') || label.includes('Ayer')) return 'reciente';
    if (/9|14/.test(label)) return 'alerta';
    return 'normal';
  }
}

if (typeof window !== 'undefined') {
  window.MemberAdherenceService = MemberAdherenceService;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = MemberAdherenceService;
}

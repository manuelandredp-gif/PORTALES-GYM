/**
 * NoticeAudienceService - Domain Service
 * Avisos del gimnasio: tamaño de la audiencia según el público elegido y tasa de lectura.
 * Reglas extraídas del panel administrativo.
 */
class NoticeAudienceService {
  /**
   * @param {string} publico - 'Todos los socios' | 'Solo activos' | 'En riesgo de baja'
   * @param {{ total: number, active: number, atRisk: number }} counts
   * @returns {number}
   */
  static audienceSize(publico, counts) {
    if (publico === 'Todos los socios') return counts.total;
    if (publico === 'Solo activos') return counts.active;
    return counts.atRisk;
  }

  /** Porcentaje entero de lectura; 0 si el aviso no llegó a nadie (borrador). */
  static readRatePct(leidos, alcance) {
    const reach = Number(alcance) || 0;
    if (!reach) return 0;
    return Math.round((Number(leidos) || 0) / reach * 100);
  }
}

if (typeof window !== 'undefined') {
  window.NoticeAudienceService = NoticeAudienceService;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = NoticeAudienceService;
}

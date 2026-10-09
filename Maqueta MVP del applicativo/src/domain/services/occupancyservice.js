/**
 * OccupancyService - Domain Service
 * Clasifica la afluencia horaria del gimnasio (socios por hora) en pico / alta / baja.
 * Umbrales extraídos del panel administrativo.
 */
class OccupancyService {
  static PEAK_THRESHOLD = 50;
  static HIGH_THRESHOLD = 30;

  /** @returns {'pico'|'alta'|'baja'} */
  static level(membersInHour) {
    const n = Number(membersInHour) || 0;
    if (n > this.PEAK_THRESHOLD) return 'pico';
    if (n > this.HIGH_THRESHOLD) return 'alta';
    return 'baja';
  }
}

if (typeof window !== 'undefined') {
  window.OccupancyService = OccupancyService;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = OccupancyService;
}

/**
 * NetworkConfigClient - Infrastructure API client
 * Obtiene la configuración de red (URL de la app en la Wi-Fi local y su QR) desde /api/config.
 * Si el servidor Node no está (p. ej. servidor estático), construye un fallback con el host
 * actual: nunca una IP privada quemada.
 */
class NetworkConfigClient {
  static ENDPOINT = '/api/config';
  static DEFAULT_PORT = 3000;
  static QR_SERVICE = 'https://api.qrserver.com/v1/create-qr-code/?size=180x180&data=';

  /**
   * @param {{ fetch?: Function, location?: { hostname: string } }} deps - inyectables para tests
   */
  constructor(deps = {}) {
    this._fetch = deps.fetch || (typeof fetch !== 'undefined' ? fetch.bind(globalThis) : null);
    this._location = deps.location || (typeof location !== 'undefined' ? location : { hostname: '' });
  }

  /** Configuración de fallback cuando /api/config no responde. */
  fallback(port = NetworkConfigClient.DEFAULT_PORT) {
    const host = this._location.hostname;
    const localIp = host && host !== 'localhost' && host !== '127.0.0.1' ? host : '127.0.0.1';
    const appUrl = `http://${localIp}:${port}/app`;
    return {
      localIp,
      port,
      appUrl,
      qrUrl: NetworkConfigClient.QR_SERVICE + encodeURIComponent(appUrl),
      source: 'fallback'
    };
  }

  /** @returns {Promise<{ localIp: string, port: number, appUrl: string, qrUrl: string, source: 'api'|'fallback' }>} */
  async getConfig() {
    if (!this._fetch) return this.fallback();
    try {
      const res = await this._fetch(NetworkConfigClient.ENDPOINT);
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const cfg = await res.json();
      if (!cfg || !cfg.appUrl) throw new Error('Respuesta sin appUrl');
      return Object.assign({ source: 'api' }, cfg);
    } catch (err) {
      console.warn('[NetworkConfigClient] Fallback local:', err && err.message);
      return this.fallback();
    }
  }
}

if (typeof window !== 'undefined') {
  window.NetworkConfigClient = NetworkConfigClient;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = NetworkConfigClient;
}

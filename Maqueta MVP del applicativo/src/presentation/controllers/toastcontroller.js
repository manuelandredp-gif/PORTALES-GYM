/**
 * ToastController — mensajes efímeros ("toast") para componentes dc.
 * Responsabilidad única: escribir state.toast y vaciarlo pasado un tiempo.
 * Compartido por el panel admin y, en el PASO 6, por la app del socio.
 */
class ToastController {
  /**
   * @param {(patch: object) => void} setState
   * @param {number} durationMs
   */
  constructor(setState, durationMs = 2400) {
    this._setState = setState;
    this._ms = durationMs;
    this._timer = null;
  }

  say(message) {
    clearTimeout(this._timer);
    this._setState({ toast: message });
    this._timer = setTimeout(() => this._setState({ toast: '' }), this._ms);
  }

  dispose() {
    clearTimeout(this._timer);
  }
}

if (typeof window !== 'undefined') {
  window.ToastController = ToastController;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = ToastController;
}

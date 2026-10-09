/**
 * ViewModePreference - Infrastructure Persistence
 * Guarda la preferencia de lectura de la propuesta ('mobile' | 'a4') a través de StorageAdapter.
 * Sustituye al acceso directo a localStorage que vivía en la vista.
 */
class ViewModePreference {
  static KEY = 'propuesta_view_mode';

  constructor(storage) {
    this._storage = storage;
  }

  /** @returns {'mobile'|'a4'|null} */
  get() {
    const v = this._storage.get(ViewModePreference.KEY, null);
    return v === 'mobile' || v === 'a4' ? v : null;
  }

  /** @param {'mobile'|'a4'} mode */
  set(mode) {
    return this._storage.set(ViewModePreference.KEY, mode === 'mobile' ? 'mobile' : 'a4');
  }
}

if (typeof window !== 'undefined') {
  window.ViewModePreference = ViewModePreference;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = ViewModePreference;
}

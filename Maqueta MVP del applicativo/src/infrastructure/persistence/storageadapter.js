/**
 * StorageAdapter - Infrastructure Persistence Service
 * Provides robust, resilient key-value persistence with LocalStorage,
 * in-memory fallback for SSR/Testing, and JSON serialization.
 */

class StorageAdapter {
  constructor(namespace = 'portales_gym_v2') {
    this.namespace = namespace;
    this._memoryStore = new Map();
    this._isBrowser = typeof window !== 'undefined' && typeof window.localStorage !== 'undefined';
  }

  _getKey(key) {
    return `${this.namespace}:${key}`;
  }

  /**
   * Retrieve item from storage
   * @template T
   * @param {string} key
   * @param {T} defaultValue
   * @returns {T}
   */
  get(key, defaultValue = null) {
    const fullKey = this._getKey(key);

    if (this._isBrowser) {
      try {
        const item = window.localStorage.getItem(fullKey);
        if (item === null || item === undefined) return defaultValue;
        return JSON.parse(item);
      } catch (err) {
        console.warn(`[StorageAdapter] Error leyendo "${fullKey}":`, err);
        return defaultValue;
      }
    }

    if (this._memoryStore.has(fullKey)) {
      return this._memoryStore.get(fullKey);
    }
    return defaultValue;
  }

  /**
   * Persist item to storage
   * @param {string} key
   * @param {any} value
   * @returns {boolean} True if successfully stored
   */
  set(key, value) {
    const fullKey = this._getKey(key);

    if (this._isBrowser) {
      try {
        window.localStorage.setItem(fullKey, JSON.stringify(value));
        return true;
      } catch (err) {
        console.warn(`[StorageAdapter] Error guardando "${fullKey}":`, err);
        // LocalStorage quota might be exceeded
        return false;
      }
    }

    this._memoryStore.set(fullKey, value);
    return true;
  }

  /**
   * Remove item from storage
   * @param {string} key
   */
  remove(key) {
    const fullKey = this._getKey(key);
    if (this._isBrowser) {
      try {
        window.localStorage.removeItem(fullKey);
      } catch (err) {}
    }
    this._memoryStore.delete(fullKey);
  }

  /**
   * Clear all keys in namespace
   */
  clear() {
    if (this._isBrowser) {
      try {
        const keysToRemove = [];
        for (let i = 0; i < window.localStorage.length; i++) {
          const k = window.localStorage.key(i);
          if (k && k.startsWith(`${this.namespace}:`)) {
            keysToRemove.push(k);
          }
        }
        keysToRemove.forEach(k => window.localStorage.removeItem(k));
      } catch (err) {}
    }
    this._memoryStore.clear();
  }
}

// Export singleton instance as well as class
const defaultStorage = new StorageAdapter();
defaultStorage.StorageAdapter = StorageAdapter;

if (typeof module !== 'undefined' && module.exports) {
  module.exports = defaultStorage;
}
if (typeof window !== 'undefined') {
  window.PortalesStorage = defaultStorage;
}

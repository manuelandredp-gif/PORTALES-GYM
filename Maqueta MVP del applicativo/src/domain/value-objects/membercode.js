/**
 * MemberCode - Value Object
 * Enforces turnstile member identifier format (e.g. PG 01 428 or PG-01-428).
 */

class MemberCode {
  constructor(code) {
    if (!code || typeof code !== 'string') {
      throw new Error('El código de socio es requerido');
    }
    const clean = code.trim().toUpperCase().replace(/[\s\-_]/g, '');
    if (!/^PG\d{3,}$/i.test(clean)) {
      throw new Error(`Código de socio no válido: ${code}. Formato esperado: PG-XX-XXX`);
    }
    this._normalized = clean;
    Object.freeze(this);
  }

  get normalized() {
    return this._normalized;
  }

  format() {
    // Format as PG · 01 · 428
    const numPart = this._normalized.substring(2);
    if (numPart.length === 5) {
      return `PG · ${numPart.substring(0, 2)} · ${numPart.substring(2)}`;
    }
    return `PG · ${numPart}`;
  }

  toString() {
    return this.format();
  }
}

module.exports = MemberCode;

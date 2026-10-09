/**
 * QrPatternPreview — patrón 7×7 pseudoaleatorio que simula un código QR en el panel.
 * Responsabilidad única: decidir qué celdas están "encendidas"; el color lo pone el CSS.
 */
class QrPatternPreview {
  static SIZE = 7;

  /** @returns {boolean[]} 49 celdas, true = tinta. */
  static cells(seed) {
    const n = QrPatternPreview.SIZE;
    const out = [];
    for (let i = 0; i < n * n; i++) {
      const r = Math.floor(i / n), c = i % n;
      const corner = (r < 2 && c < 2) || (r < 2 && c > 4) || (r > 4 && c < 2);
      out.push(corner || ((seed * (i + 3) * 7919) % 11) % 2 === 0);
    }
    return out;
  }
}

if (typeof window !== 'undefined') {
  window.QrPatternPreview = QrPatternPreview;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = QrPatternPreview;
}

/**
 * PrintButtonController — botón "Imprimir PDF" de la barra ejecutiva.
 * Responsabilidad única: sustituir el onclick inline por un listener.
 */
document.addEventListener('DOMContentLoaded', () => {
  const btn = document.getElementById('printBtn');
  if (btn) btn.addEventListener('click', () => window.print());
});

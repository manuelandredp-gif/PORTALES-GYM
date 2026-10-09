/**
 * ReadingProgressController — barra de progreso de lectura de la propuesta.
 * Responsabilidad única: traducir el scroll a la variable CSS --reading-progress.
 * El ancho lo pinta styles/propuesta/toolbar.css (#reading-progress).
 */
document.addEventListener('DOMContentLoaded', () => {
  if (!document.getElementById('reading-progress')) return;
  const root = document.documentElement;

  window.addEventListener('scroll', () => {
    const total = root.scrollHeight - window.innerHeight;
    const progress = total > 0 ? (window.scrollY / total) * 100 : 0;
    // EXCEPCIÓN FIRMADA — valor dinámico que CSS no puede calcular
    // (posición de scroll en runtime); se expone como variable, no como estilo directo.
    root.style.setProperty('--reading-progress', progress + '%');
  });
});

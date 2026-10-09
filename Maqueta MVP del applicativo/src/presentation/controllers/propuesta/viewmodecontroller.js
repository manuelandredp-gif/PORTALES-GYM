/**
 * ViewModeController — alterna la propuesta entre páginas A4 y lectura móvil fluida.
 * Responsabilidad única: estado visual del toggle (clase en <body>, icono, etiqueta)
 * y su persistencia vía ViewModePreference. Sin reglas de negocio.
 */
document.addEventListener('DOMContentLoaded', () => {
  const toggleBtn = document.getElementById('toggleViewBtn');
  if (!toggleBtn) return;

  const icon = document.getElementById('viewModeIcon');
  const label = document.getElementById('viewModeLabel');
  const preference = new window.ViewModePreference(window.PortalesStorage);
  const MOBILE_BREAKPOINT_PX = 860;

  function apply(isMobile) {
    document.body.classList.toggle('mobile-reading-mode', isMobile);
    toggleBtn.classList.toggle('active', isMobile);
    if (icon) icon.textContent = isMobile ? '📄' : '📱';
    if (label) label.textContent = isMobile ? 'Vista A4' : 'Vista Móvil';
  }

  if (preference.get() === 'mobile' || window.innerWidth <= MOBILE_BREAKPOINT_PX) {
    apply(true);
  }

  toggleBtn.addEventListener('click', () => {
    const next = !document.body.classList.contains('mobile-reading-mode');
    apply(next);
    preference.set(next ? 'mobile' : 'a4');
  });
});

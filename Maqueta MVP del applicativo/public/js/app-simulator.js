/**
 * Portales Gym 2026 - App Simulator Controller
 * Responsabilidad Única: Orquestación del simulador móvil e integración con API de red.
 */
document.addEventListener('DOMContentLoaded', () => {
  const phoneContainer = document.getElementById('phoneContainer');
  const qrModal = document.getElementById('qrModal');
  const openQrBtn = document.getElementById('openQrBtn');
  const closeQrBtn = document.getElementById('closeQrBtn');
  const reloadAppBtn = document.getElementById('reloadAppBtn');
  const deviceButtons = document.querySelectorAll('[data-device]');
  const qrImage = document.getElementById('qrImage');
  const ipUrlText = document.getElementById('ipUrlText');

  // Mapeo Evento 1: Recargar iframe de la app
  if (reloadAppBtn) {
    reloadAppBtn.addEventListener('click', () => {
      const frame = document.getElementById('mobileAppFrame');
      if (frame && frame.contentWindow) {
        frame.contentWindow.location.reload();
      }
    });
  }

  // Mapeo Eventos 2, 3, 4: Cambiar modo de dispositivo (iPhone / Pixel / Full)
  function setMode(mode, targetBtn) {
    if (phoneContainer) {
      phoneContainer.className = 'phone-container mode-' + mode;
    }
    deviceButtons.forEach(btn => btn.classList.remove('active'));
    if (targetBtn) {
      targetBtn.classList.add('active');
    }
  }

  deviceButtons.forEach(btn => {
    btn.addEventListener('click', (e) => {
      const mode = e.currentTarget.getAttribute('data-device');
      setMode(mode, e.currentTarget);
    });
  });

  // Mapeo Evento 5: Cerrar modal haciendo clic fuera de la tarjeta
  if (qrModal) {
    qrModal.addEventListener('click', (e) => {
      if (e.target === qrModal) {
        qrModal.classList.remove('is-open');
      }
    });
  }

  // Mapeo Evento 6: Cerrar modal desde el botón de confirmación
  if (closeQrBtn) {
    closeQrBtn.addEventListener('click', () => {
      if (qrModal) qrModal.classList.remove('is-open');
    });
  }

  // Apertura del modal
  if (openQrBtn) {
    openQrBtn.addEventListener('click', () => {
      if (qrModal) qrModal.classList.add('is-open');
    });
  }

  // Configuración de red (API o fallback) vía infraestructura, sin IP quemada
  new window.NetworkConfigClient().getConfig().then(cfg => {
    if (qrImage) qrImage.src = cfg.qrUrl;
    if (ipUrlText) ipUrlText.textContent = cfg.appUrl;
  });
});

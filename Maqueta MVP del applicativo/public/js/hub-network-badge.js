/**
 * hub-network-badge — rellena la URL local de la app en el hub (index.html).
 * Responsabilidad única: pintar en #localIpBadge la appUrl que entrega NetworkConfigClient.
 */
document.addEventListener('DOMContentLoaded', () => {
  const badge = document.getElementById('localIpBadge');
  if (!badge) return;
  new window.NetworkConfigClient().getConfig().then(cfg => {
    badge.textContent = cfg.appUrl;
  });
});

/**
 * networkUtils - Server Utility
 * Dynamically resolves the host machine's active local Wi-Fi / Ethernet IPv4 address.
 * Eliminates hardcoded private IP addresses.
 */

const os = require('os');

function getLocalIpAddress() {
  const interfaces = os.networkInterfaces();
  const candidates = [];

  for (const name of Object.keys(interfaces)) {
    for (const iface of interfaces[name]) {
      // Look for IPv4, non-internal (not 127.0.0.1)
      if (iface.family === 'IPv4' && !iface.internal) {
        // Prioritize Wi-Fi and Ethernet adapters
        const lowerName = name.toLowerCase();
        const isPriority = lowerName.includes('wi-fi') || lowerName.includes('wlan') || lowerName.includes('ethernet');
        candidates.push({ address: iface.address, isPriority });
      }
    }
  }

  const preferred = candidates.find(c => c.isPriority) || candidates[0];
  return preferred ? preferred.address : '127.0.0.1';
}

function getServerNetworkConfig(port = 3000) {
  const localIp = getLocalIpAddress();
  const appUrl = `http://${localIp}:${port}/app`;
  const qrUrl = `https://api.qrserver.com/v1/create-qr-code/?size=180x180&data=${encodeURIComponent(appUrl)}`;

  return {
    localIp,
    port,
    appUrl,
    qrUrl,
    directUrl: `http://${localIp}:${port}/project/Portales%20Gym%202026.dc.html`,
    adminUrl: `http://${localIp}:${port}/project/Portales%20Gym%20Admin.dc.html`
  };
}

module.exports = {
  getLocalIpAddress,
  getServerNetworkConfig
};

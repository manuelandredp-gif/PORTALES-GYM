const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const NetworkConfigClient = require('../src/infrastructure/api/NetworkConfigClient');

const okFetch = (body) => async () => ({ ok: true, status: 200, json: async () => body });
const failFetch = async () => { throw new Error('ECONNREFUSED'); };

describe('NetworkConfigClient - Configuración de red para el QR', () => {
  it('devuelve la configuración del servidor cuando /api/config responde', async () => {
    const client = new NetworkConfigClient({ fetch: okFetch({ localIp: '10.0.0.5', port: 3000, appUrl: 'http://10.0.0.5:3000/app', qrUrl: 'qr' }) });
    const cfg = await client.getConfig();
    assert.equal(cfg.source, 'api');
    assert.equal(cfg.appUrl, 'http://10.0.0.5:3000/app');
  });

  it('cae al host actual si la API no existe (servidor estático)', async () => {
    const client = new NetworkConfigClient({ fetch: failFetch, location: { hostname: '192.168.1.20' } });
    const cfg = await client.getConfig();
    assert.equal(cfg.source, 'fallback');
    assert.equal(cfg.appUrl, 'http://192.168.1.20:3000/app');
    assert.match(cfg.qrUrl, /^https:\/\/api\.qrserver\.com\/.*192\.168\.1\.20/);
  });

  it('en localhost el fallback usa 127.0.0.1, nunca una IP privada quemada', async () => {
    const client = new NetworkConfigClient({ fetch: failFetch, location: { hostname: 'localhost' } });
    const cfg = await client.getConfig();
    assert.equal(cfg.localIp, '127.0.0.1');
    assert.doesNotMatch(cfg.appUrl, /192\.168\.18\.33/);
  });

  it('trata una respuesta sin appUrl como fallo y usa el fallback', async () => {
    const client = new NetworkConfigClient({ fetch: okFetch({}), location: { hostname: 'localhost' } });
    const cfg = await client.getConfig();
    assert.equal(cfg.source, 'fallback');
  });
});

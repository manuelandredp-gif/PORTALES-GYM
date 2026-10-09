const http = require('http');
const fs = require('fs');
const path = require('path');
const { getServerNetworkConfig } = require('./src/server/networkUtils');

const PORT = process.env.PORT ? parseInt(process.env.PORT, 10) : 3000;
const ROOT = path.resolve(__dirname);
const PROJECT_DIR = path.join(ROOT, 'project');

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.jsx': 'text/plain; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.pdf': 'application/pdf',
  '.mp4': 'video/mp4',
  '.webm': 'video/webm'
};

const server = http.createServer((req, res) => {
  let reqUrl = decodeURI(req.url.split('?')[0]);

  // Security Headers
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'SAMEORIGIN');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    res.end();
    return;
  }

  // API Endpoints
  if (reqUrl === '/api/config') {
    const config = getServerNetworkConfig(PORT);
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify(config));
    return;
  }

  if (reqUrl === '/api/health') {
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify({ status: 'ok', uptime: process.uptime(), timestamp: new Date().toISOString() }));
    return;
  }

  // Handle redirects for proper relative asset resolution
  if (reqUrl === '/admin') {
    res.writeHead(302, { 'Location': '/project/Portales%20Gym%20Admin.dc.html' });
    res.end();
    return;
  }
  if (reqUrl === '/app-direct') {
    res.writeHead(302, { 'Location': '/project/Portales%20Gym%202026.dc.html' });
    res.end();
    return;
  }

  // Route aliases
  if (reqUrl === '/' || reqUrl === '/portal') {
    reqUrl = '/index.html';
  } else if (reqUrl === '/app' || reqUrl === '/movil' || reqUrl === '/mobile') {
    reqUrl = '/app.html';
  } else if (reqUrl === '/propuesta') {
    reqUrl = '/Propuesta_Portales_Gym_2026.html';
  }

  // Canonicalize path to prevent directory traversal
  let safePath = path.resolve(path.join(ROOT, reqUrl));

  if (!safePath.startsWith(ROOT)) {
    res.writeHead(403, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('403 Forbidden: Acceso denegado');
    return;
  }

  // Check if file exists in ROOT
  fs.stat(safePath, (err, stats) => {
    if (!err && stats.isFile()) {
      serveFile(safePath, res);
      return;
    }

    // Fallback: Check inside /project/ directory
    let fallbackPath = path.resolve(path.join(PROJECT_DIR, reqUrl));
    if (fallbackPath.startsWith(PROJECT_DIR)) {
      fs.stat(fallbackPath, (fbErr, fbStats) => {
        if (!fbErr && fbStats.isFile()) {
          serveFile(fallbackPath, res);
          return;
        }

        res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
        res.end(`404 Not Found: ${reqUrl}`);
      });
    } else {
      res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end(`404 Not Found: ${reqUrl}`);
    }
  });
});

function serveFile(filePath, res) {
  const ext = path.extname(filePath).toLowerCase();
  const contentType = MIME_TYPES[ext] || 'application/octet-stream';

  res.writeHead(200, {
    'Content-Type': contentType,
    'Cache-Control': 'no-cache, must-revalidate'
  });

  const stream = fs.createReadStream(filePath);
  stream.on('error', (streamErr) => {
    console.error(`[Server Stream Error] ${filePath}:`, streamErr);
    if (!res.headersSent) {
      res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end('500 Internal Server Error');
    }
  });
  stream.pipe(res);
}

server.listen(PORT, '0.0.0.0', () => {
  const net = getServerNetworkConfig(PORT);
  console.log(`====================================================`);
  console.log(`Portales Gym 2026 - Servidor Seguro Activo:`);
  console.log(`- Portal General:       http://localhost:${PORT}/`);
  console.log(`- Vista Móvil (App):    http://localhost:${PORT}/app`);
  console.log(`- App Directa:          http://localhost:${PORT}/project/Portales%20Gym%202026.dc.html`);
  console.log(`- Panel Administrador:  http://localhost:${PORT}/project/Portales%20Gym%20Admin.dc.html`);
  console.log(`- En tu red local Wi-Fi: ${net.appUrl}`);
  console.log(`- Configuración API:    http://localhost:${PORT}/api/config`);
  console.log(`====================================================`);
});

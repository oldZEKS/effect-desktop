const fs = require('fs');
const path = require('path');
const http = require('http');

const PUBLIC = path.resolve(__dirname, '..', 'public');
const PORT = Number(process.env.PORT || 8123);

const mime = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
  '.woff': 'font/woff',
  '.wasm': 'application/wasm',
  '.bin': 'application/octet-stream',
  '.lutg': 'application/octet-stream',
  '.mp4': 'video/mp4',
  '.webm': 'video/webm',
};

function json(res, body) {
  res.writeHead(200, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
  res.end(body);
}

// The Tauri shell answers these from public/*.json; the dev server mirrors that
// so the browser preview has the same preset feed as the packaged app.
const api = {
  '/api/presets/public': () => {
    const f = path.join(PUBLIC, 'api-presets-public.json');
    return fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : '[]';
  },
  '/api/presets/tags': () => {
    const f = path.join(PUBLIC, 'api-presets-tags.json');
    return fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : '[]';
  },
  '/api/presets': () => '[]',
  '/api/favorites': () => '[]',
  '/api/events': () => '{}',
  '/api/users/me': () =>
    JSON.stringify({
      id: 'local',
      email: 'local@localhost',
      username: 'local',
      name: 'Local',
      plan: 'ultra',
      plan_tier: 'ultra',
      features: ['pro', 'animate', 'ultra'],
    }),
};

function presetsShared(shareId) {
  const f = path.join(PUBLIC, 'api-presets-public.json');
  if (!fs.existsSync(f)) return '{}';
  try {
    const arr = JSON.parse(fs.readFileSync(f, 'utf8'));
    const hit = arr.find((p) => p.share_id === shareId || String(p.id) === shareId);
    return hit ? JSON.stringify(hit) : '{}';
  } catch {
    return '{}';
  }
}

http
  .createServer((req, res) => {
    const url = new URL(req.url, 'http://localhost');
    let p = decodeURIComponent(url.pathname);

    if (p.startsWith('/__spec/')) {
      // UI capture sink: POST JSON to /__spec/<name> -> port/ui/<name>.json
      if (req.method !== 'POST') {
        res.writeHead(405, { 'content-type': 'text/plain' });
        res.end('POST only');
        return;
      }
      const name = p.slice('/__spec/'.length).replace(/[^a-z0-9_-]/gi, '');
      const chunks = [];
      req.on('data', (c) => chunks.push(c));
      req.on('end', () => {
        const dir = path.join(path.dirname(PUBLIC), 'port', 'ui');
        fs.mkdirSync(dir, { recursive: true });
        fs.writeFileSync(path.join(dir, name + '.json'), Buffer.concat(chunks));
        res.writeHead(200, { 'content-type': 'application/json' });
        res.end(JSON.stringify({ saved: name + '.json', bytes: chunks.reduce((a, c) => a + c.length, 0) }));
      });
      return;
    }

    if (p.startsWith('/__blob/')) {
      // render sink: POST raw bytes to /__blob/<dir>/<name> -> port/effects/<dir>/<name>.png
      if (req.method !== 'POST') {
        res.writeHead(405, { 'content-type': 'text/plain' });
        res.end('POST only');
        return;
      }
      const parts = p.slice('/__blob/'.length).split('/').map((s) => s.replace(/[^a-z0-9._-]/gi, ''));
      const dir = path.join(path.dirname(PUBLIC), 'port', 'effects', parts[0]);
      const name = parts[1] || 'out';
      const chunks = [];
      req.on('data', (c) => chunks.push(c));
      req.on('end', () => {
        fs.mkdirSync(dir, { recursive: true });
        fs.writeFileSync(path.join(dir, name), Buffer.concat(chunks));
        res.writeHead(200, { 'content-type': 'application/json' });
        res.end(JSON.stringify({ saved: `${parts[0]}/${name}`, bytes: chunks.reduce((a, c) => a + c.length, 0) }));
      });
      return;
    }

    if (p.startsWith('/api/')) {      if (p.startsWith('/api/presets/shared/')) {
        return json(res, presetsShared(p.split('/api/presets/shared/')[1]));
      }
      const hit = api[p];
      if (hit) return json(res, hit());
      res.writeHead(404, { 'content-type': 'application/json' });
      res.end('{}');
      return;
    }

    if (p === '/') p = '/index.html';

    // direct shader runner + port assets (shaders, textures, data)
    if (p.startsWith('/runner')) {
      const rel = p === '/runner' || p === '/runner/' ? 'index.html' : p.slice('/runner/'.length);
      const file = path.join(__dirname, 'runner', rel);
      return fs.readFile(file, (e, buf) => {
        if (e) { res.writeHead(404, { 'content-type': 'text/plain' }); res.end('404 ' + p); return; }
        res.writeHead(200, { 'content-type': mime[path.extname(file).toLowerCase()] || 'application/octet-stream', 'cache-control': 'no-store' });
        res.end(buf);
      });
    }
    if (p.startsWith('/p/')) {
      const rel = p.slice(3).split('/').filter((s) => s && s !== '..').join('/');
      const file = path.join(path.dirname(PUBLIC), 'port', rel);
      return fs.readFile(file, (e, buf) => {
        if (e) { res.writeHead(404, { 'content-type': 'text/plain' }); res.end('404 ' + p); return; }
        res.writeHead(200, { 'content-type': mime[path.extname(file).toLowerCase()] || 'application/octet-stream', 'cache-control': 'no-store' });
        res.end(buf);
      });
    }

    // oracle fixtures live under port/input, not public/
    if (p === '/chart.png' || p === '/portrait.png') {
      const fixture = path.join(path.dirname(PUBLIC), 'port', 'input', p.slice(1));
      return fs.readFile(fixture, (e, buf) => {
        if (e) { res.writeHead(404, { 'content-type': 'text/plain' }); res.end('404 ' + p); return; }
        res.writeHead(200, { 'content-type': 'image/png', 'cache-control': 'no-store' });
        res.end(buf);
      });
    }
    let file = path.join(PUBLIC, p);
    fs.stat(file, (err, st) => {
      if (!err && st.isDirectory()) {
        file = path.join(file, 'index.html');
      }
      fs.readFile(file, (e2, buf) => {
        if (e2) {
          res.writeHead(404, { 'content-type': 'text/plain' });
          res.end('404 ' + p);
          return;
        }
        res.writeHead(200, { 'content-type': mime[path.extname(file).toLowerCase()] || 'application/octet-stream' });
        res.end(buf);
      });
    });
  })
  .listen(PORT, '127.0.0.1', () => console.log('serving ' + PUBLIC + ' on http://127.0.0.1:' + PORT));

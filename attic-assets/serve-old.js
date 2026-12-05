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
};

http
  .createServer((req, res) => {
    const url = new URL(req.url, 'http://localhost');
    let p = decodeURIComponent(url.pathname);
    if (p === '/') p = '/index.html';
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

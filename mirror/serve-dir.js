const fs = require('fs');
const path = require('path');
const http = require('http');

const PUBLIC = path.resolve(process.argv[2]);
const PORT = Number(process.argv[3] || 8124);
const mime = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
  '.wasm': 'application/wasm',
  '.bin': 'application/octet-stream',
  '.lutg': 'application/octet-stream',
};
http
  .createServer((req, res) => {
    let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    if (p === '/') p = '/index.html';
    let file = path.join(PUBLIC, p);
    fs.stat(file, (err, st) => {
      if (!err && st.isDirectory()) file = path.join(file, 'index.html');
      fs.readFile(file, (e2, buf) => {
        if (e2) {
          res.writeHead(404, { 'content-type': 'text/plain' });
          res.end('404');
          return;
        }
        res.writeHead(200, { 'content-type': mime[path.extname(file).toLowerCase()] || 'application/octet-stream' });
        res.end(buf);
      });
    });
  })
  .listen(PORT, '127.0.0.1', () => console.log('serving', PUBLIC, 'on', PORT));

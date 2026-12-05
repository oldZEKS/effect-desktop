const fs = require('fs');
const path = require('path');
const PUBLIC = path.resolve(__dirname, '..', 'public');
const html = fs.readFileSync(path.join(PUBLIC, 'index.html'), 'utf8');
const refs = new Set();
for (const m of html.matchAll(/(?:src|href)="(\/[^"]+)"/g)) refs.add(m[1].split('?')[0]);
let missing = 0;
for (const r of refs) {
  if (!fs.existsSync(path.join(PUBLIC, r))) {
    console.log('MISSING', r);
    missing++;
  }
}
console.log('index refs', refs.size, 'missing', missing);
const assets = fs.readdirSync(path.join(PUBLIC, 'assets')).filter((f) => /\.js$/.test(f));
console.log('local asset js', assets.length);
console.log('effects jpg', fs.readdirSync(path.join(PUBLIC, 'effects')).filter((f) => /\.jpg$/.test(f)).length);
console.log('bin', fs.existsSync(path.join(PUBLIC, 'effects/all-shaders.bin')) ? fs.statSync(path.join(PUBLIC, 'effects/all-shaders.bin')).size : 'none');
console.log('start', fs.readdirSync(path.join(PUBLIC, 'start')).length);

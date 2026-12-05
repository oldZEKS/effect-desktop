'use strict';
/*
  Resolves the library-texture gap.

  The shader annotations name textures the app fetches from /effects/<name>.
  Five of them were absent from the mirror, so the app rendered a 404 fallback.
  They are now downloaded into public/effects (the app's own asset root), and
  this script:

    1. rewrites the placeholder channel roles in port/data/channels.json
       (paper, paper2, imperfections, unknown) to the files the app actually
       requests, captured at runtime;
    2. copies the whole texture set into port/textures/{library,film-grain}
       under stable logical names;
    3. writes port/textures/index.json with sha256, bytes and pixel size.

  Run: node mirror/build-textures.js
*/
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const ROOT = path.resolve(__dirname, '..');
const PUB = path.join(ROOT, 'public', 'effects');
const OUT = path.join(ROOT, 'port', 'textures');

const CHANNEL_FIX = {
  'paper-scan': { 5: 'texture:black-paper-texture.jpg', 6: 'texture:white-paper-texture.jpg' },
  'ink-bleed': { 5: 'texture:color-bleed-map.png' },
  'reeded-glass': { 5: 'texture:imperfections-scratches.jpg' },
  'bevel-4': { 5: 'texture:emboss-atlas.png' },
  'risograph': { 2: 'texture:riso-pattern.webp' },
};

function dims(buf) {
  if (buf.readUInt32BE(0) === 0x89504e47) {
    return { w: buf.readUInt32BE(16), h: buf.readUInt32BE(20), fmt: 'png' };
  }
  if (buf[0] === 0xff && buf[1] === 0xd8) {
    let p = 2;
    while (p < buf.length) {
      if (buf[p] !== 0xff) { p++; continue; }
      const m = buf[p + 1];
      if (m === 0xd8 || m === 0xd9 || (m >= 0xd0 && m <= 0xd7)) { p += 2; continue; }
      const len = buf.readUInt16BE(p + 2);
      if (m >= 0xc0 && m <= 0xcf && m !== 0xc4 && m !== 0xc8 && m !== 0xcc) {
        return { w: buf.readUInt16BE(p + 7), h: buf.readUInt16BE(p + 5), fmt: 'jpeg' };
      }
      p += 2 + len;
    }
    return { w: 0, h: 0, fmt: 'jpeg' };
  }
  if (buf.toString('ascii', 0, 4) === 'RIFF' && buf.toString('ascii', 8, 12) === 'WEBP') {
    const ck = buf.toString('ascii', 12, 16);
    if (ck === 'VP8X') return { w: 1 + buf.readUIntLE(24, 3), h: 1 + buf.readUIntLE(27, 3), fmt: 'webp' };
    if (ck === 'VP8 ') return { w: buf.readUInt16LE(26) & 0x3fff, h: buf.readUInt16LE(28) & 0x3fff, fmt: 'webp' };
    if (ck === 'VP8L') {
      const b = buf.readUInt32LE(21);
      return { w: 1 + (b & 0x3fff), h: 1 + ((b >> 14) & 0x3fff), fmt: 'webp' };
    }
    return { w: 0, h: 0, fmt: 'webp' };
  }
  return { w: 0, h: 0, fmt: '?' };
}

function entry(src, name) {
  const buf = fs.readFileSync(src);
  const d = dims(buf);
  return {
    name,
    file: path.relative(OUT, src).split(path.sep).join('/'),
    bytes: buf.length,
    sha256: crypto.createHash('sha256').update(buf).digest('hex'),
    ...d,
  };
}

function copy(src, destDir, name) {
  fs.mkdirSync(destDir, { recursive: true });
  const dest = path.join(destDir, name);
  fs.copyFileSync(src, dest);
  return dest;
}

// ---------------------------------------------------------------- channels
const chPath = path.join(ROOT, 'port', 'data', 'channels.json');
const ch = JSON.parse(fs.readFileSync(chPath, 'utf8'));
let fixes = 0;
for (const [pass, slots] of Object.entries(CHANNEL_FIX)) {
  if (!ch.shaders[pass]) throw new Error('no pass ' + pass);
  for (const [slot, role] of Object.entries(slots)) {
    ch.shaders[pass][slot] = role;
    fixes++;
  }
}
fs.writeFileSync(chPath, JSON.stringify(ch, null, 1) + '\n');
console.log('channels.json: rewrote', fixes, 'slots');

// ---------------------------------------------------------------- library
const roles = new Set();
for (const pass of Object.keys(ch.shaders)) {
  for (const slot of Object.keys(ch.shaders[pass])) {
    const v = ch.shaders[pass][slot];
    if (typeof v === 'string' && v.startsWith('texture:')) roles.add(v.slice(8));
  }
}
const libNames = [...roles].sort();
const missing = libNames.filter((n) => !fs.existsSync(path.join(PUB, n)));
if (missing.length) throw new Error('library textures missing from public/effects: ' + missing.join(', '));

const lib = libNames.map((n) => entry(copy(path.join(PUB, n), path.join(OUT, 'library'), n), n));

// ---------------------------------------------------------------- film grain
const fgSrc = path.join(PUB, 'film-grain');
const fg = fs.readdirSync(fgSrc).filter((f) => /\.webp$/i.test(f)).sort()
  .map((n) => entry(copy(path.join(fgSrc, n), path.join(OUT, 'film-grain'), n), n));

// ---------------------------------------------------------------- uploads (already local)
const up = fs.readdirSync(OUT).filter((f) => /^\d+-[0-9a-f]+\.(jpg|png)$/i.test(f)).sort()
  .map((n) => entry(path.join(OUT, n), n));

const index = {
  note: 'Library textures are the files the app fetches from /effects/<name>; film-grain holds the 18 emulation stocks behind the Film Grain type slider. uploads/ are hashed user textures that came with the mirror and are referenced by some presets; their original ids are not recoverable offline.',
  library: lib,
  filmGrain: fg,
  uploads: up,
};
fs.writeFileSync(path.join(OUT, 'index.json'), JSON.stringify(index, null, 1) + '\n');

const mb = (a) => (a.reduce((n, x) => n + x.bytes, 0) / 1048576).toFixed(1);
console.log(`library ${lib.length} files ${mb(lib)} MB`);
console.log(`film-grain ${fg.length} files ${mb(fg)} MB`);
console.log(`uploads ${up.length} files ${mb(up)} MB`);
for (const x of lib) console.log(' ', x.name.padEnd(32), `${x.w}x${x.h}`, `${(x.bytes / 1024).toFixed(0)}KB`);

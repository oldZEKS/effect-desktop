// Replaces the embedded watermark bitmap with a transparent PNG of the same
// dimensions. The module shape (`export { s as w }`, a Uint8Array of PNG bytes)
// is preserved so any code path that still reaches for it stamps nothing.
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const W = 923, H = 60;

function crc32(buf) {
  let c, crc = 0xffffffff;
  for (let n = 0; n < buf.length; n++) {
    c = (crc ^ buf[n]) & 0xff;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    crc = c ^ (crc >>> 8);
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length);
  const t = Buffer.from(type, 'ascii');
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(Buffer.concat([t, data])));
  return Buffer.concat([len, t, data, crc]);
}

const ihdr = Buffer.alloc(13);
ihdr.writeUInt32BE(W, 0);
ihdr.writeUInt32BE(H, 4);
ihdr[8] = 8;   // bit depth
ihdr[9] = 6;   // RGBA
ihdr[10] = 0;
ihdr[11] = 0;
ihdr[12] = 0;

const raw = Buffer.alloc(H * (1 + W * 4)); // all-zero => fully transparent
const png = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  chunk('IHDR', ihdr),
  chunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
  chunk('IEND', Buffer.alloc(0)),
]);
const b64 = png.toString('base64');

const out = path.join(__dirname, '..', 'public', 'assets', 'wm-bytes-Bkhn8YwV.js');
fs.writeFileSync(
  out,
  `// Transparent placeholder: the upstream module embedded the product watermark\n` +
  `// bitmap. Same export shape, ${W}x${H} RGBA, all pixels transparent.\n` +
  `const s=new Uint8Array(atob('${b64}').split('').map(c=>c.charCodeAt(0)));export{s as w};\n`
);
console.log('wm-bytes:', fs.statSync(out).size, 'bytes; png', png.length, 'bytes; base64', b64.length);

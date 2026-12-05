'use strict';
/*
  Minimal PNG decode/diff, no dependencies.

  Only what the oracle needs: 8-bit, non-interlaced, colour type 2 (RGB) or 6
  (RGBA), which is what Chrome screenshots and the app's exporter produce.
  Decoding is zlib inflate plus the five scanline filters.

  diff(a, b) reports mean / p99 / max absolute channel error on the shared area,
  which is exactly the language PORT.md uses for the parity gates.
*/
const zlib = require('zlib');

function paeth(a, b, c) {
  const p = a + b - c;
  const pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c);
  return pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
}

function decode(buf) {
  if (buf.readUInt32BE(0) !== 0x89504e47) throw new Error('not a png');
  let off = 8;
  let w = 0, h = 0, depth = 0, type = 0, interlace = 0;
  const idat = [];
  while (off < buf.length) {
    const len = buf.readUInt32BE(off);
    const tag = buf.toString('ascii', off + 4, off + 8);
    const data = buf.subarray(off + 8, off + 8 + len);
    if (tag === 'IHDR') {
      w = data.readUInt32BE(0);
      h = data.readUInt32BE(4);
      depth = data[8];
      type = data[9];
      interlace = data[12];
    } else if (tag === 'IDAT') {
      idat.push(data);
    } else if (tag === 'IEND') break;
    off += 12 + len;
  }
  if (depth !== 8) throw new Error('bit depth ' + depth);
  if (interlace) throw new Error('interlaced');
  const ch = type === 6 ? 4 : type === 2 ? 3 : 0;
  if (!ch) throw new Error('colour type ' + type);

  const raw = zlib.inflateSync(Buffer.concat(idat));
  const stride = w * ch;
  const out = Buffer.alloc(w * h * 4);
  let prev = Buffer.alloc(stride);
  let p = 0;
  for (let y = 0; y < h; y++) {
    const filter = raw[p++];
    const line = Buffer.from(raw.subarray(p, p + stride));
    p += stride;
    for (let i = 0; i < stride; i++) {
      const a = i >= ch ? line[i - ch] : 0;
      const b = prev[i];
      const c = i >= ch ? prev[i - ch] : 0;
      switch (filter) {
        case 0: break;
        case 1: line[i] = (line[i] + a) & 255; break;
        case 2: line[i] = (line[i] + b) & 255; break;
        case 3: line[i] = (line[i] + ((a + b) >> 1)) & 255; break;
        case 4: line[i] = (line[i] + paeth(a, b, c)) & 255; break;
        default: throw new Error('filter ' + filter);
      }
    }
    for (let x = 0; x < w; x++) {
      const s = x * ch, d = (y * w + x) * 4;
      out[d] = line[s];
      out[d + 1] = line[s + 1];
      out[d + 2] = line[s + 2];
      out[d + 3] = ch === 4 ? line[s + 3] : 255;
    }
    prev = line;
  }
  return { w, h, data: out };
}

function diff(pa, pb) {
  const a = typeof pa === 'string' ? decode(require('fs').readFileSync(pa)) : pa;
  const b = typeof pb === 'string' ? decode(require('fs').readFileSync(pb)) : pb;
  const w = Math.min(a.w, b.w), h = Math.min(a.h, b.h);
  const hist = new Uint32Array(256);
  let sum = 0, n = 0, max = 0, over2 = 0;
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const ia = (y * a.w + x) * 4, ib = (y * b.w + x) * 4;
      for (let c = 0; c < 3; c++) {
        const d = Math.abs(a.data[ia + c] - b.data[ib + c]);
        hist[d]++;
        sum += d; n++;
        if (d > max) max = d;
        if (d > 2) over2++;
      }
    }
  }
  const mean = sum / n;
  let acc = 0, p99 = 0;
  for (let d = 0; d < 256; d++) {
    acc += hist[d];
    if (acc / n >= 0.99) { p99 = d; break; }
  }
  return { w, h, mean, p99, max, over2, pixels: n / 3 };
}

module.exports = { decode, diff };

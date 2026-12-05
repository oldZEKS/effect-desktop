'use strict';
/*
  A04: effect oracle renders.

  For every effect in port/data/effects.json: load the chart, apply the effect
  through the real card, export the result at source resolution through the app's
  own exporter, and keep the PNG. That export *is* the oracle: the original
  shader program, the original channels, the original LUTs, at fixed settings.

  Settings are the annotation defaults the app applies. If an effect is a no-op
  at its defaults (contrast = 0, exposure = 0, layer-mix), one numeric parameter
  is moved to 75% of its range so the render proves something, and the JSON says
  which parameter moved. No effect is accepted as "identical to the input"
  without that note.

  Output:
    port/effects/oracle/<id>.png     the render, 1024x1024 (source size)
    port/effects/oracle/<id>.json    settings, mean vs input, sha256
    port/effects/oracle/index.json   every entry, plus effects with no card

  Run:
    node mirror/oracle-effects.js --list
    node mirror/oracle-effects.js --limit 4
    node mirror/oracle-effects.js
*/
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { launch } = require('./cdp');
const { decode, diff } = require('./png');

const ROOT = path.resolve(__dirname, '..');
const OUT = path.join(ROOT, 'port', 'effects', 'oracle');
const CHART = path.join(ROOT, 'port', 'input', 'chart.png');
const chart = decode(fs.readFileSync(CHART));

const effects = Object.entries(
  require(path.join(ROOT, 'port', 'data', 'effect-names.json'))
).map(([id, name]) => {
  let category = '';
  for (const cat of require(path.join(ROOT, 'port', 'data', 'effects.json')).categories) {
    if (cat.effects.some((e) => e.filename === id)) { category = cat.name; break; }
  }
  return { id, name, category };
});

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

const HOOK = `
window.__blobs = [];
if (!window.__hooked) {
  window.__hooked = true;
  const orig = URL.createObjectURL.bind(URL);
  URL.createObjectURL = (b) => {
    if (b instanceof Blob) window.__blobs.push(b);
    return orig(b);
  };
  const ot = HTMLCanvasElement.prototype.toBlob;
  HTMLCanvasElement.prototype.toBlob = function (cb) {
    return ot.call(this, (b) => { if (b) window.__blobs.push(b); if (cb) cb(b); });
  };
}
'ok';
`;

const READ_PARAMS = `(() => {
  const out = [];
  for (const pc of document.querySelectorAll('#controls .param-control')) {
    const r = pc.querySelector('input.slider__range');
    if (!r) continue;
    const label = pc.querySelector('.param-control__title');
    out.push({
      label: label ? label.textContent.trim() : '',
      value: +r.value, min: +r.min, max: +r.max, step: +r.step || 0,
    });
  }
  return out;
})()`;

const SET_SLIDER = (index, value) => `(() => {
  const r = document.querySelectorAll('#controls input.slider__range')[${index}];
  if (!r) return 'no slider ${index}';
  const set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
  set.call(r, String(${value}));
  r.dispatchEvent(new Event('input', { bubbles: true }));
  r.dispatchEvent(new Event('change', { bubbles: true }));
  return r.value;
})()`;

const EXPORT = `(async () => {
  const before = window.__blobs.length;
  document.getElementById('export-button').click();
  // wait until the blob list has been quiet for a moment
  let last = -1, stable = 0;
  const t0 = Date.now();
  while (Date.now() - t0 < 25000) {
    await new Promise(r => setTimeout(r, 150));
    if (window.__blobs.length === last) stable++; else { stable = 0; last = window.__blobs.length; }
    if (window.__blobs.length > before && stable >= 5) break;
  }
  if (window.__blobs.length <= before) return { error: 'no export blob' };

  // the exporter emits a thumbnail, the full-size source, and the rendered
  // output. Take the last blob at source resolution: that is the render.
  let blob = null, bmp = null, picked = -1;
  for (let i = window.__blobs.length - 1; i >= before; i--) {
    const b = window.__blobs[i];
    if (!b || b.size < 20000) continue;
    try {
      const m = await createImageBitmap(b);
      if (m.width >= 1024 && m.height >= 1024) { blob = b; bmp = m; picked = i; break; }
    } catch (e) {}
  }
  if (!blob) return { error: 'no decodable full-size blob', sizes: window.__blobs.slice(before).map(b => b.size) };

  const ab = await blob.arrayBuffer();
  const cv = new OffscreenCanvas(bmp.width, bmp.height);
  const g = cv.getContext('2d');
  g.drawImage(bmp, 0, 0);
  const px = g.getImageData(0, 0, bmp.width, bmp.height).data;
  const cb = await (await fetch('/chart.png')).blob();
  const cbm = await createImageBitmap(cb);
  const cv2 = new OffscreenCanvas(cbm.width, cbm.height);
  const g2 = cv2.getContext('2d');
  g2.drawImage(cbm, 0, 0);
  const px2 = g2.getImageData(0, 0, cbm.width, cbm.height).data;
  const W = Math.min(bmp.width, cbm.width), H = Math.min(bmp.height, cbm.height);
  let sum = 0, n = 0, max = 0;
  const hist = new Uint32Array(256);
  for (let y = 0; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const i = (y * bmp.width + x) * 4, j = (y * cbm.width + x) * 4;
      for (let c = 0; c < 3; c++) {
        const d = Math.abs(px[i + c] - px2[j + c]);
        hist[d]++; sum += d; n++; if (d > max) max = d;
      }
    }
  }
  let acc = 0, p99 = 0;
  for (let d = 0; d < 256; d++) { acc += hist[d]; if (acc / n >= 0.99) { p99 = d; break; } }
  const u8 = new Uint8Array(ab);
  let s = '';
  const CH = 0x8000;
  for (let i = 0; i < u8.length; i += CH) s += String.fromCharCode.apply(null, u8.subarray(i, i + CH));
  return { w: bmp.width, h: bmp.height, mean: sum / n, max, p99, size: blob.size, picked, b64: btoa(s) };
})()`;

async function runOne(effect, c) {
  await c.goto('http://127.0.0.1:8123/');
  await c.waitFor('!!document.querySelector("canvas")', 45000);
  await wait(1200);
  await c.eval(`(() => { const s=document.createElement('style'); s.textContent='*,*::before,*::after{animation:none!important;transition:none!important}'; document.head.appendChild(s); return 1; })()`);
  await c.session.setFile('input[type=file][accept^="image/*, video"]', [CHART]);
  await wait(2800);

  const clicked = await c.eval(`(() => {
    const want = ${JSON.stringify(effect.name)}.toLowerCase();
    const el = [...document.querySelectorAll('[data-kind=effect]')].find(e => (e.dataset.itemName || '').toLowerCase() === want);
    if (!el) return false;
    el.click();
    return true;
  })()`);
  if (!clicked) return { id: effect.id, name: effect.name, category: effect.category, error: 'no effect card' };

  await wait(2200);
  // the first effect opens "keep this look"; skip it
  await c.eval(`(() => { const b=[...document.querySelectorAll('button')].find(b=>/^(skip|cancel)$/i.test((b.innerText||'').trim())); if (b) b.click(); return !!b; })()`);
  await wait(900);
  await c.eval(HOOK);

  let params = await c.eval(READ_PARAMS);
  let res = await c.eval(EXPORT);
  if (res.error) return { id: effect.id, name: effect.name, category: effect.category, error: res.error, params };

  let adjusted = null;
  let identity = false;
  if (res.mean < 2) {
    // move a real effect parameter, never the generic layer Opacity / Blend.
    // strength-shaped params first: they are the ones that change the picture.
    const skip = /^(opacity|blend)$/i;
    const hint = /amount|strength|intensity|radius|size|scale|mix|blend|distance|offset|spread|power|contrast|exposure|density|depth|angle|count|speed|thickness|width|gamma|temperature/i;
    const order = params
      .map((p, i) => ({ p, i }))
      .filter((x) => !skip.test(x.p.label) && x.p.max > x.p.min)
      .sort((a, b) => (hint.test(b.p.label) ? 1 : 0) - (hint.test(a.p.label) ? 1 : 0));
    if (!order.length) identity = true;
    for (const { p, i } of order.slice(0, 6)) {
      const v = p.min + (p.max - p.min) * 0.6;
      await c.eval(SET_SLIDER(i, v));
      await wait(1200);
      const r2 = await c.eval(EXPORT);
      if (r2.error) break;
      params = await c.eval(READ_PARAMS);
      res = r2;
      adjusted = { label: p.label, from: p.value, to: v };
      if (res.mean >= 2) break;
    }
    if (res.mean < 2) identity = true;
  }

  const buf = Buffer.from(res.b64, 'base64');
  const sha = crypto.createHash('sha256').update(buf).digest('hex').slice(0, 16);
  fs.writeFileSync(path.join(OUT, effect.id + '.png'), buf);

  // verify the saved file against the input, in Node, with the same PNG code the gates use
  const saved = decode(buf);
  const d = diff(saved, chart);
  const entry = {
    id: effect.id, name: effect.name, category: effect.category,
    file: effect.id + '.png', w: res.w, h: res.h,
    mean: +d.mean.toFixed(4), p99: d.p99, max: d.max,
    params: params.map((p) => ({ label: p.label, value: p.value, min: p.min, max: p.max })),
    adjusted, identity, sha256: sha,
  };
  fs.writeFileSync(path.join(OUT, effect.id + '.json'), JSON.stringify(entry, null, 1) + '\n');
  return entry;
}

async function main() {
  const args = process.argv.slice(2);
  const list = args.includes('--list');
  const limitArg = args.indexOf('--limit');
  const onlyArg = args.indexOf('--only');
  const limit = limitArg >= 0 ? +args[limitArg + 1] : Infinity;
  const only = onlyArg >= 0 ? new Set(args[onlyArg + 1].split(',')) : null;

  fs.mkdirSync(OUT, { recursive: true });

  if (list) {
    const c = await launch({ port: 9433 });
    try {
      await c.goto('http://127.0.0.1:8123/');
      await c.waitFor('!!document.querySelector("canvas")', 45000);
      await wait(2000);
      const cards = await c.eval(`(() => [...document.querySelectorAll('[data-kind=effect]')].map(e => e.dataset.itemName))()`);
      const have = new Set(cards.map((s) => s.toLowerCase()));
      const missing = effects.filter((e) => !have.has(e.name.toLowerCase()));
      console.log('effects in manifest:', effects.length);
      console.log('effect cards in app:', cards.length);
      console.log('missing cards:', missing.length, missing.map((m) => m.name).join(' | '));
      const extra = cards.filter((n) => !effects.some((e) => e.name.toLowerCase() === n.toLowerCase()));
      console.log('cards not in manifest:', extra.length, extra.join(' | '));
    } finally { await c.close(); }
    return;
  }

  const queue = effects.filter((e) => !only || only.has(e.id)).slice(0, limit === Infinity ? undefined : limit);
  const entries = [];
  for (const e of queue) {
    const c = await launch({ port: 9500 + Math.floor(Math.random() * 400) });
    try {
      const r = await runOne(e, c);
      entries.push(r);
      const tag = r.error ? 'FAIL ' + r.error : `mean ${String(r.mean).padStart(7)}  p99 ${r.p99}  ${r.adjusted ? 'adj ' + r.adjusted.label : ''}`;
      console.log(`${e.id.padEnd(24)} ${e.name.padEnd(22)} ${tag}`);
    } catch (err) {
      console.error(`${e.id}  FATAL  ${err.message}`);
      entries.push({ id: e.id, name: e.name, category: e.category, error: err.message });
    } finally {
      await c.close();
    }
  }

  if (limit === Infinity && !only) {
    const prev = fs.existsSync(path.join(OUT, 'index.json'))
      ? JSON.parse(fs.readFileSync(path.join(OUT, 'index.json'), 'utf8')).entries || []
      : [];
    const byId = new Map(prev.map((p) => [p.id, p]));
    for (const e of entries) byId.set(e.id, e);
    const all = effects.map((e) => byId.get(e.id)).filter(Boolean);
    fs.writeFileSync(
      path.join(OUT, 'index.json'),
      JSON.stringify({ input: 'port/input/chart.png', count: all.length, entries: all }, null, 1) + '\n'
    );
  }

  const bad = entries.filter((e) => e.error);
  console.log(`\n${entries.length - bad.length}/${entries.length} rendered`);
  if (bad.length) process.exit(1);
}

main().catch((e) => { console.error('FATAL', e); process.exit(1); });

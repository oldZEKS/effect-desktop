'use strict';
/*
  A03: parameter metadata, derived from the shader annotations.

  Every uniform carries its UI contract in a trailing comment:

    uniform float amount;  // label=spread, value=5.0, min=0, max=30, step=0.5
    uniform int curve_apply_mode; // ui=switcher, label=apply mode, options=[N:0|C:1|L:2]
    uniform int d_texture; // ui=texture, label=Texture, channel=2, default=paint-chips-texture.jpg
    uniform vec3 phosphor; // ui=color, label=Phosphor, value=(0.29, 1.0, 0.44)

  This reads all 135 pass sources, groups them per public effect, merges the
  annotations, and writes port/data/params/<effect>.json. Nothing is invented:
  a param without a label keeps its uniform name, and a param without a range
  is a scalar with no slider.

  Run:
    node mirror/params.js                 write port/data/params/
    node mirror/params.js --check         compare 10 effects against the live app
    node mirror/params.js --check all     compare every active effect
*/
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const SHADERS = path.join(ROOT, 'port', 'shaders');
const DATA = path.join(ROOT, 'port', 'data');
const OUT = path.join(DATA, 'params');

const shaders = JSON.parse(fs.readFileSync(path.join(DATA, 'shaders.json'), 'utf8'));
const names = JSON.parse(fs.readFileSync(path.join(DATA, 'effect-names.json'), 'utf8'));

// ---------------------------------------------------------------- annotation

// split on commas that are not inside quotes, brackets or parens
function splitTop(s) {
  const out = [];
  let cur = '', depth = 0, q = null;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (q) { cur += c; if (c === q && s[i - 1] !== '\\') q = null; continue; }
    if (c === '"' || c === "'") { q = c; cur += c; continue; }
    if (c === '[' || c === '(' || c === '{') depth++;
    if (c === ']' || c === ')' || c === '}') depth--;
    if (c === ',' && depth === 0) { out.push(cur); cur = ''; continue; }
    cur += c;
  }
  if (cur.trim()) out.push(cur);
  return out;
}

function unquote(v) {
  if (v == null) return v;
  v = v.trim();
  if ((v[0] === '"' && v.endsWith('"')) || (v[0] === "'" && v.endsWith("'"))) return v.slice(1, -1);
  return v;
}

function parseOptions(raw) {
  const body = raw.trim().replace(/^\[/, '').replace(/\]$/, '');
  const out = [];
  // options are pipe separated: [Normal:0|Multiply:1|Screen:2]
  for (const part of body.split('|')) {
    if (!part.trim()) continue;
    const i = part.lastIndexOf(':');
    if (i < 0) { out.push({ label: unquote(part), value: out.length }); continue; }
    const label = unquote(part.slice(0, i));
    const value = part.slice(i + 1).trim();
    out.push({ label, value: /^-?\d+(\.\d+)?$/.test(value) ? +value : value });
  }
  return out;
}

function parseVec(raw) {
  const body = raw.trim().replace(/^\(/, '').replace(/\)$/, '');
  return body.split(',').map((x) => +x.trim());
}

function parseAnnotation(text) {
  const a = {};
  for (const part of splitTop(text)) {
    const i = part.indexOf('=');
    if (i < 0) {
      // bare flags: `hidden` means the uniform is set but has no row
      const flag = part.trim();
      if (flag === 'hidden') a.hidden = true;
      continue;
    }
    const k = part.slice(0, i).trim();
    const v = part.slice(i + 1).trim();
    if (!k) continue;
    if (k === 'options') a.options = parseOptions(v);
    else if (k === 'value' && v.startsWith('(')) a.value = parseVec(v);
    else if (k === 'value') {
      const n = Number(unquote(v));
      a.value = Number.isFinite(n) ? n : unquote(v);
    } else if (['min', 'max', 'step', 'channel', 'random'].includes(k)) {
      const n = Number(unquote(v));
      a[k] = Number.isFinite(n) ? n : unquote(v);
    } else a[k] = unquote(v);
  }
  return a;
}

const UNIFORM_RE = /^\s*uniform\s+(\w+)\s+(\w+)\s*(?:\[(\d+)\])?\s*;\s*(?:\/\/\s*(.*))?$/;

function readPass(file) {
  const src = fs.readFileSync(path.join(SHADERS, file), 'utf8');
  const uniforms = [];
  for (const line of src.split(/\r?\n/)) {
    const m = line.match(UNIFORM_RE);
    if (!m) continue;
    const [, type, name, array, comment] = m;
    const ann = comment ? parseAnnotation(comment) : {};
    if (ann.ui === 'curve' || ann.ui === 'gradient' || ann.ui === 'ramp' || ann.ui === 'text') {
      // these are data channels, not user-facing rows
    }
    uniforms.push({ type, name, array: array ? +array : null, ann });
  }
  return uniforms;
}

function pretty(key) {
  return key
    .replace(/^d_/, '')
    .replace(/([a-z0-9])([A-Z])/g, '$1 $2')
    .replace(/_/g, ' ')
    .trim()
    .replace(/^./, (c) => c.toUpperCase());
}

function kindOf(type, ann) {
  if (ann.ui === 'color' || type === 'vec3' || type === 'vec4') return 'color';
  if (ann.ui === 'switcher' || ann.ui === 'select' || ann.options) return 'select';
  if (ann.ui === 'texture') return 'texture';
  if (ann.ui === 'texture-slider') return 'texture-select';
  if (ann.ui === 'toggle' || type === 'bool') return 'toggle';
  if (ann.ui === 'point' || ann.ui === 'plane') return 'point';
  if (ann.ui === 'curve' || ann.ui === 'gradient' || ann.ui === 'ramp' || ann.ui === 'text') return ann.ui;
  if (type === 'float' || type === 'int') return ann.min != null && ann.max != null ? 'range' : 'scalar';
  return 'scalar';
}

// ---------------------------------------------------------------- grouping

// pass filename -> metadata
const byFile = {};
for (const key of Object.keys(shaders)) {
  const s = shaders[key];
  byFile[s.filename] = {
    key,
    file: String(s.shader || '').replace(/^shaders\//, ''),
    archived: !!s.archived,
    ids: String((s.effectIds || []).join(',')).split(',').map((x) => x.trim()).filter(Boolean),
  };
}

const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const natural = (a, b) => a.localeCompare(b, undefined, { numeric: true });

/*
  Card id -> passes.

  The app's cards do not always carry the pass's own id: the Vignette card is
  data-effect-id="vignette" but it loads vignette-v2.glsl, and Dither loads
  dither-v3.glsl. The rule that reproduces the running app:

    1. an exact, non-archived pass named after the card;
    2. else the highest non-archived version, id-v<N>;
    3. else the numeric multi-pass chain, id-1 .. id-N;
    4. else the archived pass with that name.
*/
function passesForCard(id) {
  if (byFile[id] && !byFile[id].archived) return [id];
  const versions = Object.keys(byFile)
    .map((f) => ({ f, m: f.match(new RegExp('^' + esc(id) + '-v(\\d+)$')) }))
    .filter((x) => x.m && !byFile[x.f].archived)
    .sort((a, b) => +b.m[1] - +a.m[1]);
  if (versions.length) return [versions[0].f];
  const multi = Object.keys(byFile).filter((f) => new RegExp('^' + esc(id) + '-\\d+$').test(f));
  if (multi.length) return multi.sort(natural);
  if (byFile[id]) return [id];
  return [];
}

// ---------------------------------------------------------------- build

// GIPS built-ins (iResolution, iTime, iChannel0 …) and data uniforms (d_curve,
// d_texture) are not user rows. d_* with a texture ui is a row: that is the
// texture picker.
const BUILTIN = /^i[A-Z]/;
function isRow(u) {
  if (BUILTIN.test(u.name)) return false;
  if (/^d_/.test(u.name) && u.ann.ui !== 'texture' && u.ann.ui !== 'texture-slider') return false;
  return true;
}

function build(effect, passList) {
  effect = String(effect);
  const passes = (passList || passesForCard(effect)).map((f) => byFile[f]).filter(Boolean);
  const params = [];
  const seen = new Map();
  for (const p of passes) {
    const uniforms = readPass(p.file);
    for (const u of uniforms) {
      if (!isRow(u)) continue;
      const ann = u.ann || {};
      const key = u.name;
      if (seen.has(key)) {
        seen.get(key).passes.push(p.file);
        continue;
      }
      const kind = kindOf(u.type, ann);
      if (kind === 'curve' || kind === 'gradient' || kind === 'ramp') {
        // data channel, but still record it so the port can find the slot
        const entry = {
          key, label: ann.label || key.replace(/_/g, ' '), kind, type: u.type,
          channel: ann.channel ?? null, pass: p.file, data: true,
        };
        params.push(entry); seen.set(key, entry);
        continue;
      }
      const entry = {
        key,
        label: ann.label || key.replace(/_/g, ' '),
        kind,
        type: u.type,
      };
      if (ann.min != null) entry.min = ann.min;
      if (ann.max != null) entry.max = ann.max;
      if (ann.step != null) entry.step = ann.step;
      if (ann.value !== undefined) entry.default = ann.value;
      if (ann.options) entry.options = ann.options;
      if (ann.channel != null) entry.channel = ann.channel;
      if (ann.default != null) entry.textureDefault = ann.default;
      if (ann.desc) entry.desc = ann.desc;
      if (ann.hidden) entry.hidden = true;
      if (ann.random != null) entry.random = ann.random;
      if (u.array) entry.array = u.array;
      entry.pass = p.file;
      entry.passes = [p.file];
      params.push(entry);
      seen.set(key, entry);
    }
  }
  return { effect, name: names[effect] || effect, passes: passes.map((p) => p.file), params };
}

function main() {
  const args = process.argv.slice(2);
  if (args.includes('--check')) {
    return check(args[args.indexOf('--check') + 1]);
  }

  fs.mkdirSync(OUT, { recursive: true });
  // One doc per card: that is the app's effect surface, and its id is what
  // presets and the UI carry. Archived effects get their own folder so the
  // 15 legacy passes stay described without polluting the card set.
  const cards = Object.keys(names);
  let written = 0, total = 0;
  for (const id of cards.sort()) {
    const doc = build(id);
    if (!doc.passes.length) { console.log('no pass for card', id); continue; }
    total += doc.params.filter((p) => !p.data).length;
    fs.writeFileSync(path.join(OUT, id + '.json'), JSON.stringify(doc, null, 1) + '\n');
    written++;
  }

  const archDir = path.join(OUT, '_archived');
  fs.mkdirSync(archDir, { recursive: true });
  let arch = 0;
  for (const cat of JSON.parse(fs.readFileSync(path.join(DATA, 'effects.json'), 'utf8')).categories) {
    for (const e of cat.effects) {
      if (!/archived/i.test(e.name)) continue;
      const pass = byFile[e.filename] ? [e.filename] : [];
      // layer-mix-curve is the curve-mode pass of the archived Layer Mix: it
      // has no card of its own but the pass still ships
      if (e.filename === 'layer-mix' && byFile['layer-mix-curve']) pass.push('layer-mix-curve');
      if (!pass.length) continue;
      const doc = build(e.filename, pass);
      doc.archived = true;
      fs.writeFileSync(path.join(archDir, e.filename + '.json'), JSON.stringify(doc, null, 1) + '\n');
      arch++;
    }
  }

  console.log(`wrote ${written} card param files, ${total} user-facing params, ${arch} archived`);

  // coverage: every pass must be reachable from a card or an archived effect
  const covered = new Set();
  for (const dir of [OUT, archDir]) {
    for (const f of fs.readdirSync(dir).filter((x) => x.endsWith('.json'))) {
      for (const p of JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8')).passes) covered.add(p);
    }
  }
  const all = fs.readdirSync(SHADERS);
  const missing = all.filter((f) => !covered.has(f));
  console.log(`pass coverage: ${covered.size}/${all.length}`);
  if (missing.length) console.log('uncovered passes:', missing.join(' '));
}

// ---------------------------------------------------------------- live check

async function check(which) {
  const { launch } = require('./cdp');
  const CHART = path.join(ROOT, 'port', 'input', 'chart.png');
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  const files = fs.readdirSync(OUT).filter((f) => f.endsWith('.json')).map((f) => f.replace(/\.json$/, ''));
  const want = !which || which === 'all' ? files : which.split(',');
  const c = await launch({ port: 9460 });
  const rows = [];
  try {
    await c.goto('http://127.0.0.1:8123/');
    await c.waitFor('!!document.querySelector("canvas")', 45000);
    await wait(1500);
    await c.session.setFile('input[type=file][accept^="image/*, video"]', [CHART]);
    await wait(2800);
    for (const effect of want) {
      const doc = JSON.parse(fs.readFileSync(path.join(OUT, effect + '.json'), 'utf8'));
      // fresh page per effect: no layer stack to unwind, no state to leak
      await c.goto('http://127.0.0.1:8123/');
      await c.waitFor('!!document.querySelector("canvas")', 45000);
      await wait(900);
      await c.session.setFile('input[type=file][accept^="image/*, video"]', [CHART]);
      await wait(2400);
      const clicked = await c.eval(`(() => {
        const el=[...document.querySelectorAll('[data-effect-id]')].find(e=>e.dataset.effectId===${JSON.stringify(effect)});
        if(!el) return false; el.click(); return true;
      })()`);
      if (!clicked) { rows.push({ effect, error: 'no card' }); continue; }
      // heavy procedural effects mount their controls late: poll instead of
      // trusting a fixed wait, and retry the click once if nothing mounted
      let mounted = 0;
      for (let attempt = 0; attempt < 2 && !mounted; attempt++) {
        for (let i = 0; i < 20; i++) {
          await wait(400);
          mounted = await c.eval(`(() => { const b=[...document.querySelectorAll('button')].find(b=>/^skip$/i.test((b.innerText||'').trim())); if(b) b.click(); return document.querySelectorAll('#controls .param-control').length; })()`);
          if (mounted) break;
        }
        if (!mounted) {
          await c.eval(`(() => { const el=document.querySelector('[data-effect-id=${JSON.stringify(effect)}]'); if(el) el.click(); })()`);
        }
      }
      await wait(400);
      // open every collapsed group so lazily mounted rows exist
      for (let pass = 0; pass < 3; pass++) {
        const opened = await c.eval(`(() => {
          const closed=[...document.querySelectorAll('#controls [aria-expanded="false"]')].filter(e=>e.getBoundingClientRect().width>0);
          for (const e of closed) e.click();
          return closed.length;
        })()`);
        if (!opened) break;
        await wait(500);
      }
      const live = await c.eval(`(() => [...document.querySelectorAll('#controls .param-control')].map(pc => {
        const t = pc.querySelector('.param-control__title, .dropdown__label');
        const r = pc.querySelector('input.slider__range');
        const n = pc.querySelector('input[type=number]');
        return {
          label: t ? t.textContent.trim() : '',
          cls: pc.className.toString(),
          min: r ? +r.min : (n ? +n.min : null),
          max: r ? +r.max : (n ? +n.max : null),
          step: r ? +r.step : (n ? +n.step : null),
          value: r ? +r.value : (n ? +n.value : null),
        };
      }))()`);
      const mine = doc.params.filter((p) => !p.data && !p.hidden && p.kind === 'range');
      const mism = [];
      const used = new Set();
      for (const m of mine) {
        const label = String(m.label).toLowerCase();
        // several rows share a label (two "Size", several "Opacity"): take the
        // closest unused candidate by range, not the first one
        const cands = live.map((l, i) => ({ l, i }))
          .filter(({ l, i }) => !used.has(i) && l.label.toLowerCase() === label);
        if (!cands.length) {
          if (label === 'opacity' || label === 'blend') continue; // layer-level row
          mism.push(`${m.label}: missing in app`);
          continue;
        }
        const score = ({ l }) => (l.min === m.min ? 1 : 0) + (l.max === m.max ? 1 : 0) + (l.step === m.step ? 1 : 0) + (l.value === m.default ? 1 : 0);
        cands.sort((a, b) => score(b) - score(a));
        const { l: hit, i } = cands[0];
        used.add(i);
        if (m.min != null && hit.min != null && m.min !== hit.min) mism.push(`${m.label}: min ${m.min} vs ${hit.min}`);
        if (m.max != null && hit.max != null && m.max !== hit.max) mism.push(`${m.label}: max ${m.max} vs ${hit.max}`);
        if (m.step != null && hit.step != null && m.step !== hit.step) mism.push(`${m.label}: step ${m.step} vs ${hit.step}`);
        if (m.default != null && hit.value != null && m.default !== hit.value) mism.push(`${m.label}: default ${m.default} vs ${hit.value}`);
      }
      rows.push({ effect, mine: mine.length, live: live.length, mism });
      const usedLabels = new Set(mine.map((m) => String(m.label).toLowerCase()));
      const extra = live.filter((l) => /slider/.test(l.cls) && l.label && !usedLabels.has(l.label.toLowerCase()) && !/^(blend|opacity)$/i.test(l.label));
      if (extra.length) rows[rows.length - 1].extra = extra.map((e) => e.label);
    }
  } finally {
    await c.close();
  }
  let bad = 0;
  for (const r of rows) {
    if (r.error) { console.log(`${r.effect.padEnd(26)} ERROR ${r.error}`); bad++; continue; }
    const tag = r.mism.length ? 'MISMATCH' : 'ok';
    if (r.mism.length) bad++;
    console.log(`${r.effect.padEnd(26)} ${tag.padEnd(9)} params ${r.mine}/${r.live}`);
    for (const m of r.mism.slice(0, 6)) console.log('   ', m);
    if (r.extra && r.extra.length) console.log('    app-only:', r.extra.join(' | '));
  }
  console.log(bad ? `\n${bad}/${rows.length} need attention` : `\nall ${rows.length} effects agree`);
  process.exit(bad ? 1 : 0);
}

main();

'use strict';
/*
  A01 + A02: state goldens and element spec trees.

  Drives the real app in a headless Chrome over CDP (no Playwright), at a fixed
  1920x855 viewport, dpr 1, reduced motion, fonts ready, caret hidden, animations
  off. Each state starts from a fresh browser profile so IndexedDB and
  localStorage cannot leak between captures.

  Output:
    port/ui/golden/<id>.png       the golden
    port/ui/spec/<id>.json        the element tree (A02 schema)
    port/ui/states.json           manifest: id, note, media, node count, sha256

  Run:
    node mirror/capture-ui.js                all states
    node mirror/capture-ui.js --only S02,S28 one or more
    node mirror/capture-ui.js --twice S02    determinism check (two runs, compare)
*/
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { launch } = require('./cdp');

const ROOT = path.resolve(__dirname, '..');
const GOLDEN = path.join(ROOT, 'port', 'ui', 'golden');
const SPEC = path.join(ROOT, 'port', 'ui', 'spec');
const INPUT = path.join(ROOT, 'port', 'input');

const HELPERS = `
window.__cap = (() => {
  const q = (s, r) => (r || document).querySelector(s);
  const qa = (s, r) => [...(r || document).querySelectorAll(s)];
  const vis = (e) => {
    if (!e) return false;
    const r = e.getBoundingClientRect(), cs = getComputedStyle(e);
    if (r.width < 1 || r.height < 1) return false;
    if (cs.display === 'none' || cs.visibility === 'hidden' || +cs.opacity < 0.02) return false;
    return true;
  };
  const smallest = (els) => els.slice().sort((a, b) => {
    const ra = a.getBoundingClientRect(), rb = b.getBoundingClientRect();
    return ra.width * ra.height - rb.width * rb.height;
  })[0];
  const norm = (s) => (s || '').replace(/\\s+/g, ' ').trim();
  const byText = (t, root) => {
    const els = qa('button,a,label,span,div,li', root).filter(vis).filter(e => norm(e.innerText) === t);
    return smallest(els) || null;
  };
  const click = (sel) => { const e = typeof sel === 'string' ? q(sel) : sel; if (!e) throw new Error('click: no ' + sel); e.click(); return true; };
  const clickText = (t, root) => { const e = byText(t, root); if (!e) throw new Error('clickText: no ' + t); e.click(); return true; };
  const card = (kind, name) => {
    const all = qa('[data-kind=' + kind + ']');
    return all.find(e => (e.dataset.itemName || '').toLowerCase() === name.toLowerCase()) || null;
  };
  const preset = (id) => q('[data-preset-id="' + id + '"]');
  const setVal = (sel, v) => {
    const e = q(sel); if (!e) throw new Error('setVal: no ' + sel);
    const proto = e instanceof HTMLTextAreaElement ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
    Object.getOwnPropertyDescriptor(proto, 'value').set.call(e, v);
    e.dispatchEvent(new Event('input', { bubbles: true }));
    e.dispatchEvent(new Event('change', { bubbles: true }));
    return e.value;
  };
  const scrollTop = (sel, y) => { const e = q(sel); if (!e) throw new Error('scroll: no ' + sel); e.scrollTop = y; return e.scrollTop; };
  const sleep = (ms) => new Promise(r => setTimeout(r, ms));
  const settle = async () => {
    try { await document.fonts.ready; } catch (e) {}
    // every <img> complete and decoded before the frame is read. The grid has
    // 400+ covers; whichever ones are mid-fetch at read time leak 1-35/255 of
    // resampling noise into the golden, so wait for the whole set, not a race.
    for (const i of document.images) i.loading = 'eager';
    const imgs = () => [...document.images];
    const deadline = performance.now() + 20000;
    while (performance.now() < deadline && imgs().some((i) => !i.complete)) await sleep(100);
    const all = imgs();
    if (all.length) {
      await Promise.all(all.map((i) => (i.decode ? i.decode().catch(() => {}) : Promise.resolve())));
    }
    await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
    await sleep(320);
    await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
  };
  const modals = () => qa('.modal,[role=dialog]').filter(e => {
    if (!vis(e)) return false;
    const cs = getComputedStyle(e);
    return cs.pointerEvents !== 'none';
  });
  const dismiss = async () => {
    for (let i = 0; i < 3; i++) {
      const ms = modals();
      if (!ms.length) break;
      let acted = false;
      for (const m of ms) {
        const skip = [...m.querySelectorAll('button')].find(b => /^(skip|cancel|close|not now)$/i.test(norm(b.innerText)));
        if (skip) { skip.click(); acted = true; await sleep(220); continue; }
        const x = m.querySelector('[aria-label="Close"]');
        if (x) { x.click(); acted = true; await sleep(220); }
      }
      if (!acted) break;
    }
    await sleep(150);
  };
  const addEffect = async (name) => {
    const el = card('effect', name);
    if (!el) throw new Error('addEffect: no card ' + name);
    el.click();
    await sleep(1300);
    await dismiss();
  };
  const addPreset = async (id) => {
    const el = preset(id);
    if (!el) throw new Error('addPreset: no card ' + id);
    el.click();
    await sleep(1500);
    await dismiss();
  };
  return { q, qa, vis, click, clickText, byText, card, preset, setVal, scrollTop, sleep, settle, dismiss, addEffect, addPreset };
})();
'ok';
`;

const SPECFN = `(() => {
  const round = (v) => Math.round(v * 2) / 2;
  const nodes = [];
  const walk = (el, parent) => {
    const r = el.getBoundingClientRect();
    const cs = getComputedStyle(el);
    if (r.width < 0.5 || r.height < 0.5) return;
    if (cs.display === 'none' || cs.visibility === 'hidden' || +cs.opacity < 0.01) return;
    const idx = nodes.length;
    let txt = '';
    for (const n of el.childNodes) if (n.nodeType === 3) txt += n.textContent;
    txt = txt.replace(/\\s+/g, ' ').trim().slice(0, 120);
    const n = {
      p: parent,
      t: el.tagName.toLowerCase(),
      c: (el.getAttribute('class') || '').slice(0, 90),
      x: round(r.x), y: round(r.y), w: round(r.width), h: round(r.height),
      pad: cs.padding,
      gap: cs.rowGap === 'normal' ? 'normal' : cs.rowGap,
      r: cs.borderTopLeftRadius,
      bg: cs.backgroundColor,
      fg: cs.color,
      fs: Math.round(parseFloat(cs.fontSize) * 2) / 2,
      fw: +cs.fontWeight,
      lh: cs.lineHeight,
      txt: txt,
      op: Math.round(+cs.opacity * 100) / 100,
    };
    if (el.id) n.id = el.id;
    const aria = el.getAttribute('aria-label');
    if (aria) n.aria = aria;
    const name = el.getAttribute('data-item-name');
    if (name) n.item = name;
    if (el.scrollTop) n.st = Math.round(el.scrollTop);
    if (cs.overflowY === 'auto' || cs.overflowY === 'scroll') n.scroll = true;
    n.ov = [cs.overflowX, cs.overflowY];
    nodes.push(n);
    for (const ch of el.children) walk(ch, idx);
  };
  walk(document.documentElement, -1);
  return { w: innerWidth, h: innerHeight, nodes };
})()`;

const CSS = `*,*::before,*::after{animation:none!important;transition:none!important;caret-color:transparent!important}html{scroll-behavior:auto!important}`;

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

// ---------------------------------------------------------------- states

const STATES = [
  {
    id: 'S01', note: 'empty editor: no media, rail, selector, empty layers and controls',
    js: `await __cap.settle(); return 'empty';`,
  },
  {
    id: 'S02', note: 'chart loaded, selector at top (All): new presets + new effects',
    media: 'chart.png',
    js: `__cap.scrollTop('.previews', 0); await __cap.settle(); return 'loaded';`,
  },
  {
    id: 'S03', note: 'category chip ADJUST: the effect catalogue filtered',
    media: 'chart.png',
    js: `__cap.clickText('ADJUST'); await __cap.settle(); return 'adjust';`,
  },
  {
    id: 'S04', note: 'search "grain": filtered cards and the search field',
    media: 'chart.png',
    js: `__cap.click('#selector-search-toggle'); await __cap.sleep(250); __cap.setVal('#selector-search', 'grain'); await __cap.sleep(900); await __cap.settle(); return 'search';`,
  },
  {
    id: 'S05', note: 'favourites tab, empty state',
    media: 'chart.png',
    js: `__cap.click('#rail-tab-favorites'); await __cap.sleep(700); await __cap.settle(); return 'favorites';`,
  },
  {
    id: 'S06', note: 'my presets tab, empty state',
    media: 'chart.png',
    js: `__cap.click('#rail-tab-presets'); await __cap.sleep(700); await __cap.settle(); return 'presets';`,
  },
  {
    id: 'S07', note: 'selector scrolled into the effect sections (PRINT & PAPER)',
    media: 'chart.png',
    js: `__cap.scrollTop('.previews', 1400); await __cap.sleep(400); await __cap.settle(); return 'scrolled';`,
  },
  {
    id: 'S08', note: 'account menu open: plan, view profile, appearance, layout, support',
    media: 'chart.png',
    js: `__cap.click('#user-button'); await __cap.sleep(700); await __cap.settle(); return 'account';`,
  },
  {
    id: 'S09', note: 'zoom menu open from the toolbar',
    media: 'chart.png',
    js: `__cap.click('#zoom-input'); await __cap.sleep(700); await __cap.settle(); return 'zoommenu';`,
  },
  {
    id: 'S10', note: 'selector panel collapsed by dragging its handle to the minimum',
    media: 'chart.png',
    js: `await __cap.settle(); return 'ready';`,
    after: async (c) => {
      const h = await c.eval(`(() => { const e=document.getElementById('selector-resize-handle'); const r=e.getBoundingClientRect(); return {x:r.x+r.width/2,y:r.y+r.height/2}; })()`);
      await c.session.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: h.x, y: h.y });
      await c.session.send('Input.dispatchMouseEvent', { type: 'mousePressed', x: h.x, y: h.y, button: 'left', clickCount: 1 });
      for (let i = 1; i <= 8; i++) {
        await c.session.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: h.x - i * 40, y: h.y, button: 'left', buttons: 1 });
        await wait(40);
      }
      await c.session.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: h.x - 320, y: h.y, button: 'left', clickCount: 1 });
      await wait(900);
    },
  },
  {
    id: 'S11', note: 'three layers, the middle one hidden',
    media: 'chart.png',
    js: `await __cap.addEffect('Monochrome'); await __cap.addEffect('Contrast'); await __cap.addEffect('Vignette');
         const eyes = __cap.qa('.layers__icon[aria-label="Hide layer"]'); if (eyes.length > 1) eyes[1].click();
         await __cap.sleep(900); await __cap.settle(); return 'layers3';`,
  },
  {
    id: 'S12', note: 'layer actions menu: rename, duplicate, masks, order, delete',
    media: 'chart.png',
    js: `await __cap.addEffect('Monochrome');
         __cap.click('.layers__icon[aria-label="Layer actions"]');
         await __cap.sleep(700); await __cap.settle(); return 'layermenu';`,
  },
  {
    id: 'S13', note: 'controls panel with three effects stacked, top layer selected',
    media: 'chart.png',
    js: `await __cap.addEffect('Curves'); await __cap.addEffect('Halftone screen'); await __cap.addEffect('Vignette');
         const items = __cap.qa('.layers__item'); if (items[1]) items[1].click();
         await __cap.sleep(900); await __cap.settle(); return 'controls3';`,
  },
  {
    id: 'S14', note: 'stage zoomed to 200 percent through the zoom menu',
    media: 'chart.png',
    js: `__cap.click('#zoom-input'); await __cap.sleep(400); __cap.clickText('Zoom to 200%'); await __cap.sleep(1200); await __cap.settle(); return 'zoom200';`,
  },
  {
    id: 'S15', note: 'portrait image loaded: fit, different stage aspect',
    media: 'portrait.png',
    js: `await __cap.settle(); return 'portrait';`,
  },
  {
    id: 'S16', note: 'export popover, image source: format PNG / JPEG',
    media: 'chart.png',
    js: `__cap.click('#export-menu-button'); await __cap.sleep(800); await __cap.settle(); return 'exportimage';`,
  },
  {
    id: 'S17', note: 'export popover, video source: output, length, format, frame rate, quality',
    media: 'test.mp4',
    js: `await __cap.sleep(1200); const p=document.getElementById('tl-play-btn'); if(p && /pause/i.test(p.getAttribute('aria-label')||'')) p.click();
         __cap.click('#export-menu-button'); await __cap.sleep(900); await __cap.settle(); return 'exportvideo';`,
  },
  {
    id: 'S18', note: 'crop panel: size, aspect ratios, offset',
    media: 'chart.png',
    js: `__cap.click('#frame-button'); await __cap.sleep(900); await __cap.settle(); return 'crop';`,
  },
  {
    id: 'S19', note: 'save preset modal: name, cover capture, publish',
    media: 'chart.png',
    js: `await __cap.addEffect('Contrast'); __cap.click('[aria-label="Save preset"]'); await __cap.sleep(900); await __cap.settle(); return 'savepreset';`,
  },
  {
    id: 'S20', note: 'profile modal from the account menu',
    media: 'chart.png',
    js: `__cap.click('#user-button'); await __cap.sleep(500); __cap.clickText('VIEW PROFILE'); await __cap.sleep(900); await __cap.settle(); return 'profile';`,
  },
  {
    id: 'S21', note: 'add from URL prompt modal',
    media: 'chart.png',
    js: `__cap.click('#rail-tab-media'); await __cap.sleep(600); __cap.click('[aria-label="Add from URL"]'); await __cap.sleep(700); await __cap.settle(); return 'addurl';`,
  },
  {
    id: 'S22', note: 'media panel with one item, import button',
    media: 'chart.png',
    js: `__cap.click('#rail-tab-media'); await __cap.sleep(700); await __cap.settle(); return 'media';`,
  },
  {
    id: 'S23', note: 'video loaded: timeline with ruler, scrubber, transport, keyframe controls',
    media: 'test.mp4',
    js: `await __cap.sleep(1400); const p=document.getElementById('tl-play-btn'); if(p && /pause/i.test(p.getAttribute('aria-label')||'')) p.click();
         await __cap.sleep(500); await __cap.settle(); return 'timeline';`,
  },
  {
    id: 'S24', note: 'curve editor open in the controls panel',
    media: 'chart.png',
    js: `await __cap.addEffect('Curves');
         const rows = __cap.qa('#controls .param-control');
         const curve = rows.find(r => /curve/i.test(r.innerText));
         if (curve) { const h = curve.querySelector('.param-control__header') || curve; h.click(); }
         await __cap.sleep(900); await __cap.settle(); return 'curve';`,
  },
  {
    id: 'S25', note: 'layer rename: inline name field in the layers list',
    media: 'chart.png',
    js: `await __cap.addEffect('Monochrome');
         __cap.click('.layers__icon[aria-label="Layer actions"]'); await __cap.sleep(500);
         __cap.clickText('Rename'); await __cap.sleep(700); await __cap.settle(); return 'rename';`,
  },
  {
    id: 'S26', note: 'error toast after a bad URL load',
    media: 'chart.png',
    js: `__cap.click('#rail-tab-media'); await __cap.sleep(600);
         __cap.click('[aria-label="Add from URL"]'); await __cap.sleep(600);
         const ta = __cap.q('#prompt-modal textarea'); if (!ta) throw new Error('no url field');
         Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, 'value').set.call(ta, 'http://127.0.0.1:9/missing.png');
         ta.dispatchEvent(new Event('input', { bubbles: true }));
         __cap.q('#prompt-modal .confirm-modal__confirm').click();
         await __cap.sleep(250);
         return 'toast';`,
    quick: true,
  },
  {
    id: 'S27', note: 'a preset favourited: filled heart and the favourites list with one card',
    media: 'chart.png',
    js: `const fav = __cap.q('[data-kind=preset] .card__fav'); if (!fav) throw new Error('no fav button');
         fav.click(); await __cap.sleep(700);
         __cap.click('#rail-tab-favorites'); await __cap.sleep(900); await __cap.settle(); return 'fav';`,
  },
  {
    id: 'S28', note: 'preset applied, controls open on its top layer',
    media: 'chart.png',
    js: `await __cap.addPreset('line-halftone'); await __cap.sleep(900); await __cap.settle(); return 'preset';`,
  },
];

// ---------------------------------------------------------------- capture

async function capture(state) {
  const c = await launch({ port: 9500 + Math.floor(Math.random() * 300) });
  try {
    await c.goto('http://127.0.0.1:8123/');
    await c.waitFor('!!document.querySelector("canvas")', 45000);
    await wait(1200);
    await c.eval(`(() => { const s=document.createElement('style'); s.textContent=${JSON.stringify(CSS)}; document.head.appendChild(s); return 1; })()`);
    await c.eval(HELPERS);

    if (state.media) {
      const file = path.join(INPUT, state.media);
      if (!fs.existsSync(file)) throw new Error('missing media ' + file);
      await c.session.setFile('input[type=file][accept^="image/*, video"]', [file]);
      await wait(2600);
      await c.eval(`(async () => { await __cap.settle(); return 'ok'; })()`);
    }

    const ret = await c.eval(`(async () => { ${state.js} })()`);
    if (state.after) await state.after(c);

    // park the mouse off the stage, let the frame settle
    await c.session.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: 1, y: 1 });
    if (!state.quick) {
      await c.eval(`(async () => { await __cap.settle(); return 'ok'; })()`);
      await wait(400);
    } else {
      await wait(120);
    }

    const png = path.join(GOLDEN, state.id + '.png');
    await c.shot(png);

    const spec = await c.eval(SPECFN);
    fs.mkdirSync(SPEC, { recursive: true });
    const specFile = path.join(SPEC, state.id + '.json');
    fs.writeFileSync(specFile, JSON.stringify({ id: state.id, note: state.note, w: spec.w, h: spec.h, nodes: spec.nodes }));

    const sha = crypto.createHash('sha256').update(fs.readFileSync(png)).digest('hex').slice(0, 16);
    console.log(`${state.id}  ${String(spec.nodes.length).padStart(5)} nodes  ${sha}  ${ret}  ${state.note}`);
    return { id: state.id, note: state.note, media: state.media || null, w: spec.w, h: spec.h, nodes: spec.nodes.length, sha256: sha, file: 'golden/' + state.id + '.png' };
  } finally {
    await c.close();
  }
}

async function main() {
  const args = process.argv.slice(2);
  const onlyArg = args.indexOf('--only');
  const twiceArg = args.indexOf('--twice');
  const only = onlyArg >= 0 ? new Set(args[onlyArg + 1].split(',')) : null;
  const twice = twiceArg >= 0 ? args[twiceArg + 1] : null;

  fs.mkdirSync(GOLDEN, { recursive: true });
  fs.mkdirSync(SPEC, { recursive: true });

  if (twice) {
    const st = STATES.find((s) => s.id === twice);
    if (!st) throw new Error('no state ' + twice);
    const a = await capture(st);
    const ap = path.join(GOLDEN, st.id + '.png');
    const aKeep = path.join(GOLDEN, st.id + '.a.png');
    fs.copyFileSync(ap, aKeep);
    await wait(600);
    const b = await capture(st);
    const same = a.nodes === b.nodes && a.sha256 === b.sha256;
    console.log('determinism:', same ? 'IDENTICAL' : 'DIFFERS', a.nodes, b.nodes, a.sha256, b.sha256);
    console.log('first run kept at', aKeep);
    process.exit(same ? 0 : 1);
  }

  const list = STATES.filter((s) => !only || only.has(s.id));
  const manifest = [];
  for (const st of list) {
    try {
      manifest.push(await capture(st));
    } catch (e) {
      console.error(`${st.id}  FAIL  ${e.message}`);
      manifest.push({ id: st.id, note: st.note, error: e.message });
    }
  }

  if (!only) {
    fs.writeFileSync(
      path.join(ROOT, 'port', 'ui', 'states.json'),
      JSON.stringify({ viewport: { w: 1920, h: 855, dpr: 1 }, states: manifest }, null, 1) + '\n'
    );
  }
  const bad = manifest.filter((m) => m.error);
  console.log(`\n${manifest.length - bad.length}/${manifest.length} states captured`);
  if (bad.length) process.exit(1);
}

main().catch((e) => { console.error('FATAL', e); process.exit(1); });


const fs = require('fs');
const path = require('path');
const PUB = path.resolve(__dirname, '..', 'public');

function expand(fn) { return Array.isArray(fn) ? fn : [fn]; }

(async () => {
  const liveEffects = await (await fetch('https://effect.app/effects.json', { cache: 'no-store' })).json();
  const localEffects = JSON.parse(fs.readFileSync(path.join(PUB, 'effects.json'), 'utf8'));
  console.log('effects.json equal:', JSON.stringify(liveEffects) === JSON.stringify(localEffects));

  let liveShaders, localShaders;
  try { liveShaders = await (await fetch('https://effect.app/all-shaders.json', { cache: 'no-store' })).json(); }
  catch (e) { console.log('live all-shaders fetch failed:', e.message); liveShaders = null; }
  localShaders = JSON.parse(fs.readFileSync(path.join(PUB, 'all-shaders.json'), 'utf8'));

  if (liveShaders) {
    const lk = new Set(Object.keys(liveShaders));
    const gk = new Set(Object.keys(localShaders));
    const miss = [...lk].filter(k => !gk.has(k));
    const extra = [...gk].filter(k => !lk.has(k));
    console.log('shaders live/local keys:', lk.size, '/', gk.size);
    console.log('shader keys in live not local:', miss.length, JSON.stringify(miss.slice(0, 30)));
    console.log('shader keys in local not live:', extra.length, JSON.stringify(extra.slice(0, 30)));
  }

  // collect effect entries
  const entries = [];
  for (const cat of Object.values(localEffects.categories)) {
    for (const e of cat.effects || []) {
      for (const fn of expand(e.filename)) entries.push({ cat: cat.name, fn, preview: e.preview, name: e.name });
    }
  }
  console.log('total effect entries (expanded):', entries.length);

  const prevMissing = [], origMissing = [], shaderMissing = [];
  const shaderKeys = new Set(Object.keys(localShaders));
  for (const e of entries) {
    const prevRel = 'effects/' + e.preview;
    if (!fs.existsSync(path.join(PUB, prevRel))) prevMissing.push(prevRel);
    const ext = path.extname(e.preview);
    const origRel = 'effects/' + e.preview.slice(0, -ext.length) + '-orig' + ext;
    if (!fs.existsSync(path.join(PUB, origRel))) origMissing.push(origRel);
    const cand = [e.cat + '/' + e.fn, e.cat + '/' + String(e.fn).replace(/-v\d+$/, '')];
    if (!cand.some(c => shaderKeys.has(c))) shaderMissing.push(cand[0]);
  }
  console.log('missing preview files:', prevMissing.length, JSON.stringify(prevMissing.slice(0, 20)));
  console.log('missing orig previews:', origMissing.length, JSON.stringify(origMissing.slice(0, 20)));
  console.log('missing shader keys (heuristic):', shaderMissing.length, JSON.stringify(shaderMissing.slice(0, 30)));
})();

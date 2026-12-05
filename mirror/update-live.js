/**
 * update-live.js — mirror the current effect.app build into ./public
 */
const fs = require('fs');
const path = require('path');
const https = require('https');

const HOST = 'https://effect.app';
const ROOT = path.resolve(__dirname, '..');
const PUBLIC = path.join(ROOT, 'public');
const UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36';
const CONCURRENCY = 4;

const stats = { ok: 0, failed: [], skipped: [] };

function ensureDir(file) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
}

function get(url, redirects = 0) {
  return new Promise((resolve, reject) => {
    const req = https.get(url, { headers: { 'user-agent': UA, accept: '*/*', referer: HOST + '/' } }, (res) => {
      if ([301, 302, 307, 308].includes(res.statusCode) && res.headers.location) {
        res.resume();
        if (redirects > 5) return reject(new Error('too many redirects'));
        return resolve(get(new URL(res.headers.location, url).toString(), redirects + 1));
      }
      if (res.statusCode !== 200) {
        res.resume();
        const err = new Error('HTTP ' + res.statusCode);
        err.status = res.statusCode;
        return reject(err);
      }
      const chunks = [];
      res.on('data', (c) => chunks.push(c));
      res.on('end', () => resolve({ buf: Buffer.concat(chunks), type: res.headers['content-type'] || '' }));
    });
    req.on('error', reject);
    req.setTimeout(120000, () => req.destroy(new Error('timeout')));
  });
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function fetchTo(pathname, { optional = false, retries = 3 } = {}) {
  const clean = pathname.split('?')[0];
  if (!clean || clean === '/') return null;
  const dest = path.join(PUBLIC, clean);
  for (let attempt = 1; attempt <= retries; attempt++) {
    try {
      const { buf } = await get(HOST + pathname);
      ensureDir(dest);
      fs.writeFileSync(dest, buf);
      stats.ok++;
      return { dest, buf, pathname: clean };
    } catch (e) {
      if (e.status === 404) {
        if (optional || /\/(assets\/(pro|admin|export-gated)[^/]*|luts\/)/.test(clean)) {
          stats.skipped.push(clean);
          return null;
        }
        stats.failed.push(clean + ' :: 404');
        return null;
      }
      if (attempt === retries) {
        stats.failed.push(clean + ' :: ' + e.message);
        return null;
      }
      await sleep(500 * attempt);
    }
  }
  return null;
}

async function pool(items, worker) {
  const results = new Array(items.length);
  let i = 0;
  async function next() {
    while (i < items.length) {
      const idx = i++;
      results[idx] = await worker(items[idx], idx);
    }
  }
  await Promise.all(Array.from({ length: Math.min(CONCURRENCY, items.length) }, next));
  return results;
}

const ASSET_EXT = /\.(?:js|css|lutg|wasm|png|jpe?g|webp|gif|svg|json|woff2?|bin)$/i;

function extractRefs(text, fromPath) {
  const refs = new Set();
  for (const m of text.matchAll(/["'`(](\/assets\/[A-Za-z0-9_@%.\-/]+?\.(?:js|css|lutg|wasm|png|jpe?g|webp|gif|svg|json|woff2?|bin))(?:[?#][^"'`)]*)?["'`)]/g)) {
    refs.add(m[1]);
  }
  for (const m of text.matchAll(/["'`(](\.\.?\/[A-Za-z0-9_@%.\-/]+?\.(?:js|css|lutg|wasm|png|jpe?g|webp|gif|svg|json|woff2?))["'`)]/g)) {
    const resolved = path.posix.normalize(path.posix.join(path.posix.dirname(fromPath), m[1]));
    refs.add(resolved.startsWith('/') ? resolved : '/' + resolved);
  }
  if (/\.css$/i.test(fromPath)) {
    for (const m of text.matchAll(/url\(\s*["']?([^"')]+)["']?\s*\)/g)) {
      const u = m[1];
      if (/^(data:|https?:)/.test(u)) continue;
      const resolved = u.startsWith('/') ? u : path.posix.normalize(path.posix.join(path.posix.dirname(fromPath), u));
      refs.add(resolved.startsWith('/') ? resolved : '/' + resolved);
    }
  }
  return [...refs].filter((r) => ASSET_EXT.test(r));
}

async function crawlAssets(entryRefs) {
  const seen = new Set();
  const queue = [...entryRefs];
  while (queue.length) {
    const batch = queue.splice(0, CONCURRENCY).filter((r) => !seen.has(r));
    batch.forEach((r) => seen.add(r));
    const results = await Promise.all(batch.map((r) => fetchTo(r)));
    for (const res of results) {
      if (!res || !/\.(js|css|html|svg|json)$/i.test(res.pathname)) continue;
      const text = res.buf.toString('utf8');
      for (const child of extractRefs(text, res.pathname)) if (!seen.has(child)) queue.push(child);
    }
  }
  return seen;
}

function patchJsFiles(files) {
  const replacements = [
    ['https://cdn.effect.app/start/', '/start/'],
    ['https://cdn.effect.app/effects/', '/effects/'],
    ['https://effect.app/effects/', '/effects/'],
    ['https://cdn.effect.app/assets/', '/assets/'],
  ];
  let patched = 0;
  for (const ref of files) {
    if (!/\.js$/i.test(ref)) continue;
    const file = path.join(PUBLIC, ref);
    if (!fs.existsSync(file)) continue;
    let src = fs.readFileSync(file, 'utf8');
    const before = src;
    for (const [from, to] of replacements) src = src.split(from).join(to);
    if (src !== before) {
      fs.writeFileSync(file, src);
      patched++;
    }
  }
  return patched;
}

function expectedEffectFiles(fx) {
  const targets = new Set();
  for (const cat of fx.categories || []) {
    for (const e of cat.effects || []) {
      if (typeof e.preview === 'string') {
        targets.add('/effects/' + e.preview);
        if (!e.archived) targets.add('/effects/' + e.preview.replace(/\.[a-z0-9]+$/i, '-orig$&'));
      }
      for (const k of Object.keys(e)) {
        if (/^iChannel\d$/.test(k) && typeof e[k] === 'string') targets.add('/effects/' + e[k]);
      }
    }
  }
  return [...targets];
}

async function mirrorEffectAssets(fx) {
  const targets = expectedEffectFiles(fx);
  await pool(targets, (t) => fetchTo(t, { optional: /-orig\./i.test(t) }));
}

async function mirrorStartImages(html, bundleText) {
  const urls = new Set();
  for (const src of [html, bundleText]) {
    for (const m of src.matchAll(/https:\/\/cdn\.effect\.app\/start\/([A-Za-z0-9_@%.\-]+\.(?:jpg|jpeg|png|webp))/g)) urls.add(m[1]);
  }
  await pool([...urls], (f) => fetchTo('/start/' + f, { optional: true }));
  return urls.size;
}

function buildIndex(html) {
  html = html.replace(/\s*<script>\s*\(function \(\) \{[\s\S]*?explore_redirected[\s\S]*?<\/script>/, '\n');
  html = html.replace(/\s*<script>\(function\(w,d,s,l,i\)\{[\s\S]*?googletagmanager\.com[\s\S]*?<\/script>/, '\n');
  const cleanup = `<script>
    if ('serviceWorker' in navigator) {
      navigator.serviceWorker.getRegistrations().then(function (rs) {
        rs.forEach(function (r) { r.unregister(); });
      });
      if (window.caches) caches.keys().then(function (keys) { keys.forEach(function (k) { caches.delete(k); }); });
    }
  </script>`;
  html = html.replace('</head>', cleanup + '\n</head>');
  return html;
}

async function main() {
  const home = await get(HOST + '/');
  let html = home.buf.toString('utf8');
  console.log('index.html', html.length, 'bytes');

  const entry = extractRefs(html, '/index.html');
  const assets = await crawlAssets(entry);
  console.log('assets crawled', assets.size, 'ok', stats.ok);

  const localBundle = [...assets]
    .filter((a) => a.startsWith('/assets/index-') && a.endsWith('.js'))
    .map((a) => path.join(PUBLIC, a))
    .sort((a, b) => (fs.existsSync(b) ? fs.statSync(b).size : 0) - (fs.existsSync(a) ? fs.statSync(a).size : 0))[0];
  const bundleText = localBundle && fs.existsSync(localBundle) ? fs.readFileSync(localBundle, 'utf8') : '';

  await fetchTo('/effects.json');
  await fetchTo('/effects/all-shaders.bin');

  const fx = JSON.parse(fs.readFileSync(path.join(PUBLIC, 'effects.json'), 'utf8'));
  console.log('effects:', fx.categories.reduce((n, c) => n + c.effects.length, 0));
  await mirrorEffectAssets(fx);

  const startCount = await mirrorStartImages(html, bundleText);
  console.log('start images referenced', startCount);

  const patched = patchJsFiles(assets);
  console.log('js files rewritten for local paths', patched);

  fs.writeFileSync(path.join(PUBLIC, 'index.html'), buildIndex(html));

  const missing = expectedEffectFiles(fx).filter((t) => !fs.existsSync(path.join(PUBLIC, t)));
  console.log('effect files expected', expectedEffectFiles(fx).length, 'missing', missing.length);
  if (missing.length) console.log(missing.join('\n'));

  console.log('failed', stats.failed.length);
  stats.failed.forEach((f) => console.log('  -', f));
  console.log('skipped (known optional)', stats.skipped.length);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});

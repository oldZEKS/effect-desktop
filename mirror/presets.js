/* Mirror the public preset feed and its covers.

   Live serves /api/presets/public (134 entries) and /api/presets/tags. Covers
   live on cdn.effect.app/shared/<share_id>.{jpg,mp4}. The local build serves
   the JSON from public/api-presets-public.json and must not touch the CDN, so
   every cover is downloaded into public/shared/ and both cover URLs are
   rewritten to local paths. Usernames are de-branded like the rest of the
   mirror. Idempotent: existing files are reused, JSON is rewritten each run.

   Transfers go through curl: the CDN rejects Node's TLS fingerprint after a
   burst, curl with a browser UA answers in under a second.
*/
const fs = require('fs');
const path = require('path');
const { execFile } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const PUBLIC = path.join(ROOT, 'public');
const SHARED = path.join(PUBLIC, 'shared');
const HOST = 'https://effect.app';
const UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36';

function curl(args) {
  return new Promise((resolve, reject) => {
    execFile('curl.exe', ['--silent', '--show-error', '--fail', '--location', '--max-time', '60', '-A', UA, ...args], { maxBuffer: 64 * 1024 * 1024 }, (err, stdout, stderr) => {
      if (err) return reject(new Error(stderr.trim() || err.message));
      resolve(stdout);
    });
  });
}

function extOf(url) {
  const m = /\.([a-z0-9]+)(?:\?|$)/i.exec(url);
  return m ? '.' + m[1].toLowerCase() : '.jpg';
}

(async () => {
  fs.mkdirSync(SHARED, { recursive: true });

  const [pJson, tJson] = await Promise.all([
    curl([HOST + '/api/presets/public']),
    curl([HOST + '/api/presets/tags']),
  ]);
  const presets = JSON.parse(pJson);
  const tags = JSON.parse(tJson);
  console.log('presets', presets.length, 'tags', tags.length);

  let downloaded = 0;
  let reused = 0;
  let bytes = 0;
  const failures = [];

  const jobs = [];
  for (const p of presets) {
    const url = p.cover_url || p.shared_cover_url;
    if (!url) continue;
    const base = p.share_id || String(p.id);
    const rel = '/shared/' + base + extOf(url);
    jobs.push({ p, url, base, rel, file: path.join(PUBLIC, rel) });
  }

  let done = 0;
  const width = 6;
  for (let i = 0; i < jobs.length; i += width) {
    await Promise.all(
      jobs.slice(i, i + width).map(async ({ p, url, base, rel, file }) => {
        if (fs.existsSync(file) && fs.statSync(file).size > 0) {
          reused++;
        } else {
          try {
            await curl(['-o', file, url]);
            bytes += fs.statSync(file).size;
            downloaded++;
          } catch (e) {
            failures.push(base + ' ' + e.message);
          }
        }
        if (fs.existsSync(file) && fs.statSync(file).size > 0) {
          p.cover_url = rel;
          p.shared_cover_url = rel;
        }
        done++;
        if (done % 20 === 0) console.log('  progress', done + '/' + jobs.length);
      })
    );
  }

  for (const p of presets) if (p.username === 'EFFECT.APP') p.username = 'Local';

  // Derived cover files the cards request: `<base>-orig.<ext>` for image covers
  // with has_cover_orig, `<base>-poster.jpg` for video covers. Missing ones are
  // expected; the card falls back to the cover itself.
  const variants = [];
  for (const p of presets) {
    const url = p.shared_cover_url || p.cover_url;
    if (!url || !url.startsWith('/shared/')) continue;
    const isVideo = /^video\//.test(p.cover_mime || '');
    const base = url.slice('/shared/'.length).replace(/\.[a-z0-9]+$/i, '');
    if (isVideo) variants.push({ rel: '/shared/' + base + '-poster.jpg', from: '/shared/' + base + '.mp4' });
    else if (p.has_cover_orig) variants.push({ rel: '/shared/' + base + '-orig' + (/\.[a-z0-9]+$/i.exec(url)[0] || '.jpg'), from: url });
  }

  // The CDN names are derived from the live URL, so rewrite them back.
  const liveBase = 'https://cdn.effect.app';
  let vDone = 0;
  let vGot = 0;
  for (let i = 0; i < variants.length; i += width) {
    await Promise.all(
      variants.slice(i, i + width).map(async ({ rel, from }) => {
        const file = path.join(PUBLIC, rel);
        if (!fs.existsSync(file)) {
          const liveUrl = from.startsWith('/shared/') ? liveBase + from : from;
          const candidate = rel.includes('-poster.')
            ? liveUrl.replace(/\.[a-z0-9]+$/i, '') + '-poster.jpg'
            : liveUrl.replace(/(\.[a-z0-9]+)$/i, '-orig$1');
          try {
            await curl(['-o', file, candidate]);
            vGot++;
          } catch {
            /* optional */
          }
        }
        vDone++;
        if (vDone % 40 === 0) console.log('  variants', vDone + '/' + variants.length);
      })
    );
  }
  console.log('cover variants:', vGot, 'new of', variants.length);

  fs.writeFileSync(path.join(PUBLIC, 'api-presets-public.json'), JSON.stringify(presets));
  fs.writeFileSync(path.join(PUBLIC, 'api-presets-tags.json'), JSON.stringify(tags));

  const missing = presets.filter((p) => {
    const rel = p.cover_url || '';
    return !rel.startsWith('/shared/') || !fs.existsSync(path.join(PUBLIC, rel));
  });

  console.log('covers: downloaded', downloaded, 'reused', reused, 'new MB', (bytes / 1048576).toFixed(1));
  console.log('missing covers:', missing.length, missing.slice(0, 8).map((p) => p.share_id).join(', '));
  if (failures.length) console.log('failures:', failures.length, failures.slice(0, 8));
  if (missing.length) process.exitCode = 2;
})();

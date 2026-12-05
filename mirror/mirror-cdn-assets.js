const fs = require('fs');
const path = require('path');
const https = require('https');

const ROOT = path.resolve(__dirname, '..');
const PUBLIC = path.join(ROOT, 'public');
const UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36';
const CDN = 'https://cdn.effect.app';
const ORIGIN = 'https://effect.app';
const REMOTE_BUNDLE = path.join(process.env.TEMP, 'effect_remote', 'index-BYavwHzb.js');

function get(url, redirects = 0) {
  return new Promise((resolve, reject) => {
    https
      .get(url, { headers: { 'user-agent': UA } }, (res) => {
        if ([301, 302, 307, 308].includes(res.statusCode) && res.headers.location) {
          res.resume();
          if (redirects > 5) return reject(new Error('redirects'));
          return resolve(get(new URL(res.headers.location, url).toString(), redirects + 1));
        }
        if (res.statusCode !== 200) {
          res.resume();
          const e = new Error('HTTP ' + res.statusCode);
          e.status = res.statusCode;
          return reject(e);
        }
        const chunks = [];
        res.on('data', (c) => chunks.push(c));
        res.on('end', () => resolve(Buffer.concat(chunks)));
      })
      .on('error', reject)
      .setTimeout(60000, function () {
        this.destroy(new Error('timeout'));
      });
  });
}

async function main() {
  const src = fs.existsSync(REMOTE_BUNDLE) ? fs.readFileSync(REMOTE_BUNDLE, 'utf8') : await get(ORIGIN + '/assets/index-BYavwHzb.js').then((b) => b.toString('utf8'));

  const wanted = new Set();
  for (const m of src.matchAll(/https:\/\/cdn\.effect\.app\/(?:start|changelog|img)\/[A-Za-z0-9_@%.\-]+\.(?:jpg|jpeg|png|webp|svg|gif|mp4)/g)) {
    wanted.add(m[0].replace('https://cdn.effect.app', ''));
  }
  // also relative forms that may already be local
  for (const m of src.matchAll(/['"](\/(?:start|changelog|img)\/[A-Za-z0-9_@%.\-]+\.(?:jpg|jpeg|png|webp|svg|gif|mp4))/g)) wanted.add(m[1]);

  let ok = 0;
  const failed = [];
  for (const rel of [...wanted].sort()) {
    const dest = path.join(PUBLIC, rel);
    if (fs.existsSync(dest)) {
      ok++;
      continue;
    }
    const order = rel.startsWith('/img/') ? [ORIGIN, CDN] : [CDN, ORIGIN];
    let done = false;
    for (const host of order) {
      try {
        const buf = await get(host + rel);
        fs.mkdirSync(path.dirname(dest), { recursive: true });
        fs.writeFileSync(dest, buf);
        ok++;
        done = true;
        break;
      } catch {}
    }
    if (!done) failed.push(rel);
  }
  console.log('wanted', wanted.size, 'ok', ok, 'failed', failed.length);
  failed.forEach((f) => console.log('  -', f));
}

main();


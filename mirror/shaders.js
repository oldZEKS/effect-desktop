/* Extract plaintext shader sources for the C port.

   The site serves shaders AES-GCM encrypted: base64 of
     iv(12) | salt(16) | ciphertext+tag
   with the key = SHA-256(effects.json text as fetched), and the plaintext
   gzipped. That is exactly what public/shader-preloader.js does at runtime;
   this script does it at build time so the port gets real GLSL.

   Two outputs:
     port/shaders/<filename>.glsl   plaintext, for the C port
     public/effects/<Cat>/<filename>.glsl   refreshed ciphertext, so the
                                            local mirror matches the live key

   Run: node mirror/shaders.js
*/
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const zlib = require('zlib');
const { execFile } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const PUBLIC = path.join(ROOT, 'public');
const PORT = path.join(ROOT, 'port');
const HOST = 'https://effect.app';
const UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36';

const { subtle } = crypto.webcrypto;

function curl(args) {
  return new Promise((resolve, reject) => {
    execFile(
      'curl.exe',
      ['--silent', '--show-error', '--fail', '--location', '--max-time', '60', '-A', UA, '-H', 'referer: ' + HOST + '/', ...args],
      { maxBuffer: 32 * 1024 * 1024 },
      (err, stdout, stderr) => {
        if (err) return reject(new Error(stderr.trim() || err.message));
        resolve(stdout);
      }
    );
  });
}

async function fetchText(url) {
  return curl([url]);
}

async function keyFrom(effectsText) {
  const hash = await subtle.digest('SHA-256', new TextEncoder().encode(effectsText));
  return subtle.importKey('raw', hash, { name: 'AES-GCM' }, false, ['decrypt']);
}

async function decryptShader(key, b64) {
  const enc = Buffer.from(b64.trim(), 'base64');
  if (enc.length < 45) throw new Error('too short');
  const iv = enc.subarray(0, 12);
  const salt = enc.subarray(12, 28);
  const ct = enc.subarray(28);
  const data = Buffer.concat([ct, salt]);
  const plain = Buffer.from(await subtle.decrypt({ name: 'AES-GCM', iv, tagLength: 128 }, key, data));
  try {
    return zlib.gunzipSync(plain).toString('utf8');
  } catch {
    return plain.toString('utf8');
  }
}

(async () => {
  const effectsText = await fetchText(HOST + '/effects.json');
  const effects = JSON.parse(effectsText);
  const key = await keyFrom(effectsText);

  // `filename` is a comma list for multi-pass effects: "thermal-1,thermal-2,thermal-3".
  const effectsByShader = new Map();
  const jobs = [];
  for (const cat of effects.categories) {
    for (const e of cat.effects) {
      for (const filename of String(e.filename).split(',').map((s) => s.trim()).filter(Boolean)) {
        if (!effectsByShader.has(filename)) {
          effectsByShader.set(filename, []);
          jobs.push({ filename, category: cat.name });
        }
        effectsByShader.get(filename).push({ name: e.name, category: cat.name, archived: !!e.archived, effect: e.filename });
      }
    }
  }
  console.log('effects', effects.categories.reduce((a, c) => a + c.effects.length, 0), '| shaders', jobs.length, '| categories', effects.categories.length);

  fs.mkdirSync(path.join(PORT, 'shaders'), { recursive: true });
  fs.mkdirSync(path.join(PORT, 'data'), { recursive: true });

  const index = [];
  const failures = [];
  let ok = 0;
  let bytes = 0;

  const width = 4;
  for (let i = 0; i < jobs.length; i += width) {
    await Promise.all(
      jobs.slice(i, i + width).map(async (job) => {
        let cipher;
        try {
          cipher = await curl([`${HOST}/effects/${job.filename}.glsl`]);
        } catch (e) {
          failures.push(job.filename + ' fetch ' + e.message.slice(0, 40));
          return;
        }
        let plain;
        try {
          plain = await decryptShader(key, cipher);
        } catch (e) {
          failures.push(job.filename + ' decrypt ' + e.message.slice(0, 40));
          return;
        }
        fs.writeFileSync(path.join(PORT, 'shaders', job.filename + '.glsl'), plain);
        const pubDir = path.join(PUBLIC, 'effects', job.category);
        fs.mkdirSync(pubDir, { recursive: true });
        fs.writeFileSync(path.join(pubDir, job.filename + '.glsl'), cipher.trim());

        const uniforms = [...plain.matchAll(/^\s*uniform\s+([\w]+)\s+([\w,\s\[\]]+);/gm)].map((m) => ({
          type: m[1],
          name: m[2].split(',')[0].trim().split('[')[0],
        }));
        const gips = /@gips_version=(\d+)/.exec(plain);
        const textures = [...new Set([...plain.matchAll(/iChannel(\d+)/g)].map((m) => Number(m[1])))].sort();
        const owners = effectsByShader.get(job.filename) || [];
        index.push({
          filename: job.filename,
          effects: owners.map((o) => o.name),
          effectIds: [...new Set(owners.map((o) => o.effect))],
          category: job.category,
          archived: owners.every((o) => o.archived),
          shader: 'shaders/' + job.filename + '.glsl',
          gipsVersion: gips ? Number(gips[1]) : null,
          lines: plain.split('\n').length,
          bytes: Buffer.byteLength(plain),
          uniforms,
          channels: textures,
        });
        ok++;
        bytes += Buffer.byteLength(plain);
      })
    );
    if ((i + width) % 20 < width) console.log('  progress', Math.min(i + width, jobs.length) + '/' + jobs.length);
  }

  index.sort((a, b) => (a.category + '/' + a.filename).localeCompare(b.category + '/' + b.filename));
  fs.writeFileSync(path.join(PORT, 'data', 'effects.json'), effectsText);
  fs.writeFileSync(path.join(PORT, 'data', 'shaders.json'), JSON.stringify(index, null, 1));

  // Drop .glsl files left by earlier crawls. They were encrypted against an
  // older effects.json, so the current key cannot open them and the app would
  // log a decrypt failure for each.
  const keep = new Set(jobs.map((j) => path.join(PUBLIC, 'effects', j.category, j.filename + '.glsl')));
  let pruned = 0;
  const walkGlsl = (dir) => {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, e.name);
      if (e.isDirectory()) walkGlsl(p);
      else if (e.name.endsWith('.glsl') && !keep.has(p)) {
        fs.unlinkSync(p);
        pruned++;
      }
    }
  };
  walkGlsl(path.join(PUBLIC, 'effects'));

  console.log('decrypted', ok + '/' + jobs.length, '|', (bytes / 1024).toFixed(0), 'KB of GLSL');
  console.log('uniforms seen:', new Set(index.flatMap((e) => e.uniforms.map((u) => u.type))).size, 'types');
  console.log('pruned stale .glsl:', pruned);
  if (failures.length) {
    console.log('failures', failures.length, failures.slice(0, 10));
    process.exitCode = 2;
  }
})();

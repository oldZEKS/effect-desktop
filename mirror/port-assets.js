/* Assemble the port asset tree from the local mirror.

   port/
     shaders/<filename>.glsl      plaintext, written by mirror/shaders.js
     data/effects.json            effect manifest (copied from live, verbatim)
     data/shaders.json            per-shader index: uniforms, channels, owners
     data/presets.json            134 community presets
     data/presets-tags.json       4 tag groups
     data/luts/*.lutg             4 LUTs (classic, instant-to, vintage, infrared)
     data/film/*.bin              32 film response curves (bw, classic, vintage)
     textures/                    shader channel textures, fetched separately
                                  (88 MB, not in git)

   Textures are copied from public/effects/** because the mirror already holds
   them; --textures does that, otherwise the tree stays light enough for git.

   Run: node mirror/port-assets.js [--textures]
*/
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const PUBLIC = path.join(ROOT, 'public');
const PORT = path.join(ROOT, 'port');
const withTextures = process.argv.includes('--textures');

function copy(src, dst) {
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(src, dst);
}

function walk(dir, filter, out = []) {
  if (!fs.existsSync(dir)) return out;
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, filter, out);
    else if (filter(p)) out.push(p);
  }
  return out;
}

fs.mkdirSync(PORT, { recursive: true });

// manifests
copy(path.join(PUBLIC, 'effects.json'), path.join(PORT, 'data', 'effects.json'));
copy(path.join(PUBLIC, 'api-presets-public.json'), path.join(PORT, 'data', 'presets.json'));
copy(path.join(PUBLIC, 'api-presets-tags.json'), path.join(PORT, 'data', 'presets-tags.json'));

// LUTs
const luts = fs.readdirSync(path.join(PUBLIC, 'assets')).filter((f) => f.endsWith('.lutg'));
for (const l of luts) copy(path.join(PUBLIC, 'assets', l), path.join(PORT, 'data', 'luts', l));

// film response curves
const bins = walk(path.join(PUBLIC, 'effects', 'Film'), (p) => p.endsWith('.bin'));
let binBytes = 0;
for (const b of bins) {
  const rel = path.relative(path.join(PUBLIC, 'effects', 'Film'), b);
  copy(b, path.join(PORT, 'data', 'film', rel));
  binBytes += fs.statSync(b).size;
}

// shader channel textures: referenced by iChannelN in the GLSL, resolved by
// the app to public/effects/<Category>/<name>.{jpg,png,webp} and the shared
// texture pool under public/effects/users/effect-app/textures.
let texFiles = 0;
let texBytes = 0;
if (withTextures) {
  const textures = walk(path.join(PUBLIC, 'effects'), (p) => /\.(jpg|jpeg|png|webp)$/i.test(p));
  for (const t of textures) {
    const rel = path.relative(path.join(PUBLIC, 'effects'), t);
    copy(t, path.join(PORT, 'textures', rel));
    texFiles++;
    texBytes += fs.statSync(t).size;
  }
}

const shaders = fs.existsSync(path.join(PORT, 'shaders')) ? fs.readdirSync(path.join(PORT, 'shaders')).length : 0;
const kb = (n) => (n / 1024).toFixed(0) + ' KB';
console.log('shaders', shaders);
console.log('luts', luts.length);
console.log('film curves', bins.length, kb(binBytes));
if (withTextures) console.log('textures', texFiles, (texBytes / 1048576).toFixed(1) + ' MB');
else console.log('textures skipped (run with --textures)');

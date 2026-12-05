// Reachability sweep for public/assets: the live entry is public/index.html.
// A file is kept if its name appears in index.html or in any kept asset.
// Comments are stripped only in hand-written stand-ins (files that start with
// a comment) — never in minified bundles, where '//' can appear inside a line.
const fs = require('fs');
const path = require('path');

const PUBLIC = path.resolve(__dirname, '..', 'public');
const ASSETS = path.join(PUBLIC, 'assets');

const names = fs.readdirSync(ASSETS).filter((f) => /\.(js|css)$/.test(f));
const keep = new Set();
const html = fs.readFileSync(path.join(PUBLIC, 'index.html'), 'utf8');
for (const n of names) if (html.includes(n)) keep.add(n);

function textOf(n) {
  let s = fs.readFileSync(path.join(ASSETS, n), 'utf8');
  if (/^\s*(\/\/|\/\*)/.test(s)) {
    s = s.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/[^\n]*/g, '');
  }
  return s;
}

let changed = true;
while (changed) {
  changed = false;
  for (const n of [...keep]) {
    let s;
    try {
      s = textOf(n);
    } catch {
      continue;
    }
    for (const m of names) {
      if (!keep.has(m) && s.includes(m)) {
        keep.add(m);
        changed = true;
      }
    }
  }
}

const orphans = names.filter((n) => !keep.has(n));
const total = orphans.reduce((a, n) => a + fs.statSync(path.join(ASSETS, n)).size, 0);
console.log('kept:', keep.size, 'orphans:', orphans.length, 'bytes:', total);
for (const o of orphans.sort()) console.log('  orphan', o);
fs.writeFileSync(path.join(__dirname, 'orphans.json'), JSON.stringify(orphans, null, 2));

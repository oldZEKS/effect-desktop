'use strict';
/*
  Validates the oracle tree against its manifest and, optionally, against a
  build's renders.

    node mirror/check-oracle.js                 integrity only
    node mirror/check-oracle.js --dir <path>    diff a build's renders
    node mirror/check-oracle.js --dir <path> --only bloom,scatter

  Integrity: every entry has a png, the sha256 matches the manifest, and the
  recorded mean/p99 still describe the file on disk. A manifest that has drifted
  from its pixels is worse than no manifest.

  Diff mode: mean <= 1/255 and p99 <= 2/255 per effect, the T29 gate.
*/
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { decode, diff } = require('./png');

const ROOT = path.resolve(__dirname, '..');
const ORACLE = path.join(ROOT, 'port', 'effects', 'oracle');
const INPUT = path.join(ROOT, 'port', 'input', 'chart.png');

const args = process.argv.slice(2);
const dirArg = args.indexOf('--dir');
const onlyArg = args.indexOf('--only');
const dir = dirArg >= 0 ? path.resolve(args[dirArg + 1]) : null;
const only = onlyArg >= 0 ? new Set(args[onlyArg + 1].split(',')) : null;

const index = JSON.parse(fs.readFileSync(path.join(ORACLE, 'index.json'), 'utf8'));
const chart = decode(fs.readFileSync(INPUT));

if (!dir) {
  let bad = 0, missing = 0;
  for (const e of index.entries) {
    if (e.error) { console.log(`${e.id.padEnd(24)} SKIP  ${e.error}`); continue; }
    const p = path.join(ORACLE, e.file);
    if (!fs.existsSync(p)) { console.log(`${e.id.padEnd(24)} MISSING ${e.file}`); missing++; continue; }
    const buf = fs.readFileSync(p);
    const sha = crypto.createHash('sha256').update(buf).digest('hex').slice(0, 16);
    const d = diff(decode(buf), chart);
    const drift = Math.abs(d.mean - e.mean) > 0.01 || d.p99 !== e.p99 || sha !== e.sha256;
    if (drift) {
      bad++;
      console.log(`${e.id.padEnd(24)} DRIFT  sha ${sha} vs ${e.sha256}  mean ${d.mean.toFixed(2)} vs ${e.mean}  p99 ${d.p99} vs ${e.p99}`);
    }
  }
  console.log(`\n${index.entries.length} entries, ${bad} drifted, ${missing} missing`);
  process.exit(bad || missing ? 1 : 0);
}

// ---------------------------------------------------------------- diff mode
const files = fs.readdirSync(dir).filter((f) => f.endsWith('.png'));
const rows = [];
let fail = 0;
for (const e of index.entries) {
  if (e.error) continue;
  if (only && !only.has(e.id)) continue;
  const mine = files.find((f) => f === e.id + '.png') || files.find((f) => f.startsWith(e.id));
  if (!mine) { rows.push({ id: e.id, err: 'no render' }); fail++; continue; }
  const d = diff(path.join(dir, mine), path.join(ORACLE, e.file));
  const ok = d.mean <= 1 && d.p99 <= 2;
  if (!ok) fail++;
  rows.push({ id: e.id, ...d, ok });
}
for (const r of rows.sort((a, b) => (b.mean ?? 999) - (a.mean ?? 999))) {
  if (r.err) { console.log(`${r.id.padEnd(24)} ${r.err}`); continue; }
  console.log(`${r.id.padEnd(24)} ${r.ok ? 'pass' : 'FAIL'}  mean ${r.mean.toFixed(3)}  p99 ${r.p99}  max ${r.max}`);
}
console.log(`\n${rows.length - fail}/${rows.length} within mean<=1 p99<=2`);
process.exit(fail ? 1 : 0);

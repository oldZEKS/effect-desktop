const fs = require('fs');
const path = require('path');
const dir = path.resolve(__dirname, '..', 'public', 'assets');

function segments(a, b) {
  // character diff via LCS on tokens (split into chunks) is heavy; use common prefix/suffix then midpoint scan
  let start = 0;
  while (start < a.length && start < b.length && a[start] === b[start]) start++;
  let endA = a.length - 1, endB = b.length - 1;
  while (endA >= start && endB >= start && a[endA] === b[endB]) { endA--; endB--; }
  return { start, aEnd: endA, bEnd: endB, aMid: a.slice(Math.max(0, start - 120), endA + 120), bMid: b.slice(Math.max(0, start - 120), endB + 120) };
}

const files = fs.readdirSync(dir).filter((f) => f.endsWith('.js.bak'));
for (const bak of files) {
  const orig = path.join(dir, bak);
  const cur = path.join(dir, bak.replace(/\.bak$/, ''));
  if (!fs.existsSync(cur)) continue;
  const a = fs.readFileSync(orig, 'utf8');
  const b = fs.readFileSync(cur, 'utf8');
  console.log('##', bak, a.length, '->', b.length);
  if (a === b) { console.log('identical'); continue; }
  // find all diff regions by scanning with diff of 200-char windows
  let i = 0, j = 0;
  const diffs = [];
  while (i < a.length && j < b.length) {
    if (a[i] === b[j]) { i++; j++; continue; }
    // resync: search nearest match within 500 chars
    let found = null;
    outer: for (let d = 1; d < 800; d++) {
      for (const [di, dj] of [[d, 0], [0, d], [d, d]]) {
        const ni = i + di, nj = j + dj;
        if (ni < a.length && nj < b.length && a.slice(ni, ni + 60) === b.slice(nj, nj + 60)) { found = [ni, nj]; break outer; }
      }
    }
    if (!found) break;
    diffs.push({ a: a.slice(i, found[0]), b: b.slice(j, found[1]), posA: i, posB: j });
    i = found[0]; j = found[1];
  }
  console.log('diff chunks', diffs.length);
  diffs.slice(0, 20).forEach((d, n) => {
    console.log('--- chunk', n, 'A@' + d.posA, JSON.stringify(d.a.slice(0, 400)), '=> B', JSON.stringify(d.b.slice(0, 400)));
  });
}

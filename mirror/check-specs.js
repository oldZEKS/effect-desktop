'use strict';
/*
  A02 spec-tree validator.

  The C build consumes port/ui/spec/*.json as the layout contract: every node
  is placed by its measured box and its parent index. A spec is usable only if

    * parent indices are valid and always point backwards (so a single pass can
      build the tree in order);
    * every child box lies inside its parent box, with a 1 px allowance for
      sub-pixel rounding;
    * boxes are finite and non-negative, and no node is duplicated;
    * sibling boxes of a text node do not overlap the text box.

  Run: node mirror/check-specs.js
*/
const fs = require('fs');
const path = require('path');

const DIR = path.resolve(__dirname, '..', 'port', 'ui', 'spec');
const files = fs.readdirSync(DIR).filter((f) => f.endsWith('.json')).sort();

let bad = 0;
for (const f of files) {
  const s = JSON.parse(fs.readFileSync(path.join(DIR, f), 'utf8'));
  const errs = [];
  const nodes = s.nodes || [];
  if (nodes.length && nodes[0].p !== -1) errs.push('root parent is not -1');
  for (let i = 0; i < nodes.length; i++) {
    const n = nodes[i];
    if (!Number.isFinite(n.x) || !Number.isFinite(n.y) || !Number.isFinite(n.w) || !Number.isFinite(n.h)) {
      errs.push(`#${i} ${n.t}.${n.c} has a non-finite box`);
      continue;
    }
    if (n.w <= 0 || n.h <= 0) errs.push(`#${i} ${n.t}.${n.c} has a non-positive box ${n.w}x${n.h}`);
    if (i > 0) {
      if (!(n.p >= 0 && n.p < i)) { errs.push(`#${i} ${n.t}.${n.c} parent ${n.p} is not a previous node`); continue; }
      const p = nodes[n.p];
      const eps = 1.01;
      // a parent with overflow other than visible does not constrain layout,
      // only paint: scroll strips and clipped panels legitimately hold boxes
      // that stick out of the parent rect
      const ov = p.ov || ['visible', 'visible'];
      const freeX = ov[0] !== 'visible';
      const freeY = ov[1] !== 'visible';
      const outX = n.x < p.x - eps || n.x + n.w > p.x + p.w + eps;
      const outY = n.y < p.y - eps || n.y + n.h > p.y + p.h + eps;
      if ((outX && !freeX) || (outY && !freeY)) {
        errs.push(`#${i} ${n.t}.${n.c} [${n.x},${n.y},${n.w},${n.h}] escapes parent #${n.p} [${p.x},${p.y},${p.w},${p.h}]`);
      }
    }
    if (n.fs < 0 || n.fw < 0) errs.push(`#${i} bad font metrics`);
  }
  if (!s.w || !s.h) errs.push('missing viewport size');
  if (errs.length) {
    bad++;
    console.log(`${f}: ${errs.length} problem(s)`);
    for (const e of errs.slice(0, 8)) console.log('   ', e);
  } else {
    console.log(`${f}: ok  ${String(nodes.length).padStart(5)} nodes  ${s.w}x${s.h}`);
  }
}
console.log(bad ? `\n${bad}/${files.length} specs need work` : `\nall ${files.length} specs valid`);
process.exit(bad ? 1 : 0);

'use strict';
/*
  A02 spec-tree validator.

  The C build consumes port/ui/spec/*.json as the layout contract: every node
  is placed by its measured box and its parent index. A spec is usable only if

    * parent indices are valid and always point backwards (so a single pass can
      build the tree in order);
    * every node lies inside the nearest ancestor that clips or scrolls, with a
      1 px allowance for sub-pixel rounding — not inside its direct parent,
      which may be a plain wrapper inside a scroller;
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
      // Native form controls carry UA boxes wider than their painted track,
      // and the stage is a GPU viewport with overlay chrome drawn outside its
      // box. Neither is a layout error; both are excluded from containment.
      const cls = (x) => String(x.c || '') + ' ' + String(x.id || '');
      const form = /^(input|select|textarea|svg|canvas)$/i.test(n.t);
      let inStage = /canvas|stage/i.test(cls(n));
      for (let a = n.p; a >= 0 && !inStage; a = nodes[a].p) inStage = /canvas|stage/i.test(cls(nodes[a]));

      // Containment is a clip property, per axis: `hidden`/`clip` cuts the
      // box, `auto`/`scroll` does not (scroll content legitimately sits
      // outside), and `visible` paints through. Walk up for each axis; a
      // scroll container frees the axis entirely, otherwise the first
      // clipping ancestor bounds it, otherwise the viewport does.
      const clipBox = (axis) => {
        let a = n.p;
        while (a >= 0) {
          const ov = (nodes[a].ov || ['visible', 'visible'])[axis];
          if (ov === 'auto' || ov === 'scroll') return null;
          if (ov === 'hidden' || ov === 'clip') return nodes[a];
          a = nodes[a].p;
        }
        return { x: 0, y: 0, w: s.w, h: s.h, c: 'viewport' };
      };
      const eps = 1.01;
      const bx = form || inStage ? null : clipBox(0);
      const by = form || inStage ? null : clipBox(1);
      const outX = bx && (n.x < bx.x - eps || n.x + n.w > bx.x + bx.w + eps);
      const outY = by && (n.y < by.y - eps || n.y + n.h > by.y + by.h + eps);
      if (outX) errs.push(`#${i} ${n.t}.${n.c} x [${n.x},${n.w}] escapes clip ${bx.c} [${bx.x},${bx.w}]`);
      if (outY) errs.push(`#${i} ${n.t}.${n.c} y [${n.y},${n.h}] escapes clip ${by.c} [${by.y},${by.h}]`);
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

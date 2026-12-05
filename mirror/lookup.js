const fs = require('fs');
const vm = require('vm');
const s = fs.readFileSync(process.argv[2], 'utf8');

function fnAt(start) {
  let i = s.indexOf('{', start);
  if (i < 0) return null;
  let depth = 0, inStr = null, esc = false;
  for (let j = i; j < s.length; j++) {
    const c = s[j];
    if (inStr) {
      if (esc) esc = false;
      else if (c === '\\') esc = true;
      else if (c === inStr) inStr = null;
      continue;
    }
    if (c === '"' || c === "'" || c === '`') { inStr = c; continue; }
    if (c === '{') depth++;
    else if (c === '}') { depth--; if (depth === 0) return s.slice(start, j + 1); }
  }
  return null;
}
const iB = s.indexOf('function B(');
const acc = fnAt(iB);
const iO = s.indexOf('function O(');
const arrFn = fnAt(iO);
const iifeStart = s.lastIndexOf('(function(', iB);
const mark = s.indexOf('}(O,0x', iifeStart);
const iifeEnd = s.indexOf(');', mark) + 2;
const iife = s.slice(iifeStart, iifeEnd);
const ctx = { Math, Object, Array, String, Number, parseInt, isNaN, console };
vm.createContext(ctx);
vm.runInContext(acc + ';' + arrFn + ';this.ACC=B;this.ARR=O;', ctx);
vm.runInContext(';' + iife, ctx);
for (const raw of process.argv.slice(3)) {
  const x = parseInt(raw.replace(/^0x/, ''), 16);
  let v; try { v = ctx.ACC(x); } catch (e) { v = 'ERR ' + e.message; }
  console.log(raw, '=>', JSON.stringify(v));
}

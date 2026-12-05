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

// rotation IIFE: starts with (function( before B definition and ends with })(O,0x...);
const iifeStart = s.lastIndexOf('(function(', iB);
// find end by scanning from iifeStart for the matching ')();' pattern '})(O,0x'
let mark = s.indexOf('}(O,0x', iifeStart);
let iifeEnd = s.indexOf(');', mark) + 2;
// handle nested parens? checksum pattern is simple
const iife = s.slice(iifeStart, iifeEnd);
console.log('iife len', iife.length, JSON.stringify(iife.slice(0, 40)), '...', JSON.stringify(iife.slice(-20)));

const ctx = { Math, Object, Array, String, Number, parseInt, isNaN, console };
vm.createContext(ctx);
vm.runInContext(acc + ';' + arrFn + ';this.ACC=B;this.ARR=O;', ctx);
try { vm.runInContext(iife.replace(/O$/, 'this.ARR'), ctx); } catch (e) { console.log('iife err', e.message); }
// the iife references O via closure name; run as-is inside context where O exists
try { vm.runInContext(';' + iife, ctx); } catch (e) { console.log('iife run2 err', e.message); }

for (const x of [0x206, 0xef4, 0xd4e, 0x870, 0x56e, 0x403, 0xfe5, 0x678, 0x58f, 0xfe6, 0x9ec, 0x214, 0x25]) {
  try { console.log('0x' + x.toString(16), '=>', JSON.stringify(ctx.ACC(x))); } catch (e) { console.log('0x' + x.toString(16), 'ERR'); }
}

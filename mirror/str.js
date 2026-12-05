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
let mark = s.indexOf('}(O,0x', iifeStart);
let iifeEnd = s.indexOf(');', mark) + 2;
const iife = s.slice(iifeStart, iifeEnd);

const ctx = { Math, Object, Array, String, Number, parseInt, isNaN, console };
vm.createContext(ctx);
vm.runInContext(acc + ';' + arrFn + ';this.ACC=B;this.ARR=O;', ctx);
try { vm.runInContext(';' + iife, ctx); } catch (e) { console.log('iife err', e.message); }
if (process.env.ROT2) { try { vm.runInContext(';' + iife, ctx); } catch (e) { console.log('iife2 err', e.message); } }

const arr = ctx.ARR();
const base = 0x194;
for (const x of [0xef4, 0xd6e, 0xef0, 0x422]) {
  console.log('ACC 0x' + x.toString(16), '=>', JSON.stringify(ctx.ACC(x)), '| arr[' + (x - base) + '] =>', JSON.stringify(arr[x - base]));
}
const out = [];
for (let i = 0; i < arr.length; i++) {
  out.push((i + base).toString(16) + '\t' + String(arr[i]).replace(/\n/g, '\\n'));
}
fs.writeFileSync(process.argv[3] || 'strings.tsv', out.join('\n'));
console.log('entries', arr.length, '-> written');

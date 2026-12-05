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

const probe = [0xef0, 0xef4, 0x422, 0x206, 0xd4e, 0x870, 0x56e, 0x403, 0xfe5, 0x678, 0x58f, 0xfe6, 0x9ec, 0x214, 0xd6e, 0xd4d, 0x7cc, 0xc4a, 0x5b4, 0x611];
for (const x of probe) console.log('0x' + x.toString(16), '=>', JSON.stringify(ctx.ACC(x)));

const base = 0x194;
const arr = ctx.ARR();
const out = [];
for (let i = 0; i < arr.length; i++) out.push((i + base).toString(16) + '\t' + String(arr[i]).replace(/\n/g, '\\n'));
fs.writeFileSync(process.argv[3] || 'strings.tsv', out.join('\n'));
console.log('entries', arr.length);

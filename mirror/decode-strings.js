const fs = require('fs');
const path = require('path');
const vm = require('vm');

const file = process.argv[2];
const s = fs.readFileSync(file, 'utf8');

function fnAt(start) {
  // start points at 'function NAME('
  let i = s.indexOf('{', start);
  if (i < 0) return null;
  let depth = 0;
  let inStr = null, esc = false;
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

// find accessor used for property names
const m = /function ([A-Za-z_$][\w$]*)\(([A-Za-z_$][\w$]*),([A-Za-z_$][\w$]*)\)\{const ([A-Za-z_$][\w$]*)=([A-Za-z_$][\w$]*)\(\);return \1=function/.exec(s);
if (!m) { console.log('accessor not found'); process.exit(1); }
const acc = fnAt(m.index);
const accName = m[1];
const arrName = m[5];
const arrStart = s.indexOf('function ' + arrName + '(');
const arrFn = fnAt(arrStart);
console.log('accessor', accName, 'array fn', arrName, 'len', acc.length, arrFn.length);

const ctx = { Math, Object, Array, String, Number, parseInt, isNaN, console };
vm.createContext(ctx);
vm.runInContext(acc + ';' + arrFn + ';this.ACC=' + accName + ';this.ARR=' + arrName + ';', ctx);

const wanted = process.argv.slice(3).map((x) => Number(x));
for (const n of wanted) {
  try { console.log('0x' + n.toString(16), '=>', JSON.stringify(ctx.ACC(n))); }
  catch (e) { console.log('0x' + n.toString(16), 'ERR', e.message); }
}

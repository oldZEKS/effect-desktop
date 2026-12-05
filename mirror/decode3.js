const fs = require('fs');
const vm = require('vm');
const file = process.argv[2];
const s = fs.readFileSync(file, 'utf8');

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

const re = /function ([A-Za-z_$][\w$]*)\(([A-Za-z_$][\w$]*),([A-Za-z_$][\w$]*)\)\{const ([A-Za-z_$][\w$]*)=([A-Za-z_$][\w$]*)\(\);return \1=function\(([A-Za-z_$][\w$]*),([A-Za-z_$][\w$]*)\)\{\6=\6-(0x[0-9a-f]+)\+/g;
let m, count = 0;
while ((m = re.exec(s)) && count < 40) {
  count++;
  const base = parseInt(m[8], 16);
  if (base !== 0x22) continue;
  const acc = fnAt(m.index);
  const arrName = m[5];
  const arrFn = fnAt(s.indexOf('function ' + arrName + '('));
  if (!acc || !arrFn) continue;
  const ctx = { Math, Object, Array, String, Number, parseInt, isNaN, console };
  vm.createContext(ctx);
  try {
    vm.runInContext(acc + ';' + arrFn + ';this.ACC=' + m[1] + ';this.ARR=' + arrName + ';', ctx);
    const arr = ctx.ARR();
    console.log('FOUND base 0x22 accessor', m[1], 'arr', arr.length);
    for (const x of [0x870, 0x56e, 0x403, 0xfe5, 0x678, 0x206, 0xef4, 0xd4e, 0x58f, 0xfe6, 0x9ec, 0x214]) {
      console.log(' 0x' + x.toString(16), '=>', JSON.stringify(ctx.ACC(x)));
    }
    break;
  } catch (e) { console.log('eval fail', e.message); }
}

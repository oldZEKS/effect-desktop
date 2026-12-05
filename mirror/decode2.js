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

// find the accessor whose array actually contains the pro chunk path
const needles = ['./pro-BztMfZo9.js', './pro-studio-cuuCAJSe.js', './export-gated-DSBYDV5f.js'];
const re = /function ([A-Za-z_$][\w$]*)\(([A-Za-z_$][\w$]*),([A-Za-z_$][\w$]*)\)\{const ([A-Za-z_$][\w$]*)=([A-Za-z_$][\w$]*)\(\);return \1=function/g;
let m;
while ((m = re.exec(s))) {
  const acc = fnAt(m.index);
  const arrName = m[5];
  const arrFn = fnAt(s.indexOf('function ' + arrName + '('));
  if (!acc || !arrFn) continue;
  const ctx = { Math, Object, Array, String, Number, parseInt, isNaN, console };
  vm.createContext(ctx);
  try {
    vm.runInContext(acc + ';' + arrFn + ';this.ACC=' + m[1] + ';this.ARR=' + arrName + ';', ctx);
    const arr = ctx.ARR();
    const hits = needles.filter((n) => arr.includes(n));
    if (hits.length) {
      console.log('accessor', m[1], 'base candidate offsets:');
      for (const n of needles) {
        const idx = arr.indexOf(n);
        if (idx >= 0) console.log(' ', n, 'index', idx, 'hex', '0x' + idx.toString(16));
      }
      // find possible base by checking subtraction code
      const body = acc;
      console.log('subtract:', /j=j-(0x[0-9a-f]+)/.exec(body)?.[1]);
      for (const x of [0x870, 0x56e, 0x403, 0xfe5, 0x678]) {
        try { console.log(' call', '0x' + x.toString(16), '=>', JSON.stringify(ctx.ACC(x))); } catch (e) {}
      }
      break;
    }
  } catch (e) { /* skip */ }
}

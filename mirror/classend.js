const fs = require('fs');
const s = fs.readFileSync(process.argv[2], 'utf8');
const start = s.indexOf('class jd{');
function matchBrace(i) {
  let depth = 0, q = null, e = false;
  for (let j = i; j < s.length; j++) {
    const c = s[j];
    if (q) {
      if (e) e = false; else if (c === '\\') e = true; else if (c === q) q = null;
      continue;
    }
    if (c === '"' || c === "'" || c === '`') { q = c; continue; }
    if (c === '{') depth++;
    else if (c === '}') { depth--; if (depth === 0) return j; }
  }
  return -1;
}
const braceIdx = s.indexOf('{', start);
const end = matchBrace(braceIdx);
console.log('class jd { at', braceIdx, 'end', end, 'len', end - braceIdx);
for (const p of [191866, 196813]) console.log(p, p > braceIdx && p < end ? 'INSIDE jd' : 'outside');
console.log('after jd:', JSON.stringify(s.slice(end + 1, end + 120)));

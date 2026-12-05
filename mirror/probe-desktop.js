const fs = require('fs');
const path = require('path');
const PUBLIC = path.resolve(__dirname, '..', 'public');
const files = ['assets/index-BYavwHzb.js', 'assets/app-runtime-Dy496Uhn.js', 'assets/core-Cg7RVIH9.js', 'assets/Auth-CiA_Fds0.js', 'assets/planLimits-DYmCwU10.js', 'assets/export-types-CpYCATSk.js'];
function hits(file, pat, before = 260, after = 260, max = 12) {
  const full = path.join(PUBLIC, file);
  if (!fs.existsSync(full)) return;
  const s = fs.readFileSync(full, 'utf8');
  let i = -1, n = 0;
  const seen = [];
  while ((i = s.indexOf(pat, i + 1)) >= 0 && n < max) {
    seen.push(s.slice(Math.max(0, i - before), i + after).replace(/\n/g, ' '));
    n++;
  }
  if (seen.length) {
    console.log('####', file, pat, seen.length);
    seen.forEach((x) => console.log(x, '\n--'));
  }
}
for (const f of files) {
  hits(f, 'effectDesktop');
  hits(f, 'isDesktop');
  hits(f, 'watermark', 200, 260, 8);
  hits(f, 'Watermark', 200, 260, 8);
}

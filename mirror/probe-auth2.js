const fs = require('fs');
const path = require('path');
const oldA = fs.readFileSync(path.join(process.env.TEMP, 'effect-old', 'public', 'assets', 'Auth-DhsZGKGK.js'), 'utf8');
const newA = fs.readFileSync(path.resolve(__dirname, '..', 'public', 'assets', 'Auth-CiA_Fds0.js'), 'utf8');

function show(s, pat, before = 220, after = 220, max = 25) {
  let i = -1, n = 0;
  while ((i = s.indexOf(pat, i + 1)) >= 0 && n < max) {
    console.log(`@${i}`, s.slice(Math.max(0, i - before), i + after).replace(/\n/g, ' '), '\n--');
    n++;
  }
}
console.log('OLD 0x1cc');
show(oldA, '0x1cc', 200, 200, 12);
console.log('OLD status init');
show(oldA, "'loading'", 200, 200, 6);
show(oldA, "status'", 200, 200, 6);

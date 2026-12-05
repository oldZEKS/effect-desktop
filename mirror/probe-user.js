const fs = require('fs');
const path = require('path');
const newA = fs.readFileSync(path.resolve(__dirname, '..', 'public', 'assets', 'Auth-CiA_Fds0.js'), 'utf8');
const newI = fs.readFileSync(path.resolve(__dirname, '..', 'public', 'assets', 'index-BYavwHzb.js'), 'utf8');

function show(s, pat, before = 300, after = 300, max = 8, label = '') {
  let i = -1, n = 0;
  while ((i = s.indexOf(pat, i + 1)) >= 0 && n < max) {
    console.log(`[${label}] @${i}`, s.slice(Math.max(0, i - before), i + after).replace(/\n/g, ' '), '\n--');
    n++;
  }
}
show(newA, 'plan_tier', 300, 300, 6, 'auth');
show(newI, 'plan_tier', 260, 260, 6, 'index');
show(newA, 'getMe', 300, 500, 4, 'auth');
show(newA, 'is_superuser', 250, 250, 4, 'auth');

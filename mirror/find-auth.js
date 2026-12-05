const fs = require('fs');
const path = require('path');
const dir = process.argv[2];
const file = process.argv[3];
const s = fs.readFileSync(path.join(dir, file), 'utf8');
const pats = ['anonymous', "'user'", '\\x22user\\x22', 'plan_tier', 'getMe', 'users/me', 'data-auth'];
for (const p of pats) {
  let i = -1, n = 0;
  while ((i = s.indexOf(p, i + 1)) >= 0 && n < 6) {
    console.log('==', p, '@', i);
    console.log(s.slice(Math.max(0, i - 400), i + 400).replace(/\n/g, ' '));
    console.log('');
    n++;
  }
}

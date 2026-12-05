const fs = require('fs');
const path = require('path');
const dir = path.join(process.env.TEMP, 'effect_old_public_placeholder');
const f = process.argv[2];
const s = fs.readFileSync(f, 'utf8');
function show(pat, before = 500, after = 700, max = 4) {
  let i = -1, n = 0;
  while ((i = s.indexOf(pat, i + 1)) >= 0 && n < max) {
    console.log('==', pat, '@', i);
    console.log(s.slice(Math.max(0, i - before), i + after).replace(/\n/g, ' '));
    console.log('');
    n++;
  }
}
show("['getMe']", 100, 900, 3);
show('new ce(', 400, 800, 6);
show('plan_tier', 300, 300, 6);

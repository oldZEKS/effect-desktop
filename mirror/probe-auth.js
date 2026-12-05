const fs = require('fs');
const path = require('path');

function scan(base, label) {
  const dir = path.resolve(base, 'public', 'assets');
  const files = fs.readdirSync(dir).filter((f) => f.endsWith('.js'));
  console.log('\n###', label, 'files', files.length);
  for (const f of files) {
    const s = fs.readFileSync(path.join(dir, f), 'utf8');
    for (const pat of ['dataset.auth', "dataset['auth']", 'data-auth', 'users/me', 'auth/me', "'user'", '\\x22user\\x22']) {
      let i = -1, n = 0;
      while ((i = s.indexOf(pat, i + 1)) >= 0 && n < 3) {
        console.log(`[${f}] ${pat} @${i}:`, s.slice(Math.max(0, i - 160), i + 160).replace(/\n/g, ' '));
        n++;
      }
    }
  }
}

scan(process.env.TEMP + '\\effect-old', 'OLD');
scan(path.resolve(__dirname, '..'), 'NEW');

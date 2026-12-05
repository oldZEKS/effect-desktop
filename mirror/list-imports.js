const fs = require('fs');
const s = fs.readFileSync('public/assets/index-BYavwHzb.js', 'utf8');
const set = new Set();
for (const m of s.matchAll(/import\('\.\/([^']+)'\)/g)) set.add(m[1]);
console.log([...set].join('\n'));
console.log('--- pro-studio mentions ---');
const ps = new Set();
for (const m of s.matchAll(/pro-studio[^'"`\s)]*/g)) ps.add(m[0]);
console.log([...ps].join('\n'));

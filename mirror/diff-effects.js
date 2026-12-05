const fs = require('fs');
const path = require('path');

const localPath = path.resolve(__dirname, '..', 'public', 'effects.json');

function collectIds(obj, out) {
  if (Array.isArray(obj)) {
    for (const v of obj) {
      if (typeof v === 'string') out.add(v);
      else collectIds(v, out);
    }
  } else if (obj && typeof obj === 'object') {
    for (const [k, v] of Object.entries(obj)) {
      // keys that look like effect slugs
      if (typeof v === 'object') collectIds(v, out);
    }
  }
}

(async () => {
  const live = await (await fetch('https://effect.app/effects.json', { cache: 'no-store' })).json();
  const local = JSON.parse(fs.readFileSync(localPath, 'utf8'));
  console.log('live keys:', Object.keys(live).join(', '));
  console.log('local keys:', Object.keys(local).join(', '));

  const lset = new Set();
  const gset = new Set();
  collectIds(live, lset);
  collectIds(local, gset);
  console.log('live string ids:', lset.size, 'local string ids:', gset.size);

  const missing = [...lset].filter(x => !gset.has(x));
  const extra = [...gset].filter(x => !lset.has(x));
  console.log('in live not local:', missing.length);
  console.log(JSON.stringify(missing, null, 1));
  console.log('in local not live:', extra.length);
  console.log(JSON.stringify(extra.slice(0, 40), null, 1));
})();

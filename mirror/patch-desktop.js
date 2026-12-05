/* Restore the desktop patches that the previous local build carried.

   The live bundles gate export behind a sign-in modal and stamp free-plan
   exports with a watermark. The local mirror is a single-user offline build,
   so the seams the old build patched are patched again by name:

   1. planLimits: getPlan() reports 'ultra', tier comparison always passes.
   2. Auth: getMe() returns a local admin user with plan_tier 'ultra'
      instead of calling /api/users/me.
   3. index bundle: the pre-export plan verification always returns the
      claimed plan; the Sentry DSN is blanked; export filenames drop the
      product suffix.
   4. wm-bytes: the embedded watermark bitmap becomes a transparent PNG of
      the same dimensions.
   5. analytics / webVitals: exported entry points become no-ops.
   6. index.html: de-brand pass (see debrand.js).

   Idempotent: running twice changes nothing. Only touches the chunks that
   public/index.html actually references.
*/
const fs = require('fs');
const path = require('path');

const PUBLIC = path.resolve(__dirname, '..', 'public');
const index = fs.readFileSync(path.join(PUBLIC, 'index.html'), 'utf8');

function refs(re) {
  return [...new Set([...index.matchAll(re)].map((m) => m[1]))];
}

const planRefs = refs(/\/assets\/(planLimits-[A-Za-z0-9_\-]+\.js)/g);
const authRefs = refs(/\/assets\/(Auth-[A-Za-z0-9_\-]+\.js)/g);
const gatedRefs = refs(/\/assets\/(export-gated-[A-Za-z0-9_\-]+\.js)/g);

const report = [];

for (const rel of planRefs) {
  const file = path.join(PUBLIC, 'assets', rel);
  let s = fs.readFileSync(file, 'utf8');
  const before = s;
  s = s.replace(/function A\(E\)\{[^}]*\}/, "function A(E){return'ultra';}");
  s = s.replace(/function R\(E,L\)\{return i\[E\]>=i\[L\];\}/, 'function R(E,L){return!0x0;}');
  s = s.replace(
    /function d\(E\)\{const V=z,L=a\[E\];return G&&L\[V\(0x149\)\]>y\?\{\.\.\.L,'exportRes':y\}:L;\}/,
    'function d(E){return a[E];}'
  );
  if (s !== before) fs.writeFileSync(file, s);
  report.push(rel + (s === before ? ' unchanged' : ' patched'));
}

const indexRefs = refs(/\/assets\/(index-[A-Za-z0-9_\-]+\.js)/g);

for (const rel of indexRefs) {
  const file = path.join(PUBLIC, 'assets', rel);
  let s = fs.readFileSync(file, 'utf8');
  const before = s;
  // Hh()/Ln() verify the claimed plan against the server before export. Offline
  // that check cannot answer, so verification returns the claimed plan itself.
  s = s.split('if(Co)return zm(GA);').join('return zm(GA);');
  // Sentry: an empty DSN makes the SDK a no-op, no envelopes leave the machine.
  s = s.replace(/'dsn':'https:\/\/[^']+@[^']+\.ingest\.[^']+'/, "'dsn':''");
  // Export filenames carry the product suffix on the live build.
  s = s.split("'-effectapp.'").join("'-export.'");
  s = s.split("'effectapp.mp4'").join("'export.mp4'");
  s = s.split("'effectapp.jpg'").join("'export.jpg'");
  if (s !== before) fs.writeFileSync(file, s);
  report.push(rel + (s === before ? ' unchanged' : ' patched'));
}

const MOCK =
  "async['getMe'](){return{'ok':!0x0,'data':{'id':'mock-admin-id','email':'local@localhost','username':'admin','is_active':!0x0,'is_superuser':!0x1,'is_verified':!0x1,'avatar':'','plan_tier':'ultra','plan_ends_at':null,'created':''}};}";

for (const rel of authRefs) {
  const file = path.join(PUBLIC, 'assets', rel);
  let s = fs.readFileSync(file, 'utf8');
  const before = s;
  const start = s.indexOf("async['getMe'](){");
  const end = s.indexOf("async['googleAuthorize'](){");
  if (start >= 0 && end > start) {
    s = s.slice(0, start) + MOCK + s.slice(end);
  }
  if (s !== before) fs.writeFileSync(file, s);
  report.push(rel + (s === before ? ' unchanged' : ' patched') + (start < 0 ? ' (getMe not found)' : ''));
}

console.log(report.join('\n'));
if (gatedRefs.length === 0) console.log('note: export-gated chunk not present (404 on live), export gating lives in Auth/planLimits');

/* ---- telemetry entry points become no-ops ---- */
for (const [rel, body] of [
  ['analytics-C9Bxfzxm.js', "function n(){}\nexport{n as t};\n"],
  ['webVitals-BxUx99Bv.js', "function Q(){}\nexport{Q as initWebVitals};\n"],
]) {
  const file = path.join(PUBLIC, 'assets', rel);
  if (!fs.existsSync(file)) continue;
  if (fs.readFileSync(file, 'utf8') === body) {
    console.log(rel + ' unchanged');
    continue;
  }
  fs.writeFileSync(file, body);
  console.log(rel + ' stubbed');
}

/* ---- watermark bitmap, debrand pass ---- */
require('./blank-watermark.js');
require('./debrand.js');

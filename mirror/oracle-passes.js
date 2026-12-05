'use strict';
/*
  Renders port/shaders through the direct WebGL2 runner.

    node mirror/oracle-passes.js                 all 135 passes + 15 archived chains
    node mirror/oracle-passes.js --passes        passes only
    node mirror/oracle-passes.js --effects       archived chains only
    node mirror/oracle-passes.js --only bloom-1,ascii

  Pass images land in port/effects/passes/<file>.png, archived effect chains in
  port/effects/oracle-archived/<id>.png, and one index.json beside each.

  This is the oracle for the 15 effects the app no longer shows a card for, and
  the per-pass truth for every shader: a ported pass can be diffed alone.
*/
const fs = require('fs');
const path = require('path');
const { launch } = require('./cdp');

const ROOT = path.resolve(__dirname, '..');
const SHADERS = path.join(ROOT, 'port', 'shaders');
const PARAMS = path.join(ROOT, 'port', 'data', 'params', '_archived');
const PASS_OUT = path.join(ROOT, 'port', 'effects', 'passes');
const ARCH_OUT = path.join(ROOT, 'port', 'effects', 'oracle-archived');

const args = process.argv.slice(2);
const onlyArg = args.indexOf('--only');
const only = onlyArg >= 0 ? new Set(args[onlyArg + 1].split(',')) : null;
const wantPasses = !args.includes('--effects');
const wantEffects = !args.includes('--passes');
const BASE = process.env.RUNNER_BASE || 'http://127.0.0.1:8123';
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

const passFiles = fs
  .readdirSync(SHADERS)
  .filter((f) => f.endsWith('.glsl'))
  .map((f) => f.replace(/\.glsl$/, ''))
  .sort();

const archived = fs.existsSync(PARAMS)
  ? fs.readdirSync(PARAMS).filter((f) => f.endsWith('.json')).map((f) => {
      const doc = JSON.parse(fs.readFileSync(path.join(PARAMS, f), 'utf8'));
      return { id: doc.effect, name: doc.name, passes: doc.passes };
    })
  : [];

async function main() {
  const c = await launch({ port: 9470 });
  try {
    await c.goto(`${BASE}/runner/`);
    await c.waitFor('window.READY === true', 90000);
    const info = await c.eval('RE.info()');
    console.log(`runner: ${info.renderer}`);
    console.log(`${info.version}  textures ${info.textures}`);

    if (wantPasses) {
      fs.mkdirSync(PASS_OUT, { recursive: true });
      const entries = [];
      let bad = 0;
      for (const file of passFiles) {
        if (only && !only.has(file)) continue;
        const r = await c.eval(`(async () => {
          const r = await RE.renderPass(${JSON.stringify(file)});
          if (!r.ok) return { ok: false, errors: r.errors };
          const saved = await RE.save('passes', ${JSON.stringify(file + '.png')}, r.png);
          return { ok: true, bytes: saved.bytes, stubs: r.stubs, uniforms: r.uniforms };
        })()`, 600000);
        if (!r || !r.ok) {
          bad++;
          entries.push({ pass: file, ok: false, errors: (r && r.errors) || ['no result'] });
          console.log(`${file.padEnd(30)} FAIL  ${((r && r.errors) || []).join(' ').slice(0, 140)}`);
        } else {
          entries.push({ pass: file, ok: true, file: file + '.png', bytes: r.bytes, stubs: r.stubs, uniforms: r.uniforms });
          const tag = r.stubs.length ? `stubs ${r.stubs.join(',')}` : '';
          console.log(`${file.padEnd(30)} ok    ${String(r.uniforms).padStart(3)} uniforms  ${tag}`.trimEnd());
        }
      }
      fs.writeFileSync(path.join(PASS_OUT, 'index.json'), JSON.stringify({ count: entries.length, entries }, null, 1) + '\n');
      console.log(`\npasses ${entries.length - bad}/${entries.length} compiled and rendered`);
    }

    if (wantEffects) {
      fs.mkdirSync(ARCH_OUT, { recursive: true });
      const entries = [];
      let bad = 0;
      for (const e of archived) {
        if (only && !only.has(e.id)) continue;
        const r = await c.eval(`(async () => {
          const r = await RE.renderChain(${JSON.stringify(e.passes)});
          if (!r.ok) return { ok: false, errors: r.errors };
          const saved = await RE.save('oracle-archived', ${JSON.stringify(e.id + '.png')}, r.png);
          return { ok: true, bytes: saved.bytes, stubs: r.stubs };
        })()`, 600000);
        if (!r || !r.ok) {
          bad++;
          entries.push({ id: e.id, passes: e.passes, ok: false, errors: (r && r.errors) || ['no result'] });
          console.log(`${e.id.padEnd(24)} FAIL  ${((r && r.errors) || []).join(' ').slice(0, 140)}`);
        } else {
          entries.push({ id: e.id, name: e.name, passes: e.passes, ok: true, file: e.id + '.png', bytes: r.bytes, stubs: r.stubs });
          console.log(`${e.id.padEnd(24)} ok    ${e.passes.length} passes`);
        }
      }
      fs.writeFileSync(path.join(ARCH_OUT, 'index.json'), JSON.stringify({ count: entries.length, entries }, null, 1) + '\n');
      console.log(`\narchived ${entries.length - bad}/${entries.length} rendered`);
    }
  } finally {
    await c.close();
  }
}

main().catch((e) => {
  console.error('FAIL', e && e.message || e);
  process.exit(1);
});

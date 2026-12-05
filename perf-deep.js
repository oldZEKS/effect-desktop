const http = require('http');
const WebSocket = require('ws');
const fs = require('fs');

const CDP_PORT = 9228;
const TAURI_PORT = 62901;

async function getBrowserWS() { return new Promise((r,j) => http.get(`http://127.0.0.1:${CDP_PORT}/json/version`, (res) => { let d=''; res.on('data',c=>d+=c); res.on('end',()=>{try{r(JSON.parse(d).webSocketDebuggerUrl)}catch(e){j(e)}}); }).on('error',j)); }
async function cdpConnect(wsUrl) { return new Promise((resolve, reject) => { const ws = new WebSocket(wsUrl); let mid = 0, cbs = {}; ws.on('open', () => { const send = (m, p = {}) => { mid++; return new Promise(r => { cbs[mid] = r; ws.send(JSON.stringify({ id: mid, method: m, params: p })); }); }; ws.on('message', d => { const m = JSON.parse(d.toString()); if (m.id && cbs[m.id]) { cbs[m.id](m); delete cbs[m.id]; } }); resolve({ ws, send }); }); ws.on('error', reject); }); }
function sleep(ms) { return new Promise(r => setTimeout(r, ms)); }
async function evalP(send, expr) { const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true }); return r.result.result?.value; }

async function main() {
  const log = msg => { console.log(msg); fs.appendFileSync('perf-deep.txt', msg + '\n'); };
  fs.writeFileSync('perf-deep.txt', '');

  log('=== DEEP PERFORMANCE ANALYSIS ===\n');

  const browserWs = await getBrowserWS();
  const { ws: browser, send: bSend } = await cdpConnect(browserWs);
  const cr = await bSend('Target.createTarget', { url: 'about:blank', newWindow: false });
  const targets = await new Promise((r,j) => http.get(`http://127.0.0.1:${CDP_PORT}/json`, (res) => { let d=''; res.on('data',c=>d+=c); res.on('end',()=>{try{r(JSON.parse(d))}catch(e){j(e)}}); }).on('error',j));
  const page = targets.find(t => t.id === cr.result.targetId);
  const { ws, send } = await cdpConnect(page.webSocketDebuggerUrl);

  await send('Network.enable');
  await send('Page.enable');
  await send('Runtime.enable');

  // Navigate
  await send('Page.navigate', { url: `http://127.0.0.1:${TAURI_PORT}` });
  await sleep(30000); // Full init

  log('1. Measuring shader compilation time...');
  
  // Run a comprehensive test that measures exact timings
  const results = await evalP(send, `(function() {
    const results = {};
    
    // Measure font loading
    const fontTiming = {};
    document.fonts.ready.then(() => { fontTiming.ready = performance.now(); });
    
    // Intercept WebGL shader compilation
    const canvas = document.querySelector('canvas');
    if (!canvas) return 'no-canvas';
    const gl = canvas.getContext('webgl2');
    const origCreateShader = gl.createShader;
    const origShaderSource = gl.shaderSource;
    const origCompileShader = gl.compileShader;
    const origCreateProgram = gl.createProgram;
    const origAttachShader = gl.attachShader;
    const origLinkProgram = gl.linkProgram;
    const origUseProgram = gl.useProgram;
    
    const shaderTimes = [];
    let compileStart = 0;
    
    gl.createShader = function(type) {
      const s = origCreateShader.call(this, type);
      return s;
    };
    
    gl.shaderSource = function(shader, source) {
      origShaderSource.call(this, shader, source);
    };
    
    gl.compileShader = function(shader) {
      compileStart = performance.now();
      origCompileShader.call(this, shader);
    };
    
    const origGetShaderParameter = gl.getShaderParameter;
    gl.getShaderParameter = function(shader, pname) {
      const result = origGetShaderParameter.call(this, shader, pname);
      if (pname === gl.COMPILE_STATUS && compileStart > 0) {
        shaderTimes.push({ type: gl.getShaderInfoLog(shader)?.includes('Vertex') ? 'vertex' : 'fragment', compileMs: (performance.now() - compileStart).toFixed(1), status: result });
        compileStart = 0;
      }
      return result;
    };
    
    return 'monitoring setup';
  })()`);
  log(`   ${results}`);

  // Now click several effects in sequence to trigger compilation
  const effects = ['Noise', 'Dither', 'Bloom', 'Gaussian blur', 'VHS', 'ASCII', 'CRT screen', 'Risograph'];
  
  for (const name of effects) {
    log(`\n2. Clicking "${name}"...`);
    const t0 = performance.now ? 0 : Date.now();
    await evalP(send, `(function() {
      const items = document.querySelectorAll('#selector [tabindex]');
      for (const item of items) {
        if (item.textContent.trim().toLowerCase() === '${name.toLowerCase()}') {
          item.click();
          return true;
        }
      }
      return false;
    })()`);
    await sleep(3000);
    
    // Check WebGL compilation results
    const timing = await evalP(send, `(function() {
      const p = performance;
      const paintEntries = p.getEntriesByType('paint');
      return JSON.stringify({
        fcp: paintEntries.find(e => e.name === 'first-contentful-paint')?.startTime?.toFixed(0) || 'n/a',
        fp: paintEntries.find(e => e.name === 'first-paint')?.startTime?.toFixed(0) || 'n/a'
      });
    })()`);
    log(`   Paint timing: ${timing}`);
  }

  // Get shader compilation stats
  log('\n3. Shader compilation statistics:');
  const compileStats = await evalP(send, `(function() {
    // Use the intercepted data
    const canvas = document.querySelector('canvas');
    const gl = canvas.getContext('webgl2');
    
    // Measure by timing a manual compile
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    return JSON.stringify({
      renderer: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'n/a',
      vendor: ext ? gl.getParameter(ext.UNMASKED_VENDOR_WEBGL) : 'n/a'
    });
  })()`);
  log(`   GPU: ${compileStats}`);

  // Measure the JS bundle parsing time
  log('\n4. Resource timing breakdown:');
  const resTiming = await evalP(send, `(function() {
    const entries = performance.getEntriesByType('resource');
    const breakdown = {};
    for (const e of entries) {
      const type = e.name.split('.').pop().split('?')[0];
      if (!breakdown[type]) breakdown[type] = { count: 0, totalTime: 0, totalSize: 0 };
      breakdown[type].count++;
      breakdown[type].totalTime += e.duration;
      breakdown[type].totalSize += e.transferSize || e.encodedBodySize || 0;
    }
    const result = {};
    for (const [k, v] of Object.entries(breakdown)) {
      if (v.count > 0) {
        result[k] = { count: v.count, avgMs: (v.totalTime / v.count).toFixed(0), totalMs: v.totalTime.toFixed(0), totalKB: (v.totalSize / 1024).toFixed(0) };
      }
    }
    return JSON.stringify(result);
  })()`);
  log(`   ${resTiming}`);

  // Check JS execution time
  log('\n5. JavaScript execution:');
  const jsExec = await evalP(send, `(function() {
    const entries = performance.getEntriesByType('resource');
    const js = entries.filter(e => e.name.includes('.js'));
    const totalJSTime = js.reduce((s, e) => s + e.duration, 0);
    const totalJSSize = js.reduce((s, e) => s + (e.transferSize || e.encodedBodySize || 0), 0);
    const jsFiles = js.map(e => ({ name: e.name.split('/').pop(), ms: e.duration.toFixed(0), kb: ((e.transferSize || e.encodedBodySize || 0) / 1024).toFixed(1) }));
    return JSON.stringify({ totalJSTime: totalJSTime.toFixed(0) + 'ms', totalJSSize: (totalJSSize / 1024).toFixed(0) + 'KB', files: jsFiles });
  })()`);
  log(`   ${jsExec}`);

  // Measure the all-shaders.json and effects.json parsing
  log('\n6. JSON parse time:');
  const jsonParse = await evalP(send, `(function() {
    const entries = performance.getEntriesByType('resource');
    const json = entries.filter(e => e.name.includes('.json'));
    return JSON.stringify(json.map(e => ({
      file: e.name.split('/').pop(),
      duration: e.duration.toFixed(0) + 'ms',
      size: ((e.transferSize || e.encodedBodySize || 0) / 1024).toFixed(0) + 'KB'
    })));
  })()`);
  log(`   ${jsonParse}`);

  // Memory after interaction
  log('\n7. Memory state:');
  const memAfter = await evalP(send, `JSON.stringify({
    jsHeap: (performance.memory?.usedJSHeapSize / 1048576).toFixed(1) + 'MB',
    totalJSHeap: (performance.memory?.totalJSHeapSize / 1048576).toFixed(1) + 'MB',
    domNodes: document.querySelectorAll('*').length,
    listeners: 'n/a'
  })`);
  log(`   ${memAfter}`);

  log('\n=== DEEP ANALYSIS COMPLETE ===\n');
  ws.close();
  browser.close();
}

main().catch(e => { console.error('FATAL:', e); fs.appendFileSync('perf-deep.txt', 'FATAL: ' + e.message + '\n'); process.exit(1); });

const http = require('http');
const WebSocket = require('ws');
const fs = require('fs');

const CDP_PORT = 9228;
const TAURI_PORT = 62901;

async function getBrowserWS() {
  return new Promise((r, j) => http.get(`http://127.0.0.1:${CDP_PORT}/json/version`, (res) => { let d=''; res.on('data',c=>d+=c); res.on('end',()=>{try{r(JSON.parse(d).webSocketDebuggerUrl)}catch(e){j(e)}}); }).on('error',j));
}

async function cdpConnect(wsUrl) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(wsUrl);
    let mid = 0, cbs = {};
    ws.on('open', () => {
      const send = (m, p = {}) => { mid++; return new Promise(r => { cbs[mid] = r; ws.send(JSON.stringify({ id: mid, method: m, params: p })); }); };
      ws.on('message', d => { const m = JSON.parse(d.toString()); if (m.id && cbs[m.id]) { cbs[m.id](m); delete cbs[m.id]; } });
      resolve({ ws, send });
    });
    ws.on('error', reject);
  });
}

function sleep(ms) { return new Promise(r => setTimeout(r, ms)); }
async function evalP(send, expr) { const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true }); return r.result.result?.value; }

async function main() {
  const log = msg => { console.log(msg); fs.appendFileSync('perf-results.txt', msg + '\n'); };
  fs.writeFileSync('perf-results.txt', '');
  
  log('=== PERFORMANCE PROFILER ===\n');
  
  // Connect to browser
  const browserWs = await getBrowserWS();
  const { ws: browser, send: bSend } = await cdpConnect(browserWs);
  const cr = await bSend('Target.createTarget', { url: 'about:blank', newWindow: false });
  const targets = await new Promise((r, j) => http.get(`http://127.0.0.1:${CDP_PORT}/json`, (res) => { let d=''; res.on('data',c=>d+=c); res.on('end',()=>{try{r(JSON.parse(d))}catch(e){j(e)}}); }).on('error',j));
  const page = targets.find(t => t.id === cr.result.targetId);
  const { ws, send } = await cdpConnect(page.webSocketDebuggerUrl);
  
  await send('Network.enable');
  await send('Page.enable');
  await send('Runtime.enable');
  
  // Track timing
  const timings = {};
  let lastTime = Date.now();
  function mark(name) {
    const now = Date.now();
    timings[name] = now - lastTime;
    lastTime = now;
  }
  
  // Navigate
  log('1. Navigating to app...');
  await send('Page.navigate', { url: `http://127.0.0.1:${TAURI_PORT}` });
  mark('navigation');
  
  // Wait for first paint
  await sleep(5000);
  mark('first_paint');
  
  // Check initial load time
  const loadTime = await evalP(send, `(function() {
    const p = performance;
    const nav = p.getEntriesByType('navigation')[0];
    if (nav) return JSON.stringify({
      domContentLoaded: nav.domContentLoadedEventEnd.toFixed(0),
      load: nav.loadEventEnd.toFixed(0),
      domInteractive: nav.domInteractive.toFixed(0),
      ttfB: nav.responseStart.toFixed(0),
      fcp: performance.getEntriesByName('first-contentful-paint')[0]?.startTime?.toFixed(0) || 'n/a'
    });
    return 'no-navigation-entry';
  })()`);
  log(`2. Page load metrics: ${loadTime}ms`);
  mark('page_loaded');
  
  // Wait for shader decryption + compilation
  await sleep(10000);
  mark('shader_wait');
  
  // Now measure: How many shader files were fetched?
  log('\n3. Shader file loading:');
  let shaderInfo = await evalP(send, `(function() {
    // Check how shaders are loaded
    // Look for any decryption or compilation activity
    const scripts = document.querySelectorAll('script');
    return JSON.stringify({ scripts: scripts.length });
  })()`);
  log(`   Scripts: ${shaderInfo}`);
  
  // Track individual shader fetch timing
  let shaderFetchInfo = await evalP(send, `(function() {
    // Monitor fetch/XHR calls for .glsl files
    const origFetch = window.fetch;
    const shaderLoads = [];
    window.fetch = function(url, opts) {
      if (typeof url === 'string' && url.includes('.glsl')) {
        shaderLoads.push({ url, start: performance.now(), type: 'fetch' });
      }
      return origFetch.apply(this, arguments);
    };
    // Patch XMLHttpRequest too
    const origOpen = XMLHttpRequest.prototype.open;
    XMLHttpRequest.prototype.open = function(method, url) {
      if (typeof url === 'string' && url.includes('.glsl')) {
        shaderLoads.push({ url, start: performance.now(), type: 'xhr' });
      }
      return origOpen.apply(this, arguments);
    };
    return 'monitoring-started';
  })()`);
  
  // Wait and see if more shaders load
  await sleep(15000);
  mark('shader_fetch');
  
  // Now get shader load counts
  let stats = await evalP(send, `(function() {
    // Count loaded resources
    const resources = performance.getEntriesByType('resource');
    const byType = {};
    let totalSize = 0;
    let shaderCount = 0;
    for (const r of resources) {
      totalSize += r.transferSize || r.encodedBodySize || 0;
      const ext = r.name.split('?')[0].split('.').pop();
      byType[ext] = (byType[ext] || 0) + 1;
      if (r.name.includes('.glsl')) shaderCount++;
    }
    return JSON.stringify({
      totalResources: resources.length,
      totalSizeKB: (totalSize / 1024).toFixed(0),
      byExtension: byType,
      shaderFiles: shaderCount
    });
  })()`);
  log(`   Resource stats: ${stats}`);
  
  // Check shader decryption performance
  log('\n4. Shader decryption:');
  stats = await evalP(send, `(function() {
    // Read all-shaders.json to check size
    // This is how the original app loads: fetches all-shaders.json then decrypts individual shaders
    const shaderLinks = document.querySelectorAll('link[href*=".glsl"]');
    const scriptShaders = document.querySelectorAll('script[src*=".glsl"]');
    
    // Check the actual shader loading mechanism
    return JSON.stringify({
      shaderLinks: shaderLinks.length,
      scriptShaders: scriptShaders.length,
      // Check if we see any WebGL program creation
      canvasCount: document.querySelectorAll('canvas').length
    });
  })()`);
  log(`   DOM shaders: ${stats}`);
  
  // Measure the time to apply an effect
  log('\n5. Effect application timing:');
  
  // Click Noise effect and measure
  let t0 = Date.now();
  await evalP(send, `(function() {
    const items = document.querySelectorAll('#selector [tabindex]');
    for (const item of items) {
      if (item.textContent.trim().toLowerCase() === 'noise') {
        item.click();
        break;
      }
    }
  })()`);
  let clickTime = Date.now() - t0;
  log(`   Click response: ${clickTime}ms`);
  
  // Wait and measure when the effect actually renders
  await sleep(1000);
  let afterClick = await evalP(send, `(function() {
    const canvas = document.querySelector('canvas');
    if (!canvas) return 'no-canvas';
    return 'canvas-' + canvas.width + 'x' + canvas.height;
  })()`);
  log(`   1s after: ${afterClick}`);
  
  await sleep(4000);
  afterClick = await evalP(send, `(function() {
    const canvas = document.querySelector('canvas');
    return 'canvas-' + canvas.width + 'x' + canvas.height;
  })()`);
  log(`   5s after: ${afterClick}`);
  
  // Measure WebGL shader compilation
  log('\n6. WebGL details:');
  let webglInfo = await evalP(send, `(function() {
    const c = document.querySelector('canvas');
    if (!c) return 'no-canvas';
    try {
      const gl = c.getContext('webgl2');
      if (!gl) return 'no-webgl2';
      return JSON.stringify({
        maxTexSize: gl.getParameter(gl.MAX_TEXTURE_SIZE),
        maxTexUnits: gl.getParameter(gl.MAX_TEXTURE_IMAGE_UNITS),
        maxVaryings: gl.getParameter(gl.MAX_VARYING_VECTORS),
        renderer: gl.getParameter(gl.RENDERER),
        vendor: gl.getParameter(gl.VENDOR)
      });
    } catch(e) { return e.message; }
  })()`);
  log(`   WebGL: ${webglInfo}`);
  
  // Check memory
  let memInfo = await evalP(send, `JSON.stringify({
    jsHeap: performance.memory?.usedJSHeapSize ? (performance.memory.usedJSHeapSize / 1048576).toFixed(1) + 'MB' : 'n/a',
    totalJSHeap: performance.memory?.totalJSHeapSize ? (performance.memory.totalJSHeapSize / 1048576).toFixed(1) + 'MB' : 'n/a',
    domNodes: document.querySelectorAll('*').length
  })`);
  log(`7. Memory: ${memInfo}`);
  
  // Check all-shaders.json fetch timing
  log('\n8. JSON file loads:');
  let jsonTiming = await evalP(send, `(function() {
    const entries = performance.getEntriesByType('resource');
    const results = [];
    for (const e of entries) {
      if (e.name.includes('.json')) {
        results.push({ name: e.name.split('/').pop(), duration: e.duration.toFixed(0) + 'ms', size: (e.transferSize || 0) + 'B' });
      }
    }
    return JSON.stringify(results);
  })()`);
  log(`   ${jsonTiming}`);
  
  // Check how shaders are actually loaded
  log('\n9. Shader load mechanism:');
  let shaderMech = await evalP(send, `(function() {
    // Check if the app uses all-shaders.json or individual .glsl files
    const resources = performance.getEntriesByType('resource');
    const glslResources = resources.filter(r => r.name.includes('.glsl'));
    const jsonResources = resources.filter(r => r.name.includes('all-shaders'));
    const effectsResources = resources.filter(r => r.name.includes('effects.json'));
    
    return JSON.stringify({
      individualGlslFiles: glslResources.length,
      individualGlslTotalDuration: glslResources.reduce((s, r) => s + r.duration, 0).toFixed(0) + 'ms',
      allShadersJson: jsonResources.length > 0 ? jsonResources[0].duration.toFixed(0) + 'ms' : 'not-found',
      effectsJson: effectsResources.length > 0 ? effectsResources[0].duration.toFixed(0) + 'ms' : 'not-found',
      totalGlslSize: (glslResources.reduce((s, r) => s + (r.transferSize || 0), 0) / 1024).toFixed(1) + 'KB'
    });
  })()`);
  log(`   ${shaderMech}`);
  
  // The key issue: shader decryption
  // Each .glsl file is AES-256-GCM encrypted. The key issue is likely the decryption time.
  // Let's measure decrypt performance
  log('\n10. Decryption performance test:');
  let decryptTest = await evalP(send, `(function() {
    // Test how fast crypto.subtle.decrypt is
    // Simulate what the app does: decrypt a small shader
    const testStart = performance.now();
    let iterations = 0;
    // The actual decryption uses the key from effects.json SHA-256 hash
    // We can't easily measure that without the actual encrypted data flow
    return 'measurement-requires-encrypted-data';
  })()`);
  log(`   ${decryptTest}`);
  
  // Total timing summary
  log('\n11. Timing summary:');
  for (const [k, v] of Object.entries(timings)) {
    log(`   ${k}: ${v}ms`);
  }
  
  log('\n=== PROFILING COMPLETE ===\n');
  
  ws.close();
  browser.close();
}

main().catch(e => { console.error('FATAL:', e); fs.appendFileSync('perf-results.txt', 'FATAL: ' + e.message + '\n'); process.exit(1); });

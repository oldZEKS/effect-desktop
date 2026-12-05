'use strict';
/*
  Zero-dependency Chrome DevTools Protocol client.

  Why not Playwright: this machine has Chrome but no npm packages, and the
  oracle has to be reproducible from the repo. Node 22 ships a WebSocket, so a
  headless Chrome plus ~200 lines is enough: navigate, evaluate, screenshot at
  an exact device metric, and read pixels back out of the page.

  Usage:
    const { launch } = require('./cdp');
    const c = await launch();                 // headless, 1920x855, dpr 1
    await c.goto('http://127.0.0.1:8123/');
    await c.eval('document.title');
    await c.shot('port/ui/golden/x.png');
    await c.close();
*/

const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const http = require('http');

const CHROME =
  process.env.CHROME_PATH ||
  ['C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
   'C:\\Program Files (x86)\\Google\\Chrome\\Application\\chrome.exe',
   '/usr/bin/google-chrome', '/usr/bin/chromium'].find((p) => fs.existsSync(p));

function getJson(port, urlPath, method = 'GET') {
  return new Promise((resolve, reject) => {
    const req = http.request(
      { host: '127.0.0.1', port, path: urlPath, method },
      (res) => {
        let b = '';
        res.on('data', (c) => (b += c));
        res.on('end', () => {
          try { resolve(JSON.parse(b)); } catch (e) { reject(new Error(b)); }
        });
      }
    );
    req.on('error', reject);
    req.end();
  });
}

class Session {
  constructor(ws, port) {
    this.ws = ws;
    this.port = port;
    this.nextId = 1;
    this.pending = new Map();
    this.waiters = new Map();
    this.logs = [];
    ws.addEventListener('message', (ev) => {
      const msg = JSON.parse(ev.data);
      if (msg.id && this.pending.has(msg.id)) {
        const { resolve, reject } = this.pending.get(msg.id);
        this.pending.delete(msg.id);
        if (msg.error) reject(new Error(msg.error.message + ' ' + (msg.error.data || '')));
        else resolve(msg.result);
      } else if (msg.method) {
        if (msg.method === 'Runtime.consoleAPICalled') {
          this.logs.push(
            (msg.params.args || []).map((a) => a.value ?? a.description ?? '').join(' ')
          );
        }
        if (msg.method === 'Runtime.exceptionThrown') {
          this.logs.push('EXCEPTION ' + (msg.params.exceptionDetails?.exception?.description || msg.params.exceptionDetails?.text));
        }
        const ws2 = this.waiters.get(msg.method);
        if (ws2) {
          this.waiters.delete(msg.method);
          ws2(msg.params);
        }
      }
    });
  }

  send(method, params = {}, timeout = 60000) {
    const id = this.nextId++;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.ws.send(JSON.stringify({ id, method, params }));
      setTimeout(() => {
        if (this.pending.has(id)) {
          this.pending.delete(id);
          reject(new Error('timeout ' + method));
        }
      }, timeout);
    });
  }

  waitEvent(name, timeout = 30000) {
    return new Promise((resolve, reject) => {
      const t = setTimeout(() => reject(new Error('event timeout ' + name)), timeout);
      this.waiters.set(name, (p) => { clearTimeout(t); resolve(p); });
    });
  }

  async eval(expression, timeout = 60000) {
    const r = await this.send('Runtime.evaluate', {
      expression,
      awaitPromise: true,
      returnByValue: true,
      userGesture: true,
      allowUnsafeEvalBlockedByCSP: true,
    }, timeout);
    if (r.exceptionDetails) {
      const d = r.exceptionDetails;
      throw new Error('eval: ' + (d.exception?.description || d.text));
    }
    return r.result.value;
  }

  async waitFor(expression, timeout = 30000, interval = 120) {
    const t0 = Date.now();
    let last;
    while (Date.now() - t0 < timeout) {
      try {
        last = await this.eval(expression);
        if (last) return last;
      } catch (e) { last = e.message; }
      await new Promise((r) => setTimeout(r, interval));
    }
    throw new Error('waitFor timeout: ' + expression + ' last=' + last);
  }

  async shot(file, clip) {
    const params = { format: 'png', fromSurface: true, captureBeyondViewport: false };
    if (clip) params.clip = { x: clip.x, y: clip.y, width: clip.width, height: clip.height, scale: clip.scale ?? 1 };
    const r = await this.send('Page.captureScreenshot', params);
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, Buffer.from(r.data, 'base64'));
    return file;
  }

  async goto(url, { wait = 'load' } = {}) {
    const p = this.waitEvent('Page.loadEventFired', 60000).catch(() => null);
    await this.send('Page.navigate', { url });
    if (wait === 'load') await p;
    return true;
  }

  async setFile(selector, files) {
    const doc = await this.send('DOM.getDocument', { depth: 1, pierce: true });
    const { nodeId } = await this.send('DOM.querySelector', {
      nodeId: doc.root.nodeId,
      selector,
    });
    if (!nodeId) throw new Error('no node for ' + selector);
    await this.send('DOM.setFileInputFiles', { nodeId, files });
    return true;
  }

  close() {
    try { this.ws.close(); } catch {}
  }
}

async function launch(opts = {}) {
  const port = opts.port || 9300 + Math.floor(Math.random() * 400);
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cdp-'));
  const width = opts.width || 1920;
  const height = opts.height || 855;
  const args = [
    '--headless=new',
    '--remote-debugging-port=' + port,
    '--user-data-dir=' + profile,
    '--window-size=' + width + ',' + height,
    '--force-device-scale-factor=1',
    '--force-color-profile=srgb',
    '--disable-lcd-text',
    '--hide-scrollbars',
    '--disable-extensions',
    '--no-first-run',
    '--no-default-browser-check',
    '--disable-background-timer-throttling',
    '--disable-renderer-backgrounding',
    '--disable-backgrounding-occluded-windows',
    '--allow-file-access-from-files',
    '--autoplay-policy=no-user-gesture-required',
    '--use-gl=angle',
    '--use-angle=swiftshader',
    '--enable-unsafe-swiftshader',
    'about:blank',
  ];
  const proc = spawn(CHROME, args, { stdio: 'ignore' });

  let info = null;
  for (let i = 0; i < 100; i++) {
    try {
      info = await getJson(port, '/json/version');
      if (info?.webSocketDebuggerUrl) break;
    } catch {}
    await new Promise((r) => setTimeout(r, 150));
  }
  if (!info) throw new Error('chrome did not start');

  // open a page target
  const target = await getJson(port, '/json/new?about:blank', 'PUT');
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((res, rej) => {
    ws.addEventListener('open', res, { once: true });
    ws.addEventListener('error', rej, { once: true });
  });
  const s = new Session(ws, port);
  await s.send('Page.enable');
  await s.send('Runtime.enable');
  await s.send('Emulation.setDeviceMetricsOverride', {
    width, height, deviceScaleFactor: 1, mobile: false,
  });
  await s.send('Emulation.setEmulatedMedia', {
    features: [
      { name: 'prefers-reduced-motion', value: 'reduce' },
      { name: 'prefers-color-scheme', value: 'dark' },
    ],
  });

  return {
    session: s,
    port,
    goto: (u, o) => s.goto(u, o),
    eval: (e) => s.eval(e),
    waitFor: (e, t, i) => s.waitFor(e, t, i),
    shot: (f, c) => s.shot(f, c),
    logs: s.logs,
    async close() {
      s.close();
      try { proc.kill(); } catch {}
      try { fs.rmSync(profile, { recursive: true, force: true }); } catch {}
    },
  };
}

module.exports = { launch, Session };

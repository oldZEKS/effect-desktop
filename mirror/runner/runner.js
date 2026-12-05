'use strict';
/*
  Direct WebGL2 runner for the port's shader sources.

  The 15 archived effects have no card in the app, so the UI exporter cannot
  reach them. This page compiles port/shaders/*.glsl as the app does — same
  bodies, same GIPS built-ins, channels bound by role from channels.json — and
  renders at 1024x1024 from the chart.

  It is also the per-pass truth for all 135 passes: one image per pass, so a
  ported pass can be diffed on its own instead of only through an effect.

  Exposed as window.RE; mirror/oracle-passes.js drives it over CDP.
*/

const SIZE = 1024;
const PRELUDE = `#version 300 es
precision highp float;
precision highp int;
#define texture2D texture
uniform vec2 iResolution;
uniform float iTime;
uniform int iFrame;
uniform sampler2D iChannel0;
uniform sampler2D iChannel1;
uniform sampler2D iChannel2;
uniform sampler2D iChannel3;
uniform sampler2D iChannel4;
uniform sampler2D iChannel5;
uniform sampler2D iChannel6;
uniform sampler2D iChannel7;
out vec4 gips_FragColor;
void mainImage(out vec4 fragColor, in vec2 fragCoord);
void main() { mainImage(gips_FragColor, gl_FragCoord.xy); }
`;

const canvas = document.createElement('canvas');
canvas.width = canvas.height = SIZE;
const gl = canvas.getContext('webgl2', {
  alpha: true,
  antialias: false,
  depth: false,
  stencil: false,
  preserveDrawingBuffer: true,
  premultipliedAlpha: false,
});
if (!gl) throw new Error('webgl2 unavailable');

const state = {
  sources: new Map(),
  programs: new Map(),
  channels: null,
  textures: null,
  chart: null,
  index: null,
};

// ---------------------------------------------------------------- annotations

function splitTop(s) {
  const out = [];
  let cur = '', depth = 0, q = null;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (q) { cur += c; if (c === q && s[i - 1] !== '\\') q = null; continue; }
    if (c === '"' || c === "'") { q = c; cur += c; continue; }
    if ('[({'.includes(c)) depth++;
    if ('])}'.includes(c)) depth--;
    if (c === ',' && depth === 0) { out.push(cur); cur = ''; continue; }
    cur += c;
  }
  if (cur.trim()) out.push(cur);
  return out;
}

function parseOptions(raw) {
  const body = raw.trim().replace(/^\[/, '').replace(/\]$/, '');
  return body.split('|').filter((p) => p.trim()).map((part, i) => {
    const at = part.lastIndexOf(':');
    if (at < 0) return { label: part.trim(), value: i };
    const v = part.slice(at + 1).trim();
    return { label: part.slice(0, at).trim(), value: /^-?\d+(\.\d+)?$/.test(v) ? +v : v };
  });
}

function parseAnnotation(text) {
  const a = {};
  for (const part of splitTop(text)) {
    const at = part.indexOf('=');
    if (at < 0) { if (part.trim() === 'hidden') a.hidden = true; continue; }
    const k = part.slice(0, at).trim();
    const v = part.slice(at + 1).trim().replace(/^["']|["']$/g, '');
    if (k === 'options') a.options = parseOptions(v);
    else if (k === 'value' && v.startsWith('(')) a.value = v.replace(/[()]/g, '').split(',').map(Number);
    else if (['min', 'max', 'step', 'channel', 'random'].includes(k)) a[k] = +v;
    else if (k === 'value') a.value = Number.isFinite(+v) ? +v : v;
    else a[k] = v;
  }
  return a;
}

const UNIFORM_RE = /^\s*uniform\s+(\w+)\s+(\w+)\s*(\[(\d+)\])?\s*;\s*(?:\/\/\s*(.*))?$/;

function annotations(src) {
  const map = new Map();
  for (const line of src.split(/\r?\n/)) {
    const m = line.match(UNIFORM_RE);
    if (!m) continue;
    map.set(m[2], { type: m[1], array: m[4] ? +m[4] : null, ann: m[5] ? parseAnnotation(m[5]) : {} });
  }
  return map;
}

// ---------------------------------------------------------------- assets

async function get(path) {
  const r = await fetch(path, { cache: 'no-store' });
  if (!r.ok) throw new Error(`${r.status} ${path}`);
  return r;
}

async function source(file) {
  if (!state.sources.has(file)) state.sources.set(file, await (await get(`/p/shaders/${file}.glsl`)).text());
  return state.sources.get(file);
}

function makeTex(w, h, pixels, flip) {
  const t = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, t);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  if (pixels) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, flip ? flipRows(pixels, w, h) : pixels);
  else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
  return t;
}

function flipRows(buf, w, h) {
  const row = w * 4;
  const out = new Uint8Array(buf.length);
  for (let y = 0; y < h; y++) out.set(buf.subarray((h - 1 - y) * row, (h - y) * row), y * row);
  return out;
}

function blankTex() {
  return makeTex(1, 1, new Uint8Array([0, 0, 0, 0]));
}

async function loadImage(url) {
  const img = new Image();
  img.decoding = 'sync';
  img.src = url;
  await img.decode();
  return img;
}

async function imageTex(url) {
  const img = await loadImage(url);
  const t = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, t);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE, img);
  return t;
}

// ---------------------------------------------------------------- programs

function compile(type, src, file) {
  const s = gl.createShader(type);
  gl.shaderSource(s, src);
  gl.compileShader(s);
  if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) {
    const log = gl.getShaderInfoLog(s) || '';
    gl.deleteShader(s);
    const m = log.match(/ERROR: \d+:(\d+)/);
    throw new Error(`${file}: ${log.trim().split('\n')[0]}${m ? ` (source line ${+m[1] - PRELUDE.split('\n').length + 1})` : ''}`);
  }
  return s;
}

function build(file, src) {
  const vs = compile(gl.VERTEX_SHADER, `#version 300 es
precision highp float;
const vec2 P[3] = vec2[3](vec2(-1.0, -1.0), vec2(3.0, -1.0), vec2(-1.0, 3.0));
void main() { gl_Position = vec4(P[gl_VertexID], 0.0, 1.0); }`, file);
  const fs = compile(gl.FRAGMENT_SHADER, PRELUDE + src, file);
  const p = gl.createProgram();
  gl.attachShader(p, vs);
  gl.attachShader(p, fs);
  gl.linkProgram(p);
  gl.deleteShader(vs);
  gl.deleteShader(fs);
  if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(`${file}: link ${gl.getProgramInfoLog(p)}`);
  return p;
}

function program(file) {
  if (!state.programs.has(file)) {
    // synchronous build needs the source already fetched
    state.programs.set(file, build(file, state.sources.get(file)));
  }
  return state.programs.get(file);
}

// ---------------------------------------------------------------- uniforms

const SAMPLER = /^sampler/;

function setUniforms(prog, file, src, bindings, report) {
  const anns = annotations(src);
  const count = gl.getProgramParameter(prog, gl.ACTIVE_UNIFORMS);
  for (let i = 0; i < count; i++) {
    const info = gl.getActiveUniform(prog, i);
    const loc = gl.getUniformLocation(prog, info.name);
    if (!loc) continue;
    const base = info.name.replace(/\[0\]$/, '');
    const meta = anns.get(base) || { type: info.type === gl.SAMPLER_2D ? 'sampler2D' : '', ann: {} };
    const ann = meta.ann || {};

    if (SAMPLER.test(meta.type) || info.type === gl.SAMPLER_2D) {
      const slot = /^iChannel(\d)$/.exec(base);
      const role = slot ? bindings[slot[1]] : ann.ui === 'texture' ? `texture:${ann.default || ''}` : null;
      const unit = i;
      gl.activeTexture(gl.TEXTURE0 + unit);
      let tex = null;
      if (!role) {
        report.stubs.push(`${base}:${ann.default ? 'texture?' : 'unbound'}`);
      } else if (role === 'source') tex = bindings.__source;
      else if (role === 'original') tex = state.chart;
      else if (role === 'feedback') tex = bindings.__feedback || blankTex();
      else if (role.startsWith('texture:')) tex = bindings.__tex[role.slice(8)] || null;
      if (!tex) {
        tex = blankTex();
        report.stubs.push(`${base}:${role}`);
      }
      gl.bindTexture(gl.TEXTURE_2D, tex);
      gl.uniform1i(loc, unit);
      continue;
    }

    const n = info.size;
    const v = ann.value !== undefined ? ann.value : ann.default !== undefined ? ann.default : 0;
    const arr = Array.isArray(v) ? v : null;
    const fill = (k) => (arr ? arr[k % arr.length] : typeof v === 'number' ? v : 0);

    switch (info.type) {
      case gl.FLOAT:
        if (n > 1) gl.uniform1fv(loc, Float32Array.from({ length: n }, (_, k) => fill(k)));
        else gl.uniform1f(loc, fill(0));
        break;
      case gl.INT:
      case gl.BOOL:
        if (n > 1) gl.uniform1iv(loc, Int32Array.from({ length: n }, (_, k) => fill(k) | 0));
        else gl.uniform1i(loc, fill(0) | 0);
        break;
      case gl.FLOAT_VEC2: gl.uniform2fv(loc, Float32Array.from([fill(0), fill(1)])); break;
      case gl.FLOAT_VEC3: gl.uniform3fv(loc, Float32Array.from([fill(0), fill(1), fill(2)])); break;
      case gl.FLOAT_VEC4: gl.uniform4fv(loc, Float32Array.from([fill(0), fill(1), fill(2), fill(3)])); break;
      case gl.INT_VEC2: gl.uniform2iv(loc, Int32Array.from([fill(0) | 0, fill(1) | 0])); break;
      case gl.INT_VEC3: gl.uniform3iv(loc, Int32Array.from([fill(0) | 0, fill(1) | 0, fill(2) | 0])); break;
      case gl.INT_VEC4: gl.uniform4iv(loc, Int32Array.from([fill(0) | 0, fill(1) | 0, fill(2) | 0, fill(3) | 0])); break;
      default:
        report.stubs.push(`${base}:${info.type}`);
    }
  }
}

// ---------------------------------------------------------------- render

const target = (() => {
  const tex = makeTex(SIZE, SIZE, null, false);
  const fbo = gl.createFramebuffer();
  gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
  if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) throw new Error('fbo incomplete');
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  return { tex, fbo };
})();

const scratch = (() => {
  const tex = makeTex(SIZE, SIZE, null, false);
  const fbo = gl.createFramebuffer();
  gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  return { tex, fbo };
})();

const vao = gl.createVertexArray();

function draw(prog) {
  gl.bindVertexArray(vao);
  gl.viewport(0, 0, SIZE, SIZE);
  gl.useProgram(prog);
  gl.drawArrays(gl.TRIANGLES, 0, 3);
}

function read() {
  const px = new Uint8Array(SIZE * SIZE * 4);
  gl.bindFramebuffer(gl.FRAMEBUFFER, target.fbo);
  gl.readPixels(0, 0, SIZE, SIZE, gl.RGBA, gl.UNSIGNED_BYTE, px);
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  const c = document.createElement('canvas');
  c.width = c.height = SIZE;
  const ctx = c.getContext('2d');
  const img = ctx.createImageData(SIZE, SIZE);
  img.data.set(flipRows(px, SIZE, SIZE));
  ctx.putImageData(img, 0, 0);
  return c.toDataURL('image/png');
}

function clear() {
  gl.bindFramebuffer(gl.FRAMEBUFFER, target.fbo);
  gl.clearColor(0, 0, 0, 0);
  gl.clear(gl.COLOR_BUFFER_BIT);
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
}

async function runPass(file, src, inputTex, report, feedbackTex) {
  const prog = program(file);
  gl.bindFramebuffer(gl.FRAMEBUFFER, target.fbo);
  gl.clearColor(0, 0, 0, 0);
  gl.clear(gl.COLOR_BUFFER_BIT);
  gl.useProgram(prog);
  gl.uniform2f(gl.getUniformLocation(prog, 'iResolution'), SIZE, SIZE);
  gl.uniform1f(gl.getUniformLocation(prog, 'iTime'), 0);
  gl.uniform1i(gl.getUniformLocation(prog, 'iFrame'), 0);
  const bindings = {
    ...(state.channels.shaders[file] || {}),
    __source: inputTex,
    __feedback: feedbackTex,
    __tex: state.textures,
  };
  setUniforms(prog, file, src, bindings, report);
  gl.bindVertexArray(vao);
  gl.viewport(0, 0, SIZE, SIZE);
  gl.drawArrays(gl.TRIANGLES, 0, 3);
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
}

// ---------------------------------------------------------------- api

async function init() {
  if (state.index) return info();
  state.channels = await (await get('/p/data/channels.json')).json();
  state.index = await (await get('/p/textures/index.json')).json();
  state.textures = {};
  for (const group of ['library', 'filmGrain', 'uploads']) {
    for (const e of state.index[group]) {
      state.textures[e.name] = await imageTex(`/p/textures/${e.file}`);
      state.textures[e.name.replace(/\.[^.]+$/, '')] = state.textures[e.name];
    }
  }
  state.chart = await imageTex('/chart.png');
  return info();
}

function info() {
  return {
    size: SIZE,
    renderer: gl.getParameter(gl.RENDERER),
    version: gl.getParameter(gl.VERSION),
    textures: Object.keys(state.textures).length,
    passes: state.sources.size,
  };
}

async function renderPass(file, opts = {}) {
  const report = { file, ok: false, stubs: [], errors: [] };
  try {
    const src = await source(file);
    const prog = program(file);
    await runPass(file, src, opts.source || state.chart, report, null);
    report.ok = true;
    report.png = read();
    report.uniforms = gl.getProgramParameter(prog, gl.ACTIVE_UNIFORMS);
  } catch (e) {
    report.errors.push(String(e.message || e));
  }
  return report;
}

async function renderChain(files, opts = {}) {
  const report = { files, ok: false, stubs: [], errors: [] };
  try {
    let input = state.chart;
    for (let i = 0; i < files.length; i++) {
      const file = files[i];
      const src = await source(file);
      program(file);
      await runPass(file, src, input, report, i ? null : null);
      input = target.tex;
      if (i < files.length - 1) {
        // copy target into scratch so the next pass reads a stable texture
        gl.bindFramebuffer(gl.READ_FRAMEBUFFER, target.fbo);
        gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, scratch.fbo);
        gl.blitFramebuffer(0, 0, SIZE, SIZE, 0, 0, SIZE, SIZE, gl.COLOR_BUFFER_BIT, gl.NEAREST);
        gl.bindFramebuffer(gl.FRAMEBUFFER, null);
        input = scratch.tex;
      }
    }
    report.ok = true;
    report.png = read();
  } catch (e) {
    report.errors.push(String(e.message || e));
  }
  return report;
}

window.RE = { init, info, renderPass, renderChain, source, SIZE };

// write a render back to port/effects/<dir>/<name>.png through the dev server
RE.save = async (dir, name, dataUrl) => {
  const blob = await (await fetch(dataUrl)).blob();
  const r = await fetch(`/__blob/${dir}/${name}`, { method: 'POST', body: blob });
  return r.json();
};

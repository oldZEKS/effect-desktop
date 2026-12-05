# Port brief: effect desktop → C

Ground truth for the C rewrite. Everything here describes the mirrored build as
it actually exists on disk, not as the live product documents it.

## What the app does

Browser-native image/video effect editor. One photo or video in, a stack of
user-ordered effect nodes applied through WebGL2 fragment shaders, then export
to PNG/JPEG/WebP/MP4/WebM.

- 92 effect definitions, 77 active in `explore`, 15 archived
- 9 categories: Adjust 11, Color 5, Film 11, Retro 10, Glitch 9, Print 10,
  Blur 12, Distort 19, Overlay 5
- 134 community presets, each an effect graph snapshot serialized as JSON
- 87 GLSL sources, 477 KB total, in `public/effects/<Group>/<name>.glsl`

## Runtime pieces

| Piece | Where | Notes |
|---|---|---|
| UI + editor core | `public/assets/index-BYavwHzb.js` | 678 KB, one file, minified, obfuscated globals |
| CSS | `public/assets/index-BzcA8VQN.css` | 230 KB |
| Export pipeline | `export-gated-*.js`, `BatchExporter-*.js` | canvas capture + ffmpeg |
| Video I/O | `mediabunny-*.js` 504 KB | mux/demux, mp4/webm |
| HEIC decode | `heic.worker-*.js` + `libheif-BfiPCEgt.wasm` 1.4 MB | |
| Video encode | `public/ffmpeg/ffmpeg-core.{js,wasm}` | 30.7 MB wasm |
| LUTs | `public/assets/*.lutg` | 4 files, 1.3 MB total, `.cube`-like binary |
| Film stocks | `public/effects/Film/data/**/*.bin` | 0.4 MB each, per-stock response curves |
| Logo/branding | `public/img/*` | still proprietary, replace before shipping |

## Core data formats

### Effect manifest — `public/effects.json` (24 KB)

```jsonc
{
  "popular": ["paper-texture", "duotone", ...],   // 52 ids
  "mostPopular": [ ... ],                          // 7 ids
  "explore": [ ... ],                              // 77 ids, render order
  "categories": [                                  // 9
    { "name": "Adjust", "effects": [ /* full effect records */ ] }
  ]
}
```

### Effect graph node

The unit of work. An ordered array of these is the whole edit state.

```json
{ "id": "noise", "isOn": true,
  "values": { "strength": 1.7, "grainSize": 1.02, "minGrain": 0,
              "chroma": 0.11, "shadowWeight": 1, "midWeight": 0.5,
              "highlightWeight": 1, "grainSpeed": 0 },
  "meta": { "d_curve": { "curvePoints": [ {"id":"pt-1","x":0,"y":0},
                                          {"id":"pt-2","x":1,"y":1} ] } } }
```

- `values` keys map 1:1 to shader uniforms (`uStrength`, `uGrainSize`, ...)
- `meta` holds editor-only shapes: bezier curve points, gradient stops, masks
- `id` matches the `.glsl` basename or the effect record's shader id
- `isOn` false means pass-through, node stays in the stack

### Preset — `public/api-presets-public.json` (378 KB, 134 entries)

```json
{ "id": 5611, "name": "Line halftone", "username": "Local",
  "share_id": "line-halftone", "cover_url": "/shared/line-halftone.jpg",
  "cover_mime": "image/jpeg", "has_cover_orig": true,
  "data": { "snapshot": "<the graph JSON, as a string>" } }
```

`data.snapshot` is a JSON string containing `{ graph, layers, ... }`. Parse it
twice. Tags come from `public/api-presets-tags.json`:
Print & Paper 15, Drawing & Painting 11, Y2K 11, Film & Tv 6.

### Shaders — `public/effects/<Group>/<name>.glsl`

GLSL ES 3.00 (WebGL2). Uniform naming is `u`-prefixed camelCase. Every shader
takes `uTexture` (sampler2D), `uResolution`/`uSize`, `uTime`, and its own params.
Some sample extra textures from `public/effects/users/effect-app/textures/`.

## Port targets

Three viable shapes, in order of effort:

1. **C + GLFW + OpenGL 3.3 core.** Direct mapping of the GLSL to desktop GL
   (mostly free, `#version 300 es` → `#version 330 core`, `precision` lines and
   `texture()` stay). Keeps the 87 shaders as-is. Export via libavcodec instead
   of ffmpeg-wasm. Recommended: closest to the original pipeline, no browser.
2. **C + wgpu-style abstraction / SDL3 GPU.** More work, portable to Metal/Vulkan.
   Shaders need translation to WGSL.
3. **C compiled to wasm.** Keeps the web shell, replaces the JS editor. Least
   useful given the desktop target.

## Order of work

1. Manifest layer: parse `effects.json`, one struct per effect record, id →
   shader path lookup. Test: print 92 effects, 77 explore, 9 categories.
2. Graph layer: parse a preset snapshot into an ordered node list, resolve each
   `id` to a shader and each `values` key to a uniform. Test: load all 134
   presets, zero unresolved ids.
3. Shader compile pass: compile all 87 `.glsl` at startup, report link errors.
   Test: 87 compiled, 0 errors (some need the `#version` rewrite).
4. Renderer: one FBO ping-pong chain, apply N nodes in order, sRGB in/out.
   Test: load a PPM, apply `paper-texture`, export, compare to the JS output
   within a tolerance.
5. UI: minimal immediate-mode tree — effect list grouped by category, node stack
   with reorder/toggle, param sliders generated from `values`.
6. Export: PNG/JPEG via libpng/libjpeg, video via libavcodec. Test: 3-second
   clip in, same clip out with grain applied.

## Acceptance tests

- [ ] all 92 effect records parse, 77 renderable
- [ ] all 134 presets resolve to a full node chain
- [ ] all 87 shaders compile and link
- [ ] pixel output of 5 representative effects matches the browser build
      (halftone, film grain, RGB shift, paper texture, duotone)
- [ ] export produces a valid PNG and a playable MP4
- [ ] no network calls at runtime

## What is not in git

`public/shared/` 112 MB, `public/effects/` 102 MB, `public/ffmpeg/` 31 MB,
`public/start/` 8 MB. All crawl-fetched. Rebuild before porting:

```powershell
node mirror/update-live.js      # effects/, ffmpeg/, start/, bundles
node mirror/presets.js          # shared/ covers, preset json
node mirror/patch-desktop.js    # seams (not needed for a pure C port)
```

Shader sources and `effects.json` are inside `public/effects/` and
`public/effects.json`, both restored by step 1. Port the shaders out first,
they are the part that carries the value.

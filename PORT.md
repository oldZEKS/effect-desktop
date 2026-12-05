# port plan: effect desktop → native C

The deliverable is one native Windows executable. Raven draws the whole
interface from `c/ui/main.xml`; our own renderer draws the image stage inside a
Raven `Viewport`; every effect program is written in this repo. No HTML, no
JavaScript, no browser process, no network at runtime. The interface matches the
mirror pixel for pixel, and the effects match by measured output, not by
borrowed code.

This file is the plan. The work orders that execute it are in
[`port/TASKS.md`](TASKS.md). The module map is in
[`port/ARCHITECTURE.md`](ARCHITECTURE.md). The effect program contract is in
[`port/effects/README.md`](effects/README.md).

## hard rules

1. **No web technology at runtime.** No HTML, no CSS engine, no JS, no
   WebView2, no Electron. The UI is Raven widgets and Raven XML.
2. **The chrome is measured, not reinterpreted.** Every box, pad, gap, radius,
   colour and type size comes from `port/ui/spec/*.json`, captured from the
   running mirror. Nothing is eyeballed.
3. **The effects are effect.app's effects, ported.** All 135 programs ship in
   this repo under `port/shaders/`, committed, and the build derives every shader
   from them mechanically. Nothing is re-invented and nothing is re-designed: the
   same math, the same uniforms, the same look. The port changes the dialect
   (GLSL ES 3.00 → Vulkan 450) and the plumbing (loose uniforms → one param
   block, `iChannelN` → our bindings). It does not change a body.
4. **Preset compatibility is an interface obligation.** Presets store
   `{id, values}`; the same effect ids and the same value keys must resolve, with
   the ranges and defaults the shaders declare. Those annotations are exact data,
   read from the sources, never guessed.
5. **Offline, private, local.** No telemetry, no auth, no watermark, no paywall,
   no CDN. Everything the app needs is in the build directory or `port/`.

## the app being ported

Image and short-video effect editor. One photo or clip in, an ordered stack of
effect nodes applied through fragment shaders, export to PNG/JPEG/WebP/MP4/WebM.

| | |
|---|---|
| effects | 92 definitions, 135 shader passes, 956 parameters |
| presets | 134, each a serialized effect graph |
| categories | Adjust 11, Color 5, Film 11, Retro 10, Glitch 9, Print 10, Blur 12, Distort 19, Overlay 5 |
| LUTs | 5 (`.lutg`, 65³ and 33³ cubes) |
| film stocks | 31 response curves (`.bin`, 0.4 MB each) |
| reference window | 1920×855 at dpr 1, minimum 1280×720 |

## layout, as measured

At 1920×855, every panel is a fixed-width rail and the stage takes the rest.
There is no proportional scaling anywhere; the only thing that grows is the
stage.

| element | box | style |
|---|---|---|
| root | 1920×855 | background `#000`, text `oklch(.970 .002 none)` |
| rail | 0,0 56×855 | pad `16 0`, gap 8, tabs 40×40 at x 8, r 8 |
| selector | 56,8 320×839 | r 16, surface `oklch(.2075 .002 none)` |
| selector bar | 56,8 320×104 | pad 20, chip row |
| previews | 68,112 310×735 | pad `4 12 16`, gap 16 |
| section | 68,116 286× | gap 12, title 20 px |
| card | 135×227 | r 8 cover, 12 px label |
| layers | 382,8 256×839 | r 16 |
| stage | 638,8 1018×839 | viewport, transparent to window |
| controls | 1656,8 256×839 | r 16 |

Type: Baikal variable 285–850 for everything, CommitMono for numeric values.
Body 14 px, panel titles 20 px, card labels 12 px, body text 16 px.

The flex rules in CSS reduce to one structure, so the port uses one:

```
HBox
  rail      fixed 56
  selector  fixed 320, margin 8
  layers    fixed 256, margin 8 6 8 0
  stage     fill
  controls  fixed 256, margin 8
```

Inside a panel, `VBox` with measured `Spacing`, `ScrollBox` for the card grid,
`Border` with explicit `Background`/`CornerRadius` for every surface. Dialogue
boxes are `Overlay` + scrim `Border`. No default Raven skin is visible anywhere:
every role is set from `tokens.json`, every control is restyled.

## what a clone already has

```
port/shaders/<filename>.glsl 135 programs, plaintext, committed - the port source
port/data/effects.json        92 records, 9 categories, explore order, popular
port/data/shaders.json        135 pass index: filename, uniforms, channels, lines
port/data/presets.json        134 presets (data.snapshot is a JSON string)
port/data/presets-tags.json   4 tag groups
port/data/luts/*.lutg         5 LUTs
port/data/film/**/*.bin       31 film response curves
port/ui/tokens.json           303 colour roles resolved to rgb(), type stack
port/ui/layout.json           boxes at rest, empty editor
port/ui/layout-applied.json   boxes with an image and a preset applied
port/ui/texts.json            129 visible strings, in source order
```

What a clone does not have, and each is a task:

- **parameter metadata** (label, kind, min, max, step, default, options) for the
  uniform set — `shaders.json` carries names and types only. Recovered from the
  uniform annotations on the decrypted shaders and cross-checked against the
  rendered controls, into `port/data/params/<effect>.json` (A03). 761 visible
  rows across 77 card effects, plus the `hidden` uniforms the render still sets.
  This is the interface the sliders and the presets both read, so it must be exact.
- **state goldens** — 28 screenshots + a per-state element tree (A01, A02).
- **effect oracle renders** — 77 card effects at fixed parameters on a fixed
  input (A04), one PNG each plus the settings that produced it. Produced once on
  the machine that has the mirror, committed, then used by every parity test.
  Gemini never needs the browser to verify output.
- **per-pass renders and the archived set** — `mirror/runner/` compiles
  `port/shaders/*.glsl` directly in WebGL2 with the port's prelude, binds the
  channels by role, and renders every pass at 1024² into
  `port/effects/passes/`, plus the 15 archived effects' pass chains into
  `port/effects/oracle-archived/`. That is the only oracle for effects the app
  no longer shows, and it lets a single ported pass be diffed on its own. LUT
  and atlas channels (`curve:`, `ramp`, `atlas:`) are reported as stubs because
  they are generated data, not files.
- **textures** — the files the `ui=texture` parameters choose from and the
  paper/atlas/pattern channels bind: 11 library files in `port/textures/library`,
  18 Film Grain stocks in `port/textures/film-grain`, hashed crawl uploads beside
  them, all indexed by sha256 in `port/textures/index.json` (A07).
- **fonts** — `public/fonts/Baikal.woff2` and `CommitMono.woff2`, converted to
  TTF for Raven (A06).

Channel roles in the shader contract: `iChannel0` is always the source;
`iChannel2` is a texture-library choice or a feedback buffer; `iChannel5` is the
runtime-built curve LUT; `iChannel7` is a second sample of the source.
`port/data/channels.json` records the role per effect so the host binds the right
thing instead of guessing from an index (A03).

## the shader port

The 135 sources are GLSL ES 3.00 written for a ShaderToy-style runtime (GIPS).
Each begins with an annotation header, and each uniform carries its own metadata
inline:

```glsl
uniform float amount;      // label=spread, value=5.0, min=0.0, max=30.0, step=0.5
uniform int curve_apply_mode; // ui=switcher, label=apply mode, options=[N:0|C:1|L:2]
uniform int d_texture;     // ui=texture, label=Texture, channel=2, default=paint-c
```

That is the whole interface: label, kind, range, step, default, options, and the
channel a texture picker binds to. It is data, and it is exact. `mirror/params.js`
turns it into `port/data/params/<effect>.json` and `port/data/channels.json`.

The port itself is mechanical. A prelude supplies what GIPS supplied.
`port/prelude.glsl` is that prelude, as text: the same declarations the direct
runner compiles against, so a pass and its oracle render agree on everything
except the version and the uniform block.

| GIPS | our prelude |
|---|---|
| `uniform vec2 iResolution` | `c.size` |
| `uniform vec2 iSrcResolution` | full source size, host-filled |
| `uniform vec2 iWindowOffset`, `iWindowSize` | the sub-rectangle this pass processes |
| `uniform float iTime`, `iFrame` | frame clock, deterministic |
| `iChannel0..N` | source, texture library, feedback, curve LUT, per `channels.json` |
| effect uniforms | one `float v[1024]` block, `c.base` offset |
| `mediump`/`lowp` | dropped; desktop `float` only |
| `#version 300 es` | `#version 450` |

`tools/port-shaders.py` applies exactly those rewrites and nothing else: it
strips `precision` lines, moves uniform declarations into a generated block,
substitutes the version, and writes `c/shaders/ported/<file>.glsl` plus
`c/shaders/ported/index.json`. A ported body is never hand-edited. If it fails to
compile, the prelude is wrong.

`port/shaders/<name>.glsl` is the authority. The ported file is a derivative, and
`tools/port-shaders.py --check` proves every ported file is still a pure function
of its source.

## parity method

Three oracles, two tolerances.

**Chrome.** For each state, a PNG and a tree: every element with a box, its
class, text, and a fixed subset of computed style. The C build is diffed against
the PNG per region.

- flat surfaces, borders, radii, panels: **no pixel may differ by more than 1**
  in any channel
- text: mean absolute error ≤ 8/255 inside the text box, ink coverage within 3%
- stage content: ≤ 2/255 for a pass-through frame

**Effects.** There are no tolerance classes any more. The programs are the
original programs, so the output is the original output: **mean absolute error ≤
1/255, p99 ≤ 2/255** at 1024², on the chart input, for all 92. Anything larger is
a port bug — a precision downgrade, a mis-bound channel, a wrong window rect —
not a tolerance to widen. The two known sources of drift are `mediump`
(use `float` everywhere) and texture filtering (keep the original sampler
settings), both of which are fixable, not acceptable.

The input is synthetic on purpose: a colour chart, luma and chroma ramps, a zone
plate for aliasing, and a fractal scene for perceptual checks. Deterministic,
license-free, and a harder test than a photo.

## phases and gates

| phase | ends when |
|---|---|
| 0 oracle | 28 states, 28 specs, 77 effect renders, params and channel roles for every card, fonts, texture library — committed |
| 1 shell | window, rail, three panels, exact backgrounds and radii; chrome diff passes with no content |
| 2 stage | PNG/JPEG in, fit, zoom, pan, checkerboard, export unchanged; pass-through diff ≤ 2 |
| 3 one effect | graph resolves, monochrome renders, sliders move it, preset applies |
| 4 effects | all 135 programs ported and compiled, 92 effects render at ≤ 1/255 |
| 5 presets | all 134 apply to the loaded image, thumbnails, tags, sections |
| 6 export | PNG, JPEG, WebP, MP4, WebM, batch export, video length and quality |
| 7 timeline | video load, playback, keyframes, scrub, mute, duration |
| 8 polish | modals, menus, popovers, toasts, drag-drop, shortcuts, full-matrix 0-diff |

## port order

The programs are already written; what arrives in stages is the renderer feature
each group needs. Port and verify in this order, because later groups reuse the
earlier plumbing. `n p` = number of passes.

| stage | needs | programs |
|---|---|---|
| 1 single pass, source only | one pipeline, one param block | curves, levels, exposure, contrast, hue-saturation, color-balance, color-temperature, rgb-gain-gamma, color-matrix, color-grading, gradient-map, duotone, monochrome |
| 2 multi-pass chains | ping-pong targets, pass ordering | thermal `3p`, threshold `3p`, halation `4p`, bloom `3p`, ntsc `3p`, pixel-sort `14p`, bevel `4p`, bevel-1..4, gaussian-blur `3p`, circular-blur `4p`, crystal-prism `4p`, texture-displacement `4p`, modulation `2p`, grid-split `2p`, paper-texture `2p`, motion-trails `2p`, blob-tracker `2p` |
| 3 curve LUT | runtime curve → 256×1 texture, `iChannel5` | hue-curves, curves, layer-mix-curve |
| 4 feedback | ping-pong history, reset per frame, `@feedback channel=N` | ink-bleed, motion-trails, blob-tracker, jpeg-glitch, film-grain |
| 5 texture library | 11 files, `ui=texture` parameters, `iChannel2` | film-grain, layer-mix, layer-mix-curve, scatter, texture-blur, texture-displacement, risograph, paper-scan, emboss, paper-cutout |
| 6 film curves | 31 `.bin` curves uploaded as LUTs | film-classic, film-vintage, film-bw, film-infrared, film-instant |
| 7 everything else | — | vhs, crt-screen, led-screen, apple-ii, macpaint, ascii, dither, dither-pro, dither-v3, glitch, jpeg-glitch, rgb-shift, rgb-shift-v2, frame-drop, stripe, halftone-screen, -v2, -v3, risograph, paper-scan, paper-cutout, emboss, motion-blur, radial-blur, radial-blur-v2, zoom-blur, zoom-blur-v2, blur-sharpen, depth-of-field, camera-shake, texture-blur, elastic-grid, reeded-glass, cubify, perspective, pinch, pinch-v2, polar-to-rectangular, -v2, rectangular-to-polar, -v2, ripple, ripple-v2, swirl, swirl-v2, scatter, transform, transform-v2, text, noise, star-glow, vignette, vignette-v2 |

An effect is done when its ported program is byte-identical to what
`tools/port-shaders.py` produces, compiles to SPIR-V with no warnings, renders a
frame that differs from pass-through, and lands at ≤ 1/255 against the oracle at
1× and 4×.

## open decisions

- **Build toolchain.** MSVC 2022 Build Tools is present; CMake is present;
  Vulkan SDK is not. Raven downloads its Vulkan headers at configure time and
  links no Vulkan library. Our shader compilation needs `glslangValidator`, so
  the build either requires the Vulkan SDK or vendors a `glslang` release.
  Decide in T07; recommend vendoring so a clone builds with CMake alone.
- **Font licence.** Baikal is commercial, CommitMono is under the SIL OFL.
  This build is private and local: the woff2 files already on disk are converted
  and shipped. Any distribution needs Baikal licensed or replaced, and a
  replacement changes glyph widths and therefore some label boxes.
- **Video.** MP4 through libavcodec's `libx264` and WebM through `libvpx`
  reproduce the browser's output closely but not bit-exactly. Treat video as
  quality-bounded, not pixel-bounded.
- **Presets that reference archived effects.** 15 effects are archived and not
  in `explore`. They still ship and must still run; some presets need them.

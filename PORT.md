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
3. **Effects are ours.** Programs live in `c/shaders/effects/`. The vendor
   shader bodies are not in this repo, not in its history, and never read by the
   build. `reference/` exists only on the author's machine as a visual oracle
   and is gitignored.
4. **Preset compatibility is an interface obligation.** Presets store
   `{id, values}`; our descriptors must accept the same effect ids and the same
   value keys, with the same ranges, or the 134 community presets stop working.
   Keys and ranges are data. Bodies are ours.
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

- **parameter metadata** (label, kind, min, max, step, default, options) for 956
  uniforms — `shaders.json` carries names and types only. Recovered from the
  uniform annotations on the decrypted shaders and cross-checked against the
  rendered controls, into `port/data/params/<effect>.json` (A03). This is the
  interface the sliders and the presets both read, so it must be exact.
- **state goldens** — 28 screenshots + a per-state element tree (A01, A02).
- **effect oracle renders** — 92 effects at fixed parameters on a fixed input
  (A04). Produced once on the machine that has the mirror, committed, then used
  by every parity test. Gemini never needs the browser to verify output.
- **textures** — the texture library the `ui=texture` parameters choose from:
  11 files, 22 MB, under `public/effects/users/effect-app/textures` (A07).
- **fonts** — `public/fonts/Baikal.woff2` and `CommitMono.woff2`, converted to
  TTF for Raven (A06).

Channel roles in the shader contract: `iChannel0` is always the source;
`iChannel2` is a texture-library choice or a feedback buffer; `iChannel5` is the
runtime-built curve LUT; `iChannel7` is a second sample of the source.
`port/data/channels.json` records the role per effect so the host binds the right
thing instead of guessing from an index (A03).

## parity method

Three oracles, three tolerances.

**Chrome.** For each state, a PNG and a tree: every element with a box, its
class, text, and a fixed subset of computed style. The C build is diffed against
the PNG per region.

- flat surfaces, borders, radii, panels: **no pixel may differ by more than 1**
  in any channel
- text: mean absolute error ≤ 8/255 inside the text box, ink coverage within 3%
- stage content: ≤ 2/255 for a pass-through frame

**Effects, class A (deterministic).** Curves, levels, exposure, contrast, colour
matrix, LUT, film curves, blur, halftone, dither with a fixed matrix: mean
absolute error ≤ 1.0/255 and p99 ≤ 6/255 at 1024², on the chart input.

**Effects, class B (stochastic or animated).** Grain, noise, scatter, glitch,
VHS, anything with a hash or a time term: pixel identity is not the target.
Structurally: SSIM ≥ 0.97, histogram intersection ≥ 0.98, and monotonic response
across five parameter settings.

The input is synthetic on purpose: a colour chart, luma and chroma ramps, a zone
plate for aliasing, and a fractal scene for perceptual checks. Deterministic,
license-free, and a harder test than a photo.

## phases and gates

| phase | ends when |
|---|---|
| 0 oracle | 28 states, 28 specs, 92 effect renders, params and channel roles for 92, fonts, 11 textures — committed |
| 1 shell | window, rail, three panels, exact backgrounds and radii; chrome diff passes with no content |
| 2 stage | PNG/JPEG in, fit, zoom, pan, checkerboard, export unchanged; pass-through diff ≤ 2 |
| 3 one effect | graph resolves, monochrome renders, sliders move it, preset applies |
| 4 effects | 92 effects across 8 batches, each accepted by its class test |
| 5 presets | all 134 apply to the loaded image, thumbnails, tags, sections |
| 6 export | PNG, JPEG, WebP, MP4, WebM, batch export, video length and quality |
| 7 timeline | video load, playback, keyframes, scrub, mute, duration |
| 8 polish | modals, menus, popovers, toasts, drag-drop, shortcuts, full-matrix 0-diff |

## effect batches

Written in dependency order. `n p` = number of passes.

| batch | scope |
|---|---|
| P primitives | fullscreen triangle, separable blur (5 taps × 2), hash/noise, LUT sampler, Bayer + blue-noise, sRGB transfer, CMYK separation |
| 1 adjust + colour | curves, levels, exposure, contrast, hue-saturation, hue-curves, color-balance, color-temperature, rgb-gain-gamma, color-matrix, color-grading, gradient-map, duotone, monochrome, thermal `3p`, threshold `3p` |
| 2 film | film-classic, film-vintage, film-bw, film-infrared, film-instant, film-grain, halation `4p`, bloom `3p`, star-glow, vignette-v2, vignette |
| 3 retro | vhs, ntsc `3p`, crt-screen, led-screen, apple-ii, macpaint, ascii, dither-v3, dither-pro, dither |
| 4 print | halftone-screen-v3, halftone-screen, halftone-screen-v2, risograph, paper-scan, paper-cutout, paper-texture `2p`, ink-bleed, emboss, bevel `4p` |
| 5 glitch | glitch, pixel-sort `14p`, jpeg-glitch, rgb-shift-v2, rgb-shift, frame-drop, modulation `2p`, stripe, grid-split `2p` |
| 6 blur | gaussian-blur `3p`, circular-blur `4p`, motion-blur, radial-blur-v2, radial-blur, zoom-blur-v2, zoom-blur, blur-sharpen, depth-of-field, camera-shake, motion-trails `2p`, texture-blur |
| 7 distort + overlay | elastic-grid, reeded-glass, crystal-prism `4p`, cubify, perspective, pinch-v2, pinch, polar-to-rectangular-v2, polar-to-rectangular, rectangular-to-polar-v2, rectangular-to-polar, ripple-v2, ripple, swirl-v2, swirl, scatter, texture-displacement `4p`, transform-v2, transform, text, noise, blob-tracker `2p`, layer-mix-curve, layer-mix |

An effect is done when it compiles to SPIR-V, its parameters move the picture
the way the oracle does at the same values, and it passes its class test at 1×
and 4×.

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

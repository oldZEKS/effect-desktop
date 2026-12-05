# work orders

The queue for the C port. One order is one task: a scope, a file set, and a
command that says whether it is done. Orders run in the listed order; an order
starts only when its dependencies are green.

Owner is `gemini` unless marked `author`. Author orders produce oracles on the
machine that holds the browser mirror; they land as commits and are then inputs.

## index

| id | title | depends | phase |
|---|---|---|---|
| A01 | state capture harness + 28 goldens | — | oracle |
| A02 | element spec tree per state | A01 | oracle |
| A03 | parameter metadata for 956 uniforms | A01 | oracle |
| A04 | effect oracle renders, 92 effects | A01 | oracle |
| A05 | synthetic test input | — | oracle |
| A06 | fonts to TTF + licence note | — | oracle |
| A07 | texture library (11 files, 22 MB) | — | oracle |
| A08 | purge vendor shader bodies from git history | — | oracle |
| T01 | `c/` scaffold, Raven pinned, builds | A08 | 1 |
| T02 | headless CLI (`--render`, `--shot`, `--selftest`) | T01 | 1 |
| T03 | theme from tokens (303 roles, type stack) | T01, A06 | 1 |
| T04 | chrome skeleton: rail, selector, layers, stage, controls | T03 | 1 |
| T05 | rail tabs + icons | T04 | 1 |
| T06 | selector bar, sections, card grid | T04, A01 | 1 |
| T07 | text: ellipsis, wrapping, numeric font | T03 | 1 |
| T08 | parity harness (`tools/parity.ps1`, `paritydiff`) | T02 | 1 |
| T09 | chrome gate: S01 diff passes | T05–T08 | 1 |
| T10 | image decode (PNG, JPEG, WebP) | T01 | 2 |
| T11 | stage viewport + draw callback + checkerboard | T04, T10 | 2 |
| T12 | fit, zoom, pan, rotate, flip | T11 | 2 |
| T13 | colour: sRGB in, linear workspace, sRGB out | T11 | 2 |
| T14 | PNG/JPEG export of an untouched image | T10, T13 | 2 |
| T15 | JSON parser (`port/data/*`, preset snapshots) | T01 | 3 |
| T16 | effect registry + descriptor loader | T15 | 3 |
| T17 | graph: nodes, order, enable, resolve, clamp | T16 | 3 |
| T18 | param model: label, range, step, default, curve | T17, A03 | 3 |
| T19 | render graph: ping-pong targets, pass loop | T11, T17 | 3 |
| T20 | monochrome end to end + slider wiring | T19, T18 | 3 |
| T21 | port tool: prelude + generator + `--check` | T01 | 4 |
| T22 | Vulkan pipeline per pass, param block, bindings | T19 | 4 |
| T23 | pass chains: ping-pong, comma lists, 14-pass | T22 | 4 |
| T24 | window semantics (`iWindowOffset`/`Size`) | T23 | 4 |
| T25 | curve LUT channel | T23 | 4 |
| T26 | feedback channel | T23 | 4 |
| T27 | texture library + `ui=texture` | T26 | 4 |
| T28 | film curves + LUT effects | T27 | 4 |
| T29 | effects gate: 92/92 at 1× and 4×, ≤ 1/255 | T21–T28 | 4 |
| T30 | preset feed: 134 apply, covers, tags, sections | T18, T06 | 5 |
| T31 | preset save, rename, delete, favourites | T30 | 5 |
| T32 | WebP + batch export | T14 | 6 |
| T33 | video decode (mp4, webm) | T10 | 6 |
| T34 | video encode (libx264, libvpx) | T33 | 6 |
| T35 | timeline: length, scrub, play, mute | T33, T04 | 7 |
| T36 | keyframes + auto keyframe | T35 | 7 |
| T37 | crop frame panel | T12, T18 | 7 |
| T38 | modals: export, crop, save preset, profile, batch, add-url, feedback, settings | T30, T34 | 8 |
| T39 | menus, popovers, tooltips, toasts | T04 | 8 |
| T40 | drag-drop, clipboard paste, shortcuts | T30 | 8 |
| T41 | full matrix gate: 28 states at 0 tolerance | T09, T29, T30, T38–T40 | 8 |
| T42 | package: one exe, `port/` beside it, icon, no console | T41 | 8 |

## oracles (author)

**A01 — capture harness.** `mirror/capture-ui.js`, driven by Playwright against
`http://127.0.0.1:8123`. A state list of `{id, setup, waitFor}`; setup scripts
click real controls only. Determinism: fixed viewport 1920×855, dpr 1, a fixed
input image loaded through the file input, `prefers-reduced-motion`,
`document.fonts.ready`, animations finished, caret hidden, cursor moved off the
window. Output `port/ui/golden/<id>.png`.

States: `S01` empty editor · `S02` image loaded, explore · `S03` effects tab ·
`S04` search "grain" · `S05` favourites empty · `S06` my presets · `S07` what's
new · `S08` account menu · `S09` more menu · `S10` selector collapsed · `S11`
three layers, one off · `S12` layer context menu · `S13` controls, three
effects · `S14` stage zoomed 200% · `S15` portrait image · `S16` export modal,
image · `S17` export modal, video · `S18` crop modal · `S19` save preset · `S20`
profile · `S21` batch export · `S22` add from URL · `S23` feedback · `S24`
settings · `S25` delete confirm · `S26` error toast · `S27` card hover · `S28`
preset applied, controls open.

**A02 — spec tree.** Same run writes `port/ui/spec/<id>.json`:

```json
{"id":"S02","w":1920,"h":855,"nodes":[
  {"p":-1,"t":"body","c":"","x":0,"y":0,"w":1920,"h":855,"pad":"0","gap":"normal",
   "r":"0px","bg":"rgb(0,0,0)","fg":"oklch(.970 .002 none)","fs":16,"fw":400,
   "lh":"normal","txt":"","op":1}
]}
```

Only nodes with non-zero area. `p` is the parent index. `txt` only where the
node has direct text. Colours as computed (may be `oklch()`/`lab()`), numbers
rounded to 0.5 px. Self-check: every child box inside its parent, no negative
sizes, node count stable across two runs.

**A03 — parameter metadata.** Two sources that must agree. First, the uniform
annotations on the decrypted shaders:

```glsl
uniform float amount;  // label=spread, value=5.0, min=0, max=30, step=0.5
uniform int curve_apply_mode; // ui=switcher, label=apply mode, options=[N:0|C:1|L:2]
uniform int d_texture; // ui=texture, label=Texture, channel=2, default=paint-c
```

`mirror/params.js` reads all 135 pass files, merges by effect, and writes
`port/data/params/<effect>.json`:

```json
{"effect":"monochrome","params":[
  {"key":"amount","label":"Amount","kind":"range","min":0,"max":1,"step":0.01,"default":1}]}
```

Second, the check: for 10 effects, open the effect in the running mirror and
compare label, range, step and current value against the file. Then classify
every channel per effect into `port/data/channels.json`:

```json
{"id":"ink-bleed","channels":{"0":"source","2":"feedback"}}
```

Roles: `source`, `texture` (a `ui=texture` parameter picks one of the 11
library files), `feedback` (previous frame), `curve` (LUT built from the curve
params), `duplicate`. Assert: 92 files, ≥ 900 params, every uniform in
`shaders.json` covered, every `ui=texture` param lists options that exist in the
library.

**A04 — effect oracle.** With `A05` as input, render each effect at its
defaults and at three fixed settings, 1024², into
`port/effects/oracle/<id>-d.png`, `-a.png`, `-b.png`, `-c.png`, plus
`port/effects/oracle/<id>.json` with the settings used. 92 × 4 images.

**A05 — test input.** `port/effects/input.png` and `input-4k.png`: a colour
chart (24 patches), luma ramp, chroma ramps, a zone plate, a fine checkerboard,
and a fractal scene tinted to skin, sky and foliage. Deterministic.

**A06 — fonts.** Convert `public/fonts/Baikal.woff2` and `CommitMono.woff2` to
TTF in `assets/fonts/`, note the licence of each in `assets/fonts/README.md`.

**A07 — textures.** Copy the library at
`public/effects/users/effect-app/textures` (11 files, 22 MB) into
`port/textures/`, write `port/textures/manifest.json` with path, size, hash and
the option name each file answers to, and assert that every option named by a
`ui=texture` parameter resolves to a file.

**A08 — history.** `git filter-branch` over `port/shaders`, expire reflog, gc,
force push. Check: `git log --all --name-only | Select-String port/shaders`
returns nothing.

## phase 1 — shell

**T01 — scaffold.** `c/CMakeLists.txt`, `c/cmake/Raven.cmake` with
`FetchContent` and `GIT_TAG 324dc1b03b4420cb8bfefb99cfc06e48cde089dc`,
`c/src/main.c`, `c/ui/main.xml`. `Rinit_ex` with `R_BACKEND_VULKAN`,
`app_name "effect"`, `ui_scale 1`. Window from XML, 1920×855, clear `#000`.
Done: `cmake -S c -B c/build -G "Visual Studio 17 2022" -A x64` then
`cmake --build c/build --config Release` gives `c/build/Release/effect-desktop.exe`
that opens and exits clean on Esc.

**T02 — headless CLI.** Flags:

```
--render <in> --stack <json> --out <png> [--size N] [--time T]
--render <in> --preset <file-or-id> --out <png> [--param k=v]...
--shot <state> --out <png>          # chrome at 1920x855, no OS window
--selftest                          # registry, params, shader compile, exit code
--dump theme|effects|params|presets
```

`--shot` renders the chrome offscreen and writes the same pixels the window
would show. Done: `--selftest` exits 0 and prints counts (92 effects, 134
presets, 956 params); `--shot S01` writes a 1920×855 PNG.

**T03 — theme.** `c/tools/theme-gen.js` reads `port/ui/tokens.json`, converts
`rgb()`, `oklch()`, `lab()`, `color(display-p3 …)` to linear floats, maps the
roles onto `RColorRole` and `RMetric`, and emits `c/src/theme.gen.h`. Runtime
applies them with `Rtheme_set_color`, `Rtheme_set_metric`,
`Rtheme_set_style_color`/`_metric` per widget type, `Rtheme_set_font`. Set
`Rtheme_set_dark(1)`, `Rtheme_set_material(R_MATERIAL_SOLID)`,
`Rtheme_follow_system(0)`. Done: `--dump theme` prints 303 roles; window
background and body text match the golden at 0 tolerance.

**T04 — chrome skeleton.** `c/ui/main.xml`: one `HBox`, five children as in
PORT.md, each a `Border` with measured `Background`, `CornerRadius`, `Padding`
and `Slot.Padding` margins. Stage is `<Viewport Name="stage"/>`.
Done: `--shot S01` diff ≤ 1 on every flat region.

**T05 — rail.** Five icon tabs, 40×40, r 8, active surface, tooltips from
`texts.json`. Icons from Raven's built-in set where one matches
(`raven:image`, `raven:star`, …), otherwise SVG→PNG into `assets/icons/` at 20 px.
Done: rail region 0 diff, hover and active states match S27.

**T06 — selector.** Bar with search field and category chips, `ScrollBox` of
sections, `UniformGrid` of cards 135×227 with 12 px gap, cover `Image` with
`CornerRadius 8`, title 12 px with ellipsis. Populate from `effects.json`.
Done: S02 and S03 pass; 140 cards, six sections, order preserved.

**T07 — text.** One `Label` helper that reproduces CSS: font size, weight 400,
line height, letter spacing, ellipsis for single-line overflow, wrap for
two-line titles, CommitMono for numeric values. Done: `Nearest neighbour`
wraps and truncates exactly as in S02; text boxes match the spec tree.

**T08 — parity harness.** `tools/parity/paritydiff.c` (stb_image from Raven's
`third_party/stb`) compares two PNGs and writes a diff PNG plus a table:
per-region max/mean error, ink coverage, SSIM. `tools/parity.ps1` runs the app,
diffs against a golden, prints a table, exits 1 on failure. Tolerances from
PORT.md. Done: intentionally off-by-one theme fails, correct theme passes.

**T09 — chrome gate.** All chrome states that have no stage content (S01, S03,
S05, S06, S07, S08, S09, S10, S25, S26) pass at the stated tolerance.

## phase 2 — image

**T10 — decode.** stb_image for PNG/JPEG; libwebp for WebP. Orientation from
EXIF. 16-bit PNG down to 16-bit float, then linear. Done: round-trip of the
chart, no colour shift.

**T11 — stage.** `Rviewport_set_draw_callback` hands the `VkCommandBuffer`;
draw the checkerboard and the image quad with our pipeline, viewport and scissor
already set. Recreate targets on `Rviewport_set_resize_callback`. Done: S02
stage region ≤ 2/255, no flicker on resize, no validation errors.

**T12 — view.** Fit (contain, 24 px margin), zoom 10–800% with cursor anchor,
pan clamped to the image, rotate 90°, flip H/V, `Ctrl+0`/`Ctrl+1`. Done: S14
matches at 200% and the same pan offset.

**T13 — colour.** Linear-light float targets, sRGB encode on present and on
export, alpha straight. Done: grey ramp values 0/32/64…255 survive to within
1/255; no double gamma in the chain.

**T14 — export png/jpeg.** libpng and libjpeg-turbo, quality control, metadata
stripped, filename rule `name-effect1-effect2.png`. Done: exported untouched
image is byte-identical to input pixels; exported effect frame matches the
stage.

## phase 3 — graph

**T15 — json.** Small parser: objects, arrays, numbers, strings with escapes,
`true/false/null`, comments tolerated, no external deps. Done: parses all
`port/data/*.json` and all 134 `data.snapshot` strings.

**T16 — registry.** Load `effects.json`, `shaders.json`, `params/*.json`,
`luts/*`, `film/**`. One struct per effect: id, name, category, passes,
channels, params. Done: `--selftest` prints 92 effects, 135 passes, 956 params.

**T17 — graph.** Ordered node list, `isOn`, resolve id → descriptor, value key →
param, clamp to range, defaults for missing, error on unknown key. Done: 134
presets resolve with zero unknown keys.

**T18 — params.** Slider model with label, range, step, default, and the
descriptor's kind; format numbers the way the original does (2 significant
decimals, `%` where the original shows it). Done: S13 rows match label and
value text.

**T19 — pass loop.** Two RGBA16F targets, one fullscreen triangle, bind source,
bind channels, push constants, draw, swap, blit last to the stage. Done:
monochrome renders and exports identically at 1024 and 4096.

**T20 — monochrome end to end.** `port/shaders/monochrome.glsl` through the
generator, one pipeline, sliders wired to the annotation ranges, verified against
`oracle/monochrome-*`. Done: mean ≤ 1/255 and the slider moves it.

## phase 4 — effects

**T21 — port tool.** `tools/port-shaders.py` reads `port/shaders/*.glsl`,
applies the four rewrites in `port/effects/README.md`, and writes
`c/shaders/ported/<file>.glsl` plus `c/shaders/ported/index.json` (passes,
uniform offsets, channels, params with label/min/max/step/default/options/kind).
`--check` re-ports to a temp tree and diffs; any drift fails. Done: 135 ported
files, 135 compile with `glslangValidator -V`, `--check` clean, no body edited by
hand.

**T22 — pipeline per pass.** One `VkPipeline` per ported program, cached by
source hash; descriptor set with `iChannel0..7` and the param block; push
constant with `base/size/srcSize/winOffset/winSize/time/frame`. Done: a single
pass renders the chart and `--selftest` reports frames drawn.

**T23 — pass chains.** Expand each effect's comma list into an ordered pass
sequence, each pass reading the previous target; two RGBA16F targets, swap per
pass; 14 passes for pixel-sort must produce the same image as 14 separate runs.
Done: pixel-sort, gaussian-blur, bevel, halation, texture-displacement byte-match
the oracle.

**T24 — window semantics.** Feed `iWindowOffset`/`iWindowSize` correctly, and
keep the mapping when the stage is zoomed or the export is 4K. Done: a tiled
multi-pass effect shows no seam and matches at 1× and 4×.

**T25 — curve LUT.** Build a 256×1 RGBA LUT from each `ui=curve` parameter and
bind it to the pass's `curve` channel, rebuilt when the curve changes. Done:
hue-curves and curves match the oracle for three curve shapes.

**T26 — feedback.** Bind the pass's own previous frame, clear on frame 0, keep
history stable at any frame rate. Done: ink-bleed spreads and settles like the
oracle at 10, 30 and 60 frames.

**T27 — textures.** Upload the 11 library files as array slices, resolve
`ui=texture` option names to indices, bind to `iChannel2`. Done: scatter,
texture-blur, texture-displacement and layer-mix match.

**T28 — film curves.** Upload the 31 `.bin` curves as 1D LUTs, bind to the
`curve` channel of the film effects. Done: 5 film stocks match within 1/255.

**T29 — effects gate.** All 92 render at ≤ 1/255 mean, p99 ≤ 2/255, at 1× and 4×,
with `--check` clean and no warnings. Done: `--selftest` prints `effects 92/92
frames=92 ok` and exits 0; a single stub body makes it exit 1.

## phase 5 — presets

**T30 — feed.** 134 presets in six sections with the captured order, covers
from `port/data` paths, tag chips, author line. Apply writes the graph, selects
the first node, updates the stage. Done: S02 and S28 pass; applying 134 in a
loop leaves no error and returns to S01 state cleanly.

**T31 — preset write.** Save with cover from canvas, rename, delete, favourite,
share link copy. Local store in `%APPDATA%/effect/presets.json`, atomic write.

## phase 6 — export

**T32 — webp + batch.** libwebp encode; batch runs the queue with progress and
a cancel that leaves finished files. **T33 — decode.** libavformat/lavc for
mp4/webm, frame → RGBA, alpha ignored, colour tags honoured. **T34 — encode.**
libx264 CRF mapped from Good/Better/Best, libvpx VP9 for WebM, loop and
duration honoured, audio copied when present.

## phase 7 — timeline

**T35** timeline strip under the stage: thumbnails, playhead, scrub, play/pause,
loop, mute, duration. **T36** keyframes per node with auto-keyframe on param
change, interpolation linear by default. **T37** crop frame panel: aspect
buttons, W/H, swap, apply, reset.

## phase 8 — polish

**T38** modals as `Overlay` + scrim: export (image/video, format, size,
quality, length), crop, save preset, profile, batch, add-url, feedback,
settings, delete confirm. **T39** menus, popovers, tooltips, toasts, one
animation curve matching the original's 120 ms ease-out. **T40** drag-drop a
file onto the stage, paste from clipboard, shortcuts (space, arrows, `[`/`]`,
`Ctrl+Z`/`Ctrl+Shift+Z`, `Ctrl+E`, `Ctrl+S`, `Esc`). **T41** the 28-state matrix
at the stated tolerances, in one command. **T42** single exe, `port/` beside it,
icon, `WinMain` without a console, installer-optional.

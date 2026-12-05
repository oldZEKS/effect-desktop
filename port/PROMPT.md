# prompt: finish the port

Paste everything below the line into a fresh agent session.

---

You are finishing a native Windows port of a WebGL effect editor. Work in
`https://github.com/oldZEKS/effect-desktop`, on a branch called `port/c`. Clone
it, read `PORT.md`, `port/TASKS.md`, `port/ARCHITECTURE.md` and
`port/effects/README.md` before writing code. Those four files are the spec; this
message is the operating rule on top of them.

If a `c/` directory already exists from an earlier attempt, delete it and start
from the plan. Nothing in it is trusted.

## the rule that decides this

The effects are the effect.app effects. **Port them; do not re-implement them.**
`port/shaders/` holds all 135 original programs, committed, in GLSL ES 3.00.
Every shipped shader must be a derivative of one of those files, produced
mechanically. The port changes the dialect and the plumbing and nothing else:

- `#version 300 es` → `#version 450`, drop `precision` lines
- loose `uniform` declarations → one `float v[1024]` block addressed by `c.base`
- GIPS built-ins (`iResolution`, `iSrcResolution`, `iWindowOffset`,
  `iWindowSize`, `iTime`, `iFrame`) supplied by a prelude
- `iChannelN` bound to source / texture library / feedback / curve LUT per
  `port/data/channels.json`

Write `tools/port-shaders.py` that does exactly those rewrites and emits
`c/shaders/ported/<file>.glsl` plus `c/shaders/ported/index.json`. Support
`--check`: re-port into a temp tree and diff. A ported body that differs from
generator output fails the build. Never hand-edit a ported file. If a program
does not compile, the prelude is wrong.

## forbidden, because the last attempt did all of it

- placeholder shader bodies, hardcoded colours, one-line stand-ins,
  "simplified" loops, `return texture(uSource, v_uv);` under an effect name
- collapsing multi-pass effects into one pass (`pixel-sort` is 14 passes,
  `gaussian-blur` 3, `bevel` 4, `halation` 4, `texture-displacement` 4)
- guessing parameter ranges. They are in the shader annotations:
  `// label=spread, value=5.0, min=0.0, max=30.0, step=0.5`,
  `// ui=switcher, label=apply mode, options=[N:0|C:1|L:2]`,
  `// ui=texture, label=Texture, channel=2, default=paint-c`. Parse them.
  A range that is not in an annotation does not exist.
- `--selftest` that reads counts out of `port/data/*.json` and calls it a pass.
  It must compile all 135 programs, draw one 256² frame per effect, read it back,
  and fail if a frame is missing, black, or identical to pass-through.
- dropping a zip. No prebuilt binaries in the tree. No overwriting `PORT.md`,
  `port/TASKS.md`, `port/ARCHITECTURE.md`, `port/effects/README.md`.
- stopping at scaffold. The job is a running editor, not a project skeleton.

## environment

MSVC 2022 Build Tools and CMake are installed. Raven is fetched by
`cmake/Raven.cmake` at pinned `324dc1b03b4420cb8bfefb99cfc06e48cde089dc` and
builds with MSVC out of the box; the Vulkan headers come down at configure time.
`glslangValidator` is not installed — vendor a `glslang` release binary under
`third_party/glslang/` and wire it into CMake so a clean clone builds with CMake
alone, or document and use the Vulkan SDK if present.

```
cmake -S c -B c/build -G "Visual Studio 17 2022" -A x64
cmake --build c/build --config Release
```

## order of work

Do these in order. Do not skip ahead; each step is the test harness for the next.

1. **Port tool.** 135 files through the generator, `--check` clean, all 135
   compile to SPIR-V with no warnings. Commit `c/shaders/ported/` and the tool.
2. **One pass on screen.** Raven window, stage viewport, one `VkPipeline`, the
   param block, the push constant, a fullscreen triangle. Render the chart
   through `monochrome` and read it back. Screenshot it.
3. **The chain.** Pass sequences from the comma lists, ping-pong RGBA16F targets,
   in linear light, sRGB out. 14-pass pixel-sort must equal 14 separate runs.
4. **Window semantics.** `iWindowOffset`/`iWindowSize` correct and stable from
   preview to 4K export. Tiled multi-pass effects must not seam.
5. **Channels.** curve LUT, feedback with a per-frame reset, the 11-file texture
   library with `ui=texture` options, the 31 film curves as 1D LUTs.
6. **All 92 effects** rendering, at ≤ 1/255 mean and p99 ≤ 2/255 against
   `port/effects/oracle/` if present. If the oracle directory is missing, render
   everything, report the missing oracle, and keep going.
7. **Chrome.** The measured layout: rail 56, selector 320, layers 256, stage
   fill, controls 256, at 1920×855. Build it from `port/ui/tokens.json`,
   `layout.json`, `layout-applied.json`, `texts.json`; if `port/ui/spec/` exists,
   from that. Icons, covers, chips, cards, search — the real components, not text
   buttons where the original has icons.
8. **Interaction.** Layers reorder/toggle, param sliders bound to annotation
   ranges, categories, search, favourites, presets: all 134 apply and resolve
   with zero unknown keys.
9. **Export.** PNG, JPEG, WebP from the linear chain with sRGB encode; then video
   decode/encode through libavcodec; then batch export.
10. **Timeline, modals, menus, drag-drop, shortcuts.** Export/crop/save-preset/
    profile/batch/add-url/feedback/settings, scrim + dialog per the spec.

## definition of done

All of these true in one session, printed by the binary:

- `--selftest` reports `effects 92/92`, `passes 135/135`, `presets 134/134`,
  `params <n>` where n is parsed from annotations, `frames drawn 92`, and exits 0
- `--check` finds no ported file out of sync with its source
- every effect differs from pass-through by > 2/255 mean and is byte-stable
  across two runs
- `--shot <state>` at 1920×855 matches the goldens at the stated tolerances, or,
  with no goldens, matches `port/ui/layout.json` within 0.5 px on every box
- a PNG export of an untouched image is pixel-identical to the input
- the app runs offline with no console window and no network calls

## reporting

Push the branch and post: the commit SHA, the `--selftest` line, the
`glslangValidator` count, a screenshot of the editor with an effect applied, and
a list of anything still open. If you are blocked on something only the repo
owner can supply, name the exact file path and keep working on everything else.
Do not ask questions the four spec files already answer.

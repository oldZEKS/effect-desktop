# architecture

The window is one Raven surface. Raven draws the chrome; our Vulkan pipeline
draws the picture inside the stage viewport. One process, one vsync, no
intermediate image between the two.

```
┌──────────────────────────────────────────────────────────────────────────┐
│ rail 56 │ selector 320 │ layers 256 │  stage (Viewport)  │ controls 256  │
│  icons  │  search,     │  effect    │  our Vulkan pass   │  sliders,    │
│         │  sections,   │  stack     │  checkerboard,     │  crop,       │
│         │  cards       │            │  image, chain      │  timeline    │
└──────────────────────────────────────────────────────────────────────────┘
```

## why Raven

`Rviewport_set_draw_callback` calls us while Raven records its own frame, with
the viewport and scissor already set to the widget, and passes the
`VkCommandBuffer` on the Vulkan backend (`raven_viewport.h`). We bind our
pipeline, draw, unbind; Raven restores its state. No texture copy, no readback,
no compositing seam, and the stage can never show a frame other than the one the
UI was laid out for.

The rest is the reason not to hand-roll a toolkit: retained widgets, a layout
panel set (`HBox`, `VBox`, `Grid`, `Overlay`, `Border`, `SizeBox`, `ScrollBox`,
`Canvas`), styled roles (`RColorRole`, `RMetric`, `Rtheme_set_style_color`), text
shaping and rasterisation, menus, modals, popovers, drag-drop, accessibility,
IME, DPI. Building that from scratch is a year; matching it is a week.

## layout contract

Fixed widths, one filling stage, absolute numbers from `port/ui/spec/`. No
proportional scaling, no fluid rules.

```
HBox
  rail      56                     margin 0
  selector  320                    margin 8 6 8 8
  layers    256                    margin 8 0 8 6
  stage     fill                   margin 8 0 8 6
  controls  256                    margin 8
```

Panels are `Border` with `Background`, `CornerRadius 16`, `Padding` from spec.
Cards are 135×227 in a `UniformGrid` with `Spacing 12`. Stage is a `Viewport`
with no background. Dialogs are `Overlay` children of the window root: a scrim
`Border` at `Background rgba(0,0,0,.6)` and a 480-wide panel, `CornerRadius 16`,
`Shadow 40`.

## modules

```
c/
  CMakeLists.txt
  cmake/Raven.cmake          FetchContent, pinned GIT_TAG
  ui/main.xml                chrome
  src/main.c                 init, XML load, actions, frame loop
  src/cli.c                  --render --shot --selftest --dump
  src/theme.c                applies theme.gen.h
  src/vk.c                   device objects shared by the stage
  src/stage.c                viewport callback, targets, checkerboard, blit
  src/graph.c                node list, resolve, clamp, pack
  src/effects.c              registry, descriptor, pipeline per pass
  src/params.c               slider model, formatting
  src/image.c                decode, upload, EXIF, colour tags
  src/preset.c               feed, apply, save
  src/timeline.c             playback clock, keyframes
  src/export_image.c         PNG, JPEG, WebP
  src/export_video.c         libavcodec mux/encode
  src/json.c                 parser
  src/actions.c              every Raction_bind
  src/theme.gen.h            generated from port/ui/tokens.json
  shaders/lib/common.glsl    transfer, hash, noise, blur, LUT, dither
  shaders/effects/<id>.glsl  one per pass
  shaders/effects/<id>.json  descriptor
  shaders/spv/*.spv          build output, embedded
```

## build

```powershell
cmake -S c -B c/build -G "Visual Studio 17 2022" -A x64
cmake --build c/build --config Release
c/build/Release/effect-desktop.exe
```

Raven builds with MSVC 2022 and downloads its own Vulkan headers; verified
locally, 49 MB source, `raven.lib` static. Shaders go GLSL → SPIR-V with
`glslangValidator` at configure time and are embedded as byte arrays, so the
binary carries every program and the runtime needs no compiler.

## colour

Source is sRGB. Decode on upload to RGBA16F linear. Every pass works in linear
light. The last pass encodes to sRGB and the present path is sRGB, so the stage,
the preview and the export are the same pixels. Alpha stays straight throughout;
premultiply only at the OS composite.

## determinism

`uTime` is a parameter of the frame, not of the wall clock: preview passes
`timeline_time`, export passes `frame / fps`, `--render` passes `--time`. Noise
is `hash(v_uv * uSize + seed)`, never `hash(time)`. That is what makes a 4K
export match its 1080p preview and a parity run reproducible.

## the stage chain

```
image (RGBA16F)
  → node 1 → A      (ping)
  → node 2 → B      (pong)
  → …
  → last    → stage texture / export target
```

Passes of one effect render sequentially into the same target pair, so a
14-pass pixel sort and a 1-pass contrast cost the same memory. Targets are sized
to the stage pixel size (preview) or the export size, never shared between the
two.

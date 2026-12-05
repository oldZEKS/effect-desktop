# shader port contract

The effects are the effect.app effects. `port/shaders/` holds all 135 programs and
is the authority; the build derives its SPIR-V from them. A ported program is a
function of its source: same math, same uniforms, same output.

## what the port changes

Only the dialect and the plumbing.

```
port/shaders/<name>.glsl          #version 300 es, GIPS uniforms, annotations
        │
        │  tools/port-shaders.py    (mechanical, deterministic, no judgement)
        ▼
c/shaders/ported/<name>.glsl      #version 450, prelude, param block, bindings
c/shaders/ported/index.json       passes, uniform offsets, channels, params
```

The four rewrites, and nothing else:

1. `#version 300 es` → `#version 450`; `precision …` lines dropped.
2. `uniform … ;` declarations are removed from the body and appended to a
   generated param block. Offsets are recorded in `index.json`.
3. GIPS built-ins are supplied by the prelude instead of by the runtime:
   `iResolution`, `iSrcResolution`, `iWindowOffset`, `iWindowSize`, `iTime`,
   `iFrame`, `iMouse` (zeroed), `iDate` (fixed).
4. `iChannelN` samplers are declared with the binding their role needs.

`mediump` and `lowp` are gone: desktop GLSL has no precision qualifiers and
`float` is 32-bit. Nothing else changes. No constant is retuned, no loop is
unrolled by hand, no branch is removed, no function is renamed. `--check`
re-ports into a temp file and diffs: a ported body that differs from the
generator output fails the build.

## the prelude

```glsl
#version 450
layout(location = 0) in  vec2 v_uv;
layout(location = 0) out vec4 o_color;

layout(set = 0, binding = 0) uniform sampler2D iChannel0;   // source
// iChannel1..7 declared per role

layout(set = 0, binding = 8, std140) uniform ParamBlock {
    float v[1024];
} P;

layout(push_constant) uniform Ctx {
    uint  base;      // first float of this pass
    vec2  size;      // output size, px
    vec2  srcSize;   // full source size, px
    vec2  winOffset; // sub-rectangle origin, source px
    vec2  winSize;   // sub-rectangle size, source px
    float time;
    uint  frame;
} c;

#define iResolution   vec3(c.size, 1.0)
#define iSrcResolution c.srcSize
#define iWindowOffset  c.winOffset
#define iWindowSize    c.winSize
#define iTime          c.time
#define iFrame         float(c.frame)

// uniforms of this pass, generated:
#define amount  P.v[c.base + 0]
#define strength P.v[c.base + 1]
```

Macros rather than `uniform` declarations: the body keeps reading `amount` as the
source wrote it, and the build never has to parse GLSL to know where a value
lives.

## window semantics

GIPS renders effects over a *window* of the source, not always the whole image.
`iWindowOffset` and `iWindowSize` are that rectangle; sampling must map through
them, and anything that reads `iSrcResolution` expects full-image coordinates.
Getting this wrong produces the classic symptom: an effect that is correct at 1×
and drifts at export resolution, or a tiled multi-pass effect that seams.

## channels

`port/data/channels.json` assigns a role to every index:

| role | bound to |
|---|---|
| `source` | previous pass, or the image on pass 0 |
| `texture` | one of the 11 library files, chosen by a `ui=texture` parameter |
| `feedback` | the pass's own previous frame, cleared at frame 0 |
| `curve` | 256×1 RGBA LUT built from the pass's `ui=curve` parameters |
| `duplicate` | the same image as `source`, for kernels that sample it twice |

The `@feedback channel=N` annotation in the header names the feedback index
explicitly; honour it.

## parameters

Straight from the annotations, no inference:

```glsl
uniform float amount;   // label=spread, value=5.0, min=0.0, max=30.0, step=0.5
uniform int mode;       // ui=switcher, label=apply mode, options=[N:0|C:1|L:2]
uniform int d_texture;  // ui=texture, label=Texture, channel=2, default=paint-c
uniform float d_curve;  // ui=curve, label="RGB curve"
```

`ui=` selects the control, `label=` its text, `value=` the default, `min`/`max`/
`step` the range, `options=[...]` the segments, `channel=` the texture slot,
`desc=` the tooltip. A uniform with no annotation is not a slider; it is
plumbing (`iSrcResolution` and friends) and stays out of the panel.

Presets store values by key, so a key that resolves to a different range is a
broken preset, not a cosmetic bug. The ranges in `port/data/params/<effect>.json`
are copied from the annotations verbatim, and the C side asserts that every key a
preset writes exists and is in range.

## correctness gates

A program is done when all of these hold:

1. it compiles to SPIR-V with no errors and no warnings
2. `port-shaders.py --check` reports it byte-identical to the generator output
3. it renders a frame that differs from pass-through by more than 2/255 mean
4. its parameters move the picture monotonically across five settings
5. it matches the oracle within mean ≤ 1/255 and p99 ≤ 2/255, at 1× and at 4×
6. it is deterministic: two runs at the same `time` produce the same bytes

No effect is accepted with a placeholder body, a hardcoded colour, or a
"simplified" loop. If a program does not compile, the prelude is wrong.

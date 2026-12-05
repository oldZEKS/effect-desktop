# effect program contract

Every effect in the port is authored here. `reference/` is a visual oracle on
one machine: gitignored, absent from a clone, never opened by the build, never
copied from. Parity is judged on rendered output only.

## files

```
c/shaders/effects/<id>.glsl        one fragment program per pass
c/shaders/effects/<id>.json        descriptor: category, passes, params, channels
c/shaders/lib/common.glsl          shared functions, #include'd
```

An effect with several passes (blur chains, halation, pixel sort) lists them in
order. Each pass reads the previous one through `uSource` and writes the bound
target. The host owns the vertex stage: one fullscreen triangle, no effect
declares its own.

## program skeleton

```glsl
#version 450
#include "common.glsl"

layout(location = 0) in  vec2 v_uv;
layout(location = 0) out vec4 o_color;

layout(set = 0, binding = 0) uniform sampler2D uSource;
layout(set = 0, binding = 1) uniform sampler2D uChannel0;   // only if declared

layout(set = 0, binding = 2, std140) uniform ParamBlock {
    float v[1024];                       // the whole chain, all passes
} P;

layout(push_constant) uniform Ctx {
    uint  base;      // first float of this pass in P.v
    vec2  size;      // framebuffer size, px
    float time;      // seconds, frame-deterministic
} c;

void main() {
    vec4 src = texture(uSource, v_uv);
    float amount = P.v[c.base + 0];
    o_color = vec4(mix(src.rgb, mono(src.rgb), amount), src.a);
}
```

Rules that keep parity and portability:

- Fragment only. `v_uv` covers the full target, `(0,0)` top-left.
- Parameters are packed by the host in descriptor order, four bytes each,
  starting at `c.base`; `uSize` and `uTime` are always available.
- Storage is linear light, RGBA16F, straight alpha. Encode to sRGB once, at the
  end of the chain.
- Nothing depends on the window: an effect is a function of `v_uv`, `c.size`,
  `c.time`, the parameters and the samples. Same frame at 1080p and 4K, same
  structure.
- Noise is `hash(v_uv * size + seed)`, never `hash(time)`. Animated effects take
  `time` and use it as a phase only.
- No `#version 300 es`, no `precision` lines, no vendor macro names.

## descriptor

```json
{
  "id": "duotone",
  "name": "Duotone",
  "category": "Color",
  "passes": ["duotone.glsl"],
  "channels": [],
  "params": [
    {"key": "amount",    "label": "Amount",    "kind": "range", "min": 0, "max": 1,   "step": 0.01, "default": 1},
    {"key": "shadow",    "label": "Shadow",    "kind": "color", "default": "#1b1f3b"},
    {"key": "highlight", "label": "Highlight", "kind": "color", "default": "#f2e9d8"},
    {"key": "pivot",     "label": "Pivot",     "kind": "range", "min": 0, "max": 1,   "step": 0.01, "default": 0.5}
  ]
}
```

`kind` is one of `range`, `int`, `bool`, `color`, `curve`, `point`, `angle`,
`choice`. `curve` and `point` are editor geometry: they arrive as `meta` in the
preset, are flattened to floats by the host, and never reach the GPU unchanged.

`key` and the range are data from `port/data/params/<id>.json`, captured from
the running UI: 134 presets store values by key, so the keys and their ranges
are a file-format obligation. The body behind them is ours.

## presets

```json
{"id": "noise", "isOn": true,
 "values": {"strength": 1.7, "grainSize": 1.02, "chroma": 0.11},
 "meta": {}}
```

The resolver maps `id` to a descriptor, each key to a param, clamps to range,
fills defaults for absent keys, and errors on an unknown key. `isOn: false`
keeps the node in the stack and skips it in the chain.

## acceptance per effect

Two classes, because not every effect can be pixel-identical to an independent
implementation.

**Class A, deterministic** — curves, levels, exposure, contrast, colour matrix,
LUT, film curves, blur, halftone, dither with a fixed matrix, vignette,
perspective, transforms:

- mean absolute error ≤ 1.0/255, p99 ≤ 6/255 against the oracle at 1024²
- identical structure at 4× the resolution

**Class B, stochastic or animated** — grain, noise, scatter, glitch, VHS, pixel
sort, anything with a hash or a clock:

- SSIM ≥ 0.97 and histogram intersection ≥ 0.98 against the oracle
- monotonic response across five parameter settings on the chart input
- stable across two runs with the same `time`

An effect is done when it compiles, its descriptors load, both its class tests
pass at 1× and 4×, and `tools/check-clean.ps1` finds no reference to
`reference/`.

## batches

Order is dependency order: primitives first, then blur (needed by bloom,
halation, depth of field), then the rest. The ids per batch are in
[`../PORT.md`](../PORT.md#effect-batches).

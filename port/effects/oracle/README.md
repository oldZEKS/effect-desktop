# Effect oracle

`oracle/<id>.png` is the app's own render of each effect, exported through the
app's exporter at source resolution (1024×1024) from `port/input/chart.png`.
`oracle/<id>.json` records the parameter state that produced it.

The C port must reproduce these at **mean ≤ 1/255, p99 ≤ 2/255** on the same
input. This is the effects gate (T29); nothing here is hand-drawn.

## How each render was made

1. Load `port/input/chart.png` through the real file input.
2. Click the effect card (`[data-effect-id=<id>]`), skip the save-preset prompt.
3. Export with `#export-button`, capture the blob the exporter emits at source
   size, and decode it back in the page.
4. Compare against the input; if the effect is a no-op at its defaults, move one
   real slider to 60% of its range and export again.

Every JSON says which slider moved (`adjusted`) or that the effect is identity
at its defaults (`identity: true`).

## Coverage

77 cards, 76 rendered.

| case | ids | why |
|---|---|---|
| identity | `curves`, `hue-curves` | the default curve is a straight line; the render proves LUT binding and identity |
| identity | `text` | no text layer exists, so the effect has nothing to draw |
| identity | `frame-drop` | frame-driven; at frame 0 it holds the source |
| identity | `blur-sharpen` | radius 0 at defaults; moving *ringing* does not add blur |
| missing | `blob-tracker` | render exceeded the 60 s evaluate budget; retry with `--only blob-tracker` |

The 15 archived effects have no card and cannot be rendered through the UI.
Their shaders are in `port/shaders/` and are covered by the direct shader
runner, not this set.

## Regenerating

```
node mirror/oracle-effects.js              all 77
node mirror/oracle-effects.js --only bloom,scatter
node mirror/oracle-effects.js --list       card ids vs manifest
```

Requires `mirror/serve.js` on 127.0.0.1:8123. The server also serves
`/chart.png` from `port/input/` so the page can diff against the source.

## Verifying a port build

```
node mirror/png.js            # decode + diff helper used by the gates
```

`diff(a, b)` returns `{ mean, p99, max }` in 0–255 channel units, which is the
same language PORT.md uses. A build passes an effect when
`mean <= 1 && p99 <= 2`.

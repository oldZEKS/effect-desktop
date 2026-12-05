# Textures

Every texture the 135 shader passes bind, in the exact bytes the app loads.
`index.json` is the authority: name, file, byte length, sha256, pixel size.

```
library/      11 files, 8.4 MB   files fetched from /effects/<name>
film-grain/   18 files, 32.4 MB  the Film Grain "Type" stocks
uploads/      —                  hashed user textures kept from the crawl
<hashed>.jpg  11 files, 22.4 MB  the crawl's originals, still referenced by presets
index.json
```

## How the library names were resolved

The shader annotations name a texture and the app fetches `/effects/<name>`.
Five of those files were missing from the mirror, so the app was rendering a
404 fallback and the effect oracle would have baked the fallback in. They are
now in `public/effects/` (the app's own asset root) and copied here:

| name | size | bound by |
|---|---|---|
| `atmosphere.jpg` | 1920×1290 | `texture-displacement-1` slot 2 |
| `blur-texture.jpg` | 3840×2613 | `texture-blur` slot 2, `scatter` sprite default |
| `folder-icon-macos.png` | 1023×682 | `scatter` slot 2 (PNG with alpha) |
| `paint-chips-texture.jpg` | 2560×2560 | `layer-mix` slot 2 |
| `paint-chips-texture-tile.jpg` | 1024×1024 | `layer-mix-curve` slot 2 |
| `black-paper-texture.jpg` | 2782×3840 | `paper-scan` slot 5, `ink-bleed` paper |
| `white-paper-texture.jpg` | 2782×3840 | `paper-scan` slot 6 |
| `imperfections-scratches.jpg` | 2048×2048 | `reeded-glass` slot 5 |
| `emboss-atlas.png` | 864×864 | `bevel-4` slot 5 |
| `riso-pattern.webp` | 1920×1920 | `risograph` slot 2 |
| `color-bleed-map.png` | 1920×1920 | `ink-bleed` slot 5 |
| `placeholder.png` | 1×1 | `ink-bleed` custom-mask default |

The four placeholder roles in `port/data/channels.json` (`paper`, `paper2`,
`imperfections`, `unknown`) are gone; each pass now names its file. The
bindings were read off the running app with a resource-timing capture, not
guessed from the shader body.

## Film Grain stocks

`film-grain/` holds the 18 stocks behind the `Type` slider on Film Grain
(`Agfa APX 400` … `Rollei R3 200`). They are WebP, one per option value in the
annotation, and the port must bind them by the option index, not by slot.

## Uploads

`uploads/` and the 11 hashed `<id>-<hash>.<ext>` files came from the crawl.
Their original database ids are not recoverable offline, so they are kept
byte-for-byte and addressed by hash. Presets that reference them render
correctly; the 13 upload textures that were never crawled are listed in
`PORT.md` as known gaps.

## Regenerating

```
node mirror/build-textures.js
```

It rewrites the channel roles, copies from `public/effects/`, and rebuilds
`index.json`. Missing files are a hard error, not a skip.

# Fonts

Two faces, converted from the woff2 the browser build loads to TTF for Raven.
Same outlines, same metrics; the conversion only unwraps the WOFF2 container.

```
Baikal.ttf      925,428 bytes   upem 2048   display face
CommitMono.ttf  280,548 bytes   upem 1000   numeric / code face
```

Both contain `A`, `a`, `0`, so the glyph check passes: the port never falls back
to a system face for UI text.

## Baikal

| field | value |
|---|---|
| family | `Baikal VAR` |
| version | 3.000 |
| designer | Ian Party |
| foundry | newglyph, `www.newglyph.com` |
| copyright | © newglyph 2023 |
| trademark | "Baikal is a trademark of newglyph" |
| licence | none embedded in the font |

The font carries no licence record. newglyph is a commercial foundry and Baikal
is sold through it, so the file is redistributed here on the same footing the
app itself ships it: as an application asset, not as a font release. Keep it
inside `assets/fonts/` and do not publish it as a standalone download.

## Commit Mono

| field | value |
|---|---|
| family | `CommitMonoV143` |
| version | 1.143 |
| designer | Eigil Nikolajsen |
| source | `github.com/eigilnikolajsen/commit-mono` |
| copyright | Copyright 2023 Commit Mono authors |
| licence | SIL Open Font License 1.1 |

OFL 1.1, embedded in name ID 13. Redistribution and embedding are permitted; the
reserved font name rule applies if the outlines are modified, so ship the TTF
unmodified. Full text: `https://scripts.sil.org/OFL`.

## Using them

Raven takes a file path, not a CSS family. The theme stack is:

```
Baikal.ttf        all UI text, weight from the variable axis
CommitMono.ttf    numeric fields, parameter values, timeline readouts
```

Both are the originals with the WOFF2 container removed — the tables and
outlines are unchanged. Baikal keeps its variable axis with the default at
Regular, Commit Mono is the Extra Light instance; that default is what Raven
renders. If a later state needs another weight, instance from
`public/fonts/*.woff2` rather than synthesising bold.

## Regenerating

```
python tools/fonts.py
```

Reads `public/fonts/Baikal.woff2` and `CommitMono.woff2`, writes the two TTFs
here, and prints the glyph check.

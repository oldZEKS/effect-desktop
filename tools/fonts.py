"""Unwrap the browser build's woff2 fonts into TTF for Raven.

WOFF2 is a compressed container around the same sfnt tables. Dropping the
`flavor` and saving produces a TTF that FreeType/Raven opens directly, with the
outlines untouched.

    python tools/fonts.py

Writes assets/fonts/Baikal.ttf and assets/fonts/CommitMono.ttf and checks that
the UI's working set is present.
"""

import pathlib
import sys

from fontTools.ttLib import TTFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "public" / "fonts"
DST = ROOT / "assets" / "fonts"

FONTS = ["Baikal", "CommitMono"]
# every glyph the chrome draws that a fallback would visibly change
CHECK = "Aa0.,%+-:/()"


def convert(name: str) -> None:
    src = SRC / f"{name}.woff2"
    dst = DST / f"{name}.ttf"
    if not src.exists():
        sys.exit(f"missing {src}")

    font = TTFont(str(src))
    upem = font["head"].unitsPerEm
    cmap = font.getBestCmap()
    missing = [c for c in CHECK if ord(c) not in cmap]
    if missing:
        sys.exit(f"{name}: missing glyphs {''.join(missing)}")

    font.flavor = None
    font.save(str(dst))

    axes = font["fvar"].axes if "fvar" in font else []
    kind = "variable" if axes else "static"
    axis_txt = " ".join(f"{a.axisTag}={a.defaultValue}" for a in axes)
    print(
        f"{name:12} {dst.stat().st_size:>9,} bytes  upem {upem}  {kind} {axis_txt}"
    )


def main() -> None:
    DST.mkdir(parents=True, exist_ok=True)
    for name in FONTS:
        convert(name)
    print(f"glyph check ok: {CHECK}")


if __name__ == "__main__":
    main()

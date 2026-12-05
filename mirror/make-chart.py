#!/usr/bin/env python3
"""
Synthetic test input for the port oracle (A05).

Deterministic, license-free, and harder than a photo: a colour chart for hue and
saturation, luma and chroma ramps for transfer curves, a zone plate for
aliasing and blur kernels, a fractal for perceptual checks, a fine checker for
sampler filtering, and a smooth gradient for banding.

No dependencies. Writes PNG directly (zlib + struct) so the file is reproducible
byte for byte on any machine.

    python mirror/make-chart.py
    -> port/input/chart.png     1024x1024  the oracle input
    -> port/input/portrait.png   768x1152  fit/zoom state
    -> port/input/chart.json    region map
"""
import json
import math
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "port", "input")


def png(path, w, h, rgb):
    """rgb: bytearray of w*h*3"""
    raw = bytearray()
    stride = w * 3
    for y in range(h):
        raw.append(0)
        raw += rgb[y * stride:(y + 1) * stride]

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    hdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    body = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", hdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(body)
    return len(body)


# 24-patch reference set, sRGB 0-255. Classic chart order: dark skin first,
# white last, primaries in the bottom row.
PATCHES = [
    (115, 82, 68), (194, 150, 130), (98, 122, 157), (87, 108, 67),
    (133, 128, 177), (103, 189, 170), (214, 126, 44), (80, 91, 166),
    (193, 90, 99), (94, 60, 108), (157, 188, 64), (224, 163, 46),
    (56, 61, 150), (70, 148, 73), (175, 54, 60), (231, 199, 31),
    (187, 86, 149), (8, 133, 161), (243, 243, 242), (200, 200, 200),
    (160, 160, 160), (122, 122, 121), (85, 85, 85), (52, 52, 52),
]


def clamp8(v):
    return 0 if v < 0 else 255 if v > 255 else int(v + 0.5)


def srgb_from_linear(x):
    x = 0.0 if x < 0 else 1.0 if x > 1 else x
    return 12.92 * x if x <= 0.0031308 else 1.055 * (x ** (1 / 2.4)) - 0.055


def build(w, h, portrait=False):
    px = bytearray(w * h * 3)

    def put(x, y, r, g, b):
        if 0 <= x < w and 0 <= y < h:
            i = (y * w + x) * 3
            px[i] = clamp8(r)
            px[i + 1] = clamp8(g)
            px[i + 2] = clamp8(b)

    # ---- colour chart: 6x4 patches, top-left half ----
    cw, ch = w // 2, h // 2
    cols, rows = 6, 4
    for row in range(rows):
        for col in range(cols):
            r, g, b = PATCHES[row * cols + col]
            x0 = int(col * cw / cols) + 2
            x1 = int((col + 1) * cw / cols) - 2
            y0 = int(row * ch / rows) + 2
            y1 = int((row + 1) * ch / rows) - 2
            for y in range(y0, y1):
                for x in range(x0, x1):
                    put(x, y, r, g, b)

    # ---- ramps: top-right half ----
    # luma ramp over the first 40% of the band, then a 16-step staircase
    band_h = int(h * 0.2)
    for y in range(band_h):
        for x in range(cw, w):
            t = (x - cw) / max(1, (w - cw - 1))
            v = 255.0 * (t if t < 0.7 else (math.floor(t * 16) / 15.0))
            put(x, y, v, v, v)
    # chroma ramps: one channel swept 0..255 over a constant 128 grey
    for k in range(3):
        y0 = band_h + k * int(h * 0.1)
        y1 = band_h + (k + 1) * int(h * 0.1)
        for y in range(y0, y1):
            for x in range(cw, w):
                t = (x - cw) / max(1, (w - cw - 1))
                v = 255.0 * t
                if k == 0:
                    put(x, y, v, 128, 128)
                elif k == 1:
                    put(x, y, 128, v, 128)
                else:
                    put(x, y, 128, 128, v)

    # ---- zone plate: right, below the ramps ----
    zy0 = int(h * 0.5)
    zy1 = int(h * 0.75)
    cx = (cw + w) / 2.0
    cy = (zy0 + zy1) / 2.0
    rings = 26.0  # ring count at the edge, frequency rising with radius
    rmax = min(cw, zy1 - zy0) / 2.0
    for y in range(zy0, zy1):
        for x in range(cw, w):
            dx, dy = x - cx, y - cy
            r2 = (dx * dx + dy * dy) / (rmax * rmax)
            v = 0.5 + 0.5 * math.cos(math.pi * rings * r2)
            put(x, y, 255 * v, 255 * v, 255 * v)

    # ---- gradient + checker: right, bottom quarter ----
    gy0 = int(h * 0.75)
    for y in range(gy0, h):
        for x in range(cw, w):
            u = (x - cw) / max(1, (w - cw - 1))
            v = (y - gy0) / max(1, (h - gy0 - 1))
            r = 255 * srgb_from_linear(u)
            g = 255 * srgb_from_linear(v)
            b = 255 * srgb_from_linear((u + v) * 0.5)
            put(x, y, r, g, b)
    # 1px checkerboard block, tests filtering and mip selection
    cb = 96
    for y in range(h - cb, h):
        for x in range(w - cb, w):
            c = 255 if ((x + y) & 1) else 0
            put(x, y, c, c, c)
    # 8px checker block next to it, same test at a lower frequency
    cb2 = 96
    for y in range(h - cb2, h):
        for x in range(w - cb2 * 2, w - cb2):
            c = 255 if (((x // 8) + (y // 8)) & 1) else 0
            put(x, y, c, c, c)

    # ---- fractal: bottom-left half ----
    fy0 = int(h * 0.5)
    fw = cw
    fh = h - fy0
    # view of the Mandelbrot set with the boundary in frame
    x0, x1 = -2.05, 0.65
    y0, y1 = -1.35, 1.35
    for y in range(fy0, h):
        for x in range(0, cw):
            cr = x0 + (x1 - x0) * (x / max(1, fw - 1))
            ci = y0 + (y1 - y0) * ((y - fy0) / max(1, fh - 1))
            zr = zi = 0.0
            it = 0
            while it < 160 and zr * zr + zi * zi < 4.0:
                zr, zi = zr * zr - zi * zi + cr, 2.0 * zr * zi + ci
                it += 1
            if it == 160:
                put(x, y, 6, 6, 10)
            else:
                # smooth iteration count, then a cyclic palette
                m = zr * zr + zi * zi
                nu = it + 1.0 - math.log(math.log(max(m, 1.0001)) / math.log(2.0)) / math.log(2.0)
                t = nu / 40.0
                put(x, y,
                    255 * (0.5 + 0.5 * math.cos(6.283 * (t + 0.00))),
                    255 * (0.5 + 0.5 * math.cos(6.283 * (t + 0.33))),
                    255 * (0.5 + 0.5 * math.cos(6.283 * (t + 0.67))))
    return px


def build_portrait(w, h):
    """Same content, tall frame, for fit/zoom states."""
    px = bytearray(w * h * 3)

    def put(x, y, r, g, b):
        if 0 <= x < w and 0 <= y < h:
            i = (y * w + x) * 3
            px[i] = clamp8(r)
            px[i + 1] = clamp8(g)
            px[i + 2] = clamp8(b)

    # patches 3x8, ramps below, fractal band at the bottom
    cols, rows = 3, 8
    cw, ch = w, int(h * 0.55)
    for row in range(rows):
        for col in range(cols):
            r, g, b = PATCHES[(row * cols + col) % len(PATCHES)]
            x0 = int(col * cw / cols) + 2
            x1 = int((col + 1) * cw / cols) - 2
            y0 = int(row * ch / rows) + 2
            y1 = int((row + 1) * ch / rows) - 2
            for y in range(y0, y1):
                for x in range(x0, x1):
                    put(x, y, r, g, b)
    # vertical luma ramp
    for y in range(ch, int(h * 0.7)):
        t = (y - ch) / max(1, int(h * 0.7) - ch - 1)
        for x in range(w):
            put(x, y, 255 * t, 255 * t, 255 * t)
    # fractal strip
    for y in range(int(h * 0.7), h):
        for x in range(w):
            cr = -2.05 + 2.7 * (x / max(1, w - 1))
            ci = -1.35 + 2.7 * ((y - int(h * 0.7)) / max(1, h - int(h * 0.7) - 1))
            zr = zi = 0.0
            it = 0
            while it < 120 and zr * zr + zi * zi < 4.0:
                zr, zi = zr * zr - zi * zi + cr, 2.0 * zr * zi + ci
                it += 1
            v = 255 * (it / 120.0)
            put(x, y, v, v * 0.6, 255 - v)
    return px


def main():
    os.makedirs(OUT, exist_ok=True)
    w = h = 1024
    n = png(os.path.join(OUT, "chart.png"), w, h, build(w, h))
    print("chart.png    %dx%d  %d bytes" % (w, h, n))
    pw, ph = 768, 1152
    n = png(os.path.join(OUT, "portrait.png"), pw, ph, build_portrait(pw, ph))
    print("portrait.png %dx%d  %d bytes" % (pw, ph, n))
    meta = {
        "chart": {"file": "chart.png", "w": w, "h": h, "purpose": "oracle input for every effect"},
        "portrait": {"file": "portrait.png", "w": pw, "h": ph, "purpose": "fit and zoom states"},
        "regions": {
            "colour-chart": [0, 0, 512, 512],
            "luma-ramp": [512, 0, 1024, 205],
            "chroma-ramps": [512, 205, 1024, 512],
            "zone-plate": [512, 512, 1024, 768],
            "gradient-checker": [512, 768, 1024, 1024],
            "fractal": [0, 512, 512, 1024],
        },
        "why": "deterministic, license-free, harder than a photo: hue+saturation, "
               "transfer curves, aliasing, blur kernels, sampler filtering, banding",
    }
    with open(os.path.join(OUT, "chart.json"), "w") as f:
        json.dump(meta, f, indent=1)
        f.write("\n")
    print("chart.json")


if __name__ == "__main__":
    main()

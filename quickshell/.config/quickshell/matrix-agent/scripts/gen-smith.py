#!/usr/bin/env python3
"""Build matrix-agent's braille bust (smith.json) from a reference photo.

The photo is yours and stays out of the repo; only the generated braille
frames are committed. The silhouette, mouth and lens coordinates below are
tuned to one frontal reference (576x462, head-and-shoulders, dark backdrop),
so a different photo needs them re-measured.

  * base   — the bust: dithered braille (2x4 dots per cell), 80 columns
  * mouth  — 3 jaw positions (closed / half / open), made by opening the jaw
             in the photo, then re-dithering; only the jaw's cells are kept
  * glint  — a light streak sweeping across both lenses, 8 steps
  * body   — which cells belong to him (rain only falls outside them)

Usage: python3 gen-smith.py [photo] [out.json]
       default photo ~/Downloads/agent-smith.jpeg, out = ../smith.json
"""
import json
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/Downloads/agent-smith.jpeg")
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "..", "smith.json")
COLS = 80

base = Image.open(SRC).convert("L")
W, H = base.size
if (W, H) != (576, 462):
    sys.exit(f"coordinates are tuned to a 576x462 reference, got {W}x{H}")

# ── geometry of the reference (pixels) ─────────────────────────────────────
SILHOUETTE = [(0.40, 0.12), (0.47, 0.065), (0.56, 0.065), (0.64, 0.12), (0.68, 0.25), (0.715, 0.42),
              (0.69, 0.55), (0.63, 0.68), (0.63, 0.74), (0.80, 0.79), (0.92, 0.87), (0.96, 1.0),
              (0.09, 1.0), (0.11, 0.87), (0.23, 0.79), (0.39, 0.73), (0.39, 0.66), (0.355, 0.55),
              (0.33, 0.42), (0.355, 0.25)]
CROP = (int(0.08 * W), int(0.04 * H), int(0.97 * W), H)
MOUTH_Y, JAW_END_Y = 258, 334     # mouth line; the jaw drop fades out by here
JAW_X = (250, 362)                # the jaw moves between these columns
LIPS_X = (278, 338)               # mouth corners: the dark opening stays inside
LENSES = [(240, 164, 296, 195), (320, 164, 375, 196)]

mask = Image.new("L", (W, H), 0)
ImageDraw.Draw(mask).polygon([(x * W, y * H) for x, y in SILHOUETTE], fill=255)
mask = mask.filter(ImageFilter.GaussianBlur(4))

# one contrast curve for every frame (from the base), so frames only differ
# where the photo was edited
hist = base.histogram()
total = sum(hist)
lo = next(i for i in range(256) if sum(hist[:i + 1]) > 0.005 * total)
hi = next(i for i in range(255, -1, -1) if sum(hist[i:]) > 0.005 * total)
LUT = [max(0, min(255, (v - lo) * 255 // (hi - lo))) for v in range(256)]

BITS = [(0, 0, 0x01), (0, 1, 0x02), (0, 2, 0x04), (1, 0, 0x08), (1, 1, 0x10), (1, 2, 0x20), (0, 3, 0x40), (1, 3, 0x80)]


def prepare(im):
    im = im.point(LUT).filter(ImageFilter.UnsharpMask(2, 150, 1))
    black = Image.new("L", im.size, 0)
    return Image.composite(im, black, mask).crop(CROP)


def braille(im):
    """dithered braille rows (Floyd-Steinberg: the best likeness)"""
    pw = COLS * 2
    ph = int(pw * im.height / im.width) // 4 * 4
    dots = im.resize((pw, ph), Image.LANCZOS).point(lambda v: int(255 * (v / 255) ** 0.8)).convert("1")
    p = dots.load()
    rows = []
    for cy in range(ph // 4):
        row = ""
        for cx in range(COLS):
            b = sum(bit for dx, dy, bit in BITS if p[cx * 2 + dx, cy * 4 + dy])
            row += chr(0x2800 + b) if b else " "
        rows.append(row)
    return rows


def cells_of(box, rows_n):
    """cell rectangle (c0, r0, c1, r1) covering a source-pixel box"""
    sx = (CROP[2] - CROP[0]) / COLS
    sy = (CROP[3] - CROP[1]) / rows_n
    x0, y0, x1, y1 = box
    return (max(0, int((x0 - CROP[0]) / sx)), max(0, int((y0 - CROP[1]) / sy)),
            min(COLS, int(math.ceil((x1 - CROP[0]) / sx))), min(rows_n, int(math.ceil((y1 - CROP[1]) / sy))))


def splice(base_rows, variant_rows, cells):
    """the variant's cells inside `cells`, base everywhere else; returns {row: text}"""
    c0, r0, c1, r1 = cells
    out = {}
    for r in range(r0, r1):
        out[r] = base_rows[r][:c0] + variant_rows[r][c0:c1] + base_rows[r][c1:]
    return out


def open_jaw(k):
    im = base.copy()
    if k == 0:
        return im
    src, dst = base.load(), im.load()
    jl, jr = JAW_X
    ml, mr = LIPS_X
    for x in range(jl, jr):
        d = k * math.sin(math.pi * (x - jl) / (jr - jl)) ** 1.5
        lips = math.sin(math.pi * (x - ml) / (mr - ml)) if ml <= x <= mr else 0.0
        gap = k * 0.8 * max(0.0, lips) ** 0.7
        for y in range(MOUTH_Y, JAW_END_Y):
            if y < MOUTH_Y + gap:
                dst[x, y] = 18          # inside the mouth
                continue
            sy = y - d * (JAW_END_Y - y) / (JAW_END_Y - MOUTH_Y)
            y0 = int(sy)
            f = sy - y0
            dst[x, y] = int(src[x, y0] * (1 - f) + src[x, min(H - 1, y0 + 1)] * f)
    return im


def glint(t):
    """a bright diagonal streak at position t (0..1) across both lenses"""
    im = base.copy()
    left = LENSES[0][0] - 30
    right = LENSES[1][2] + 30
    x = left + (right - left) * t
    streak = Image.new("L", (W, H), 0)
    ImageDraw.Draw(streak).polygon([(x, 150), (x + 9, 150), (x - 13, 210), (x - 22, 210)], fill=255)
    lens = Image.new("L", (W, H), 0)
    for box in LENSES:
        ImageDraw.Draw(lens).rectangle(box, fill=255)
    im.paste(235, mask=ImageChops.multiply(streak, lens).filter(ImageFilter.GaussianBlur(1.5)))
    return im


base_rows = braille(prepare(base))
ROWS = len(base_rows)

jaw_cells = cells_of((JAW_X[0], MOUTH_Y - 4, JAW_X[1], JAW_END_Y), ROWS)
mouth = [splice(base_rows, braille(prepare(open_jaw(k))), jaw_cells) for k in (0, 4, 8)]

lens_box = (LENSES[0][0], LENSES[0][1], LENSES[1][2], LENSES[1][3])
lens_cells = cells_of(lens_box, ROWS)
glints = [splice(base_rows, braille(prepare(glint(i / 7))), lens_cells) for i in range(8)]

# body: his cells plus a one-cell margin, so the rain never touches his face
m = mask.crop(CROP).resize((COLS, ROWS), Image.BOX).filter(ImageFilter.MaxFilter(3)).load()
body = ["".join("1" if m[c, r] > 40 else "0" for c in range(COLS)) for r in range(ROWS)]

out = {
    "cols": COLS, "rows": ROWS,
    "base": base_rows,
    "body": body,
    # frames only carry the rows they change: {"row": text}
    "mouth": [{str(r): t for r, t in f.items()} for f in mouth],
    "glint": [{str(r): t for r, t in f.items()} for f in glints],
}
with open(OUT, "w") as f:
    json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
print(f"wrote {os.path.normpath(OUT)}: {COLS}x{ROWS}, mouth rows {jaw_cells[1]}-{jaw_cells[3] - 1}, "
      f"lens rows {lens_cells[1]}-{lens_cells[3] - 1}")

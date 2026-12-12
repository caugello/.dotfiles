#!/usr/bin/env python3
"""macdora-crt.png — a hand-crafted wallpaper for the ZeroTwoCool setup.

The joke, kept quiet: Zero Two lived inside a machine's memory, and the
one thing every system remembers is its logs. So this wallpaper is a
terminal session that tells the truth about THIS machine's owner:

  - builds Rust, runs a homelab on OpenShift, ships Go
  - plans meals (macmac) and patches other agents (patchworks)
  - has been at it since 1995 (seed) -- long before it was cool
  - drinks green tea

Deep space black, phosphor green, subtle scanlines, vignette. Deterministic:
re-running produces the identical image. Edit `lines` to keep it current.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 2560, 1440
OUT = "/home/caugello/.config/hypr/wallpapers/macdora-crt.png"

# -- palette ---------------------------------------------------------------
BG_TOP = (6, 10, 7)
BG_BOT = (3, 6, 4)
GREEN = (0, 255, 65)
GREEN_DIM = (0, 160, 45)
GREEN_FAINT = (0, 90, 35)
GREEN_GLOW = (120, 255, 160)

random.seed(1995)  # the year of the first input device. obviously.

img = Image.new("RGB", (W, H))
px = img.load()

# -- 1. vertical gradient background with a faint phosphor bloom upper-left -
for y in range(H):
    t = y / H
    r = int(BG_TOP[0] + (BG_BOT[0] - BG_TOP[0]) * t)
    g = int(BG_TOP[1] + (BG_BOT[1] - BG_TOP[1]) * t)
    b = int(BG_TOP[2] + (BG_BOT[2] - BG_TOP[2]) * t)
    for x in range(W):
        px[x, y] = (r, g, b)

bloom = Image.new("RGB", (W, H), (0, 0, 0))
bd = ImageDraw.Draw(bloom)
bd.ellipse((-W // 3, -H // 2, W // 2, H // 2), fill=(0, 26, 12))
bloom = bloom.filter(ImageFilter.GaussianBlur(300))
img = Image.blend(img, Image.blend(img, bloom, 0.55), 0.6)

draw = ImageDraw.Draw(img)

# -- 2. the terminal session: a believable late-night work log -------------
FONT = "/usr/share/fonts/google-noto-vf/NotoSansMono[wght].ttf"
if not os.path.exists(FONT):
    FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
mono = ImageFont.truetype(FONT, 22)
small = ImageFont.truetype(FONT, 19)

lines = [
    ("$ ssh homelab --via openshift", GREEN_GLOW),
    ("connected. last login: tue dec 9 02:47:13 2025", GREEN_DIM),
    ("$ cd ~/Dev && git status", GREEN_GLOW),
    ("   on branch main -- your branch main", GREEN),
    ("$ cargo build --release", GREEN_GLOW),
    ("   compiling loggia v0.3.1 ... 42s", GREEN),
    ("$ git commit -m 'fix: the daemon finally sleeps properly'", GREEN_GLOW),
    ("   3 files changed, 12 insertions(+), 208 deletions(-)", GREEN),
    ("$ argocd app diff homelab", GREEN_GLOW),
    ("   sync OK. the cluster is calm.", GREEN),
    ("$ brew tea --green --no-sugar", GREEN),
    ("$ fortune", GREEN_GLOW),
    ("   'the best time to plant a tree was 20 years ago.", GREEN),
    ("    the second best time is now.'", GREEN),
    ("$ whoami", GREEN_GLOW),
    ("   zero", GREEN),
    ("$ _", GREEN_GLOW),
]

x0, y0 = 180, 190
lh = 40
for i, (text, color) in enumerate(lines):
    draw.text((x0, y0 + i * lh), text, font=small, fill=color)

# -- 3. wireframe globe, drawn as longitude/latitude rings -----------------
cx, cy, R = W - 620, H // 2 + 80, 330


def ellipse_ring(rx, ry, color, width=2):
    draw.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], outline=color, width=width)


for k in range(-3, 4):
    rx = int(R * math.cos(math.pi * k / 8))
    ellipse_ring(max(rx, 6), R, GREEN_FAINT, 1)
for k in range(-2, 3):
    draw.ellipse(
        [cx - R, cy + k * 80 - 4, cx + R, cy + k * 80 + 4],
        outline=GREEN_FAINT,
        width=1,
    )
ellipse_ring(R, R, GREEN_DIM, 2)

# a single bright node on the globe -- "you are here"
draw.ellipse([cx + 120, cy - 60, cx + 132, cy - 48], fill=GREEN_GLOW)
draw.text((cx + 145, cy - 62), "home", font=small, fill=GREEN_DIM)

# -- 4. CRT scanlines (very subtle) ----------------------------------------
scan = Image.new("L", (W, H), 0)
sd = ImageDraw.Draw(scan)
for y in range(0, H, 4):
    sd.line([(0, y), (W, y)], fill=18)
img = Image.composite(Image.new("RGB", (W, H), (0, 0, 0)), img, scan)

# -- 5. vignette ------------------------------------------------------------
vig = Image.new("L", (W, H), 255)
vd = ImageDraw.Draw(vig)
vd.ellipse([-W // 4, -H // 4, W * 5 // 4, H * 5 // 4], fill=0)
vig = vig.filter(ImageFilter.GaussianBlur(260))
img = Image.composite(img, Image.new("RGB", (W, H), (0, 0, 0)), vig)

# -- 6. the signature, bottom right, like a signature on a print -----------
sig_font = ImageFont.truetype(FONT, 26)
draw = ImageDraw.Draw(img)
draw.text((W - 560, H - 70), "-- built by hand. 1995-2025", font=sig_font, fill=GREEN_FAINT)

img.save(OUT)
print(f"wrote {OUT} ({W}x{H})")
#!/usr/bin/env python3
"""Generate the desktop's living background: a seamless-looping matrix rain.

  * depth — three layers of rain: far (small, dim, softly blurred), mid, and
    near (big, bright, sparse). Leading glyphs glow (a cheap bloom pass), so
    behind blurred translucent windows the rain reads as soft light streaks.
  * mirrored half-width katakana, like the film's rain (and the bar's ク).
  * personal —
      - the mirrored ク from the bar emerges from the rain: drops brighten as
        they cross its shape and a faint glow breathes inside it
      - now and then a near drop spells one of *your* words top to bottom:
        $USER, the hostname and the project folders in ~/Dev (read at render
        time, so it follows the machine; the video stays a local file)
  * light to play — 1720x720 (upscaled 2x by mpvpaper), 10 fps, H.264.

Seamless loop: render SECONDS + FADE; keep rain[FADE..], and dissolve its last
FADE seconds into rain[0..FADE] — the last frame equals the first.

Usage: python3 gen-matrix-video.py [output.mp4]     (~2 min on a laptop)
       PREVIEW=still.png python3 gen-matrix-video.py   (3 s of rain -> one frame)
       STILL=1 python3 gen-matrix-video.py             (static wallpaper, full res:
           3440x1440 -> ~/.local/share/wallpapers/matrix-rain-still.png)

A static wallpaper is the cheap default: a moving one makes Hyprland redo the
blur behind every translucent window on every video frame.
"""
import getpass
import math
import os
import random
import socket
import subprocess
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageOps

STILL = os.environ.get("STILL")
S = 2.0 if STILL else 1.0      # the still renders at the screen's native 3440x1440
W, H = int(1720 * S), int(720 * S)
FPS = 10
SECONDS = 40
FADE = 4
RENDER = SECONDS + FADE
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/.local/share/wallpapers/matrix-rain-still.png" if STILL else "~/.local/share/wallpapers/matrix-rain-loop.mp4")
RAW = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "matrix-rain-raw.mp4")

random.seed(1999)  # the year the rain first fell

MONO = "/usr/share/fonts/google-noto-sans-mono-cjk-vf-fonts/NotoSansMonoCJK-VF.ttc"
SANS = "/usr/share/fonts/google-noto-sans-cjk-vf-fonts/NotoSansCJK-VF.ttc"

# palette = matrix-bar/Theme.qml
BG = (2, 8, 4)
TAIL = (0, 46, 14)
BODY = (0, 255, 65)
HEAD = (215, 255, 225)
LIGHT = (102, 255, 140)

KANA = [chr(c) for c in range(0xFF66, 0xFF9E)] + list("012345789:=*+-<>¦")

# ── personal words ──────────────────────────────────────────────────────────
words = {getpass.getuser(), socket.gethostname().split(".")[0]}
dev = os.path.expanduser("~/Dev")
if os.path.isdir(dev):
    words |= {d for d in os.listdir(dev) if not d.startswith(".") and os.path.isdir(os.path.join(dev, d))}
WORDS = sorted({w.upper() for w in words if 3 <= len(w) <= 14})
print("hidden words:", ", ".join(WORDS))


# ── fonts & glyph cache ─────────────────────────────────────────────────────
def mono(size):
    f = ImageFont.truetype(MONO, size, index=0)
    try:
        f.set_variation_by_name("Regular")
    except Exception:
        pass
    return f


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


LEVELS = 10  # 0 = faintest tail .. LEVELS-1 = head


def level_color(level, boost):
    t = level / (LEVELS - 1)
    c = mix(TAIL, BODY, min(1, t * 1.25)) if level < LEVELS - 1 else HEAD
    if boost:  # inside the logo: lift toward light green
        c = mix(c, LIGHT if level < LEVELS - 1 else HEAD, 0.7)
        c = tuple(min(255, int(v * 1.5 + 30)) for v in c)
    return c


class Layer:
    def __init__(self, size, col_w, speed, length, scale, density, blur, words):
        size, col_w = int(size * S), int(col_w * S)
        self.font = mono(size)
        self.size, self.col_w = size, col_w
        self.speed, self.length = (speed[0] * S, speed[1] * S), length
        self.scale, self.blur, self.words = scale, blur * S, words
        slots = W // col_w
        self.columns = [Column(self, i * col_w) for i in range(slots) if random.random() < density]
        self.cache = {}

    def glyph(self, ch, level, boost, mirror):
        key = (ch, level, boost, mirror)
        g = self.cache.get(key)
        if g is None:
            c = level_color(level, boost)
            c = tuple(int(v * self.scale) for v in c)
            g = Image.new("RGBA", (self.col_w, self.size + 4), (0, 0, 0, 0))
            ImageDraw.Draw(g).text((1, 0), ch, font=self.font, fill=c + (255,))
            if mirror:
                g = ImageOps.mirror(g)
            self.cache[key] = g
        return g


class Column:
    def __init__(self, layer, x):
        self.layer, self.x = layer, x
        self.reset(initial=True)

    def reset(self, initial=False):
        L = self.layer
        self.length = random.randint(*L.length)
        self.speed = random.uniform(*L.speed)
        self.y = random.uniform(-H, H) if initial else random.uniform(-H * 0.6, -L.size)
        self.word = None
        if L.words and WORDS and random.random() < 0.07:
            self.word = random.choice(WORDS)
            self.length = max(self.length, len(self.word) + random.randint(3, 7))
            self.speed = random.uniform(L.speed[0], (L.speed[0] + L.speed[1]) / 2)  # slower: readable
        self.chars = [random.choice(KANA) for _ in range(self.length)]

    def step(self):
        self.y += self.speed
        for _ in range(2):
            if random.random() < 0.35:
                self.chars[random.randrange(self.length)] = random.choice(KANA)
        if self.y - self.length * self.layer.size > H:
            self.reset()

    def cell(self, k):
        """char at trail index k (0 = head, lowest). words read top -> bottom."""
        if self.word and k < len(self.word):
            return self.word[len(self.word) - 1 - k], False
        return self.chars[k], True


layers = [
    Layer(size=13, col_w=15, speed=(1.4, 3.2), length=(10, 26), scale=0.42, density=0.55, blur=1.3, words=False),
    Layer(size=18, col_w=21, speed=(2.4, 5.0), length=(10, 24), scale=0.72, density=0.5, blur=0, words=False),
    Layer(size=26, col_w=30, speed=(4.0, 8.0), length=(7, 18), scale=1.00, density=0.22, blur=0, words=True),
]

# ── the logo: mirrored ク, centred, as a mask ───────────────────────────────
logo_font = ImageFont.truetype(SANS, int(H * 0.82), index=0)
try:
    logo_font.set_variation_by_name("Bold")
except Exception:
    pass
mask = Image.new("L", (W, H), 0)
md = ImageDraw.Draw(mask)
bbox = md.textbbox((0, 0), "ク", font=logo_font)
gw, gh = bbox[2] - bbox[0], bbox[3] - bbox[1]
md.text(((W - gw) / 2 - bbox[0], (H - gh) / 2 - bbox[1]), "ク", font=logo_font, fill=255)
mask = ImageOps.mirror(mask)
mask_px = mask.load()
logo_glow = mask.filter(ImageFilter.GaussianBlur(18 * S))

# vignette: darker edges for depth
vig = Image.new("L", (W, H), 0)
vd = ImageDraw.Draw(vig)
for i in range(40):
    t = i / 39
    vd.rectangle([int(W * 0.5 * t * 0.35), int(H * 0.5 * t * 0.35), W - int(W * 0.5 * t * 0.35), H - int(H * 0.5 * t * 0.35)],
                 fill=int(150 + 105 * t))
vig = vig.filter(ImageFilter.GaussianBlur(60 * S))

# warm up so frame 0 already has developed rain
for _ in range(FPS * FADE):
    for L in layers:
        for c in L.columns:
            c.step()

PREVIEW = OUT if STILL else os.environ.get("PREVIEW")
proc = None if PREVIEW else subprocess.Popen(
    ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS),
     "-i", "-", "-c:v", "libopenh264", "-b:v", "6M", "-pix_fmt", "yuv420p", RAW],
    stdin=subprocess.PIPE,
)

n_frames = FPS * (6 if STILL else 3) if PREVIEW else FPS * RENDER
for f in range(n_frames):
    base = Image.new("RGB", (W, H), BG)
    # breathing logo glow (one breath per loop)
    breath = 0.5 - 0.5 * math.cos(2 * math.pi * f / (FPS * SECONDS))
    glow_strength = 0.26 if STILL else 0.16 + 0.14 * breath   # a still holds the ク mid-breath
    base = Image.composite(Image.new("RGB", (W, H), (0, 95, 30)), base,
                           logo_glow.point(lambda v, s=glow_strength: int(v * s)))
    bloom = Image.new("RGB", (W // 4, H // 4), (0, 0, 0))
    bd = ImageDraw.Draw(bloom)

    for L in layers:
        canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for c in L.columns:
            c.step()
            head_y = int(c.y)
            for k in range(c.length):
                y = head_y - k * L.size
                if y < -L.size or y >= H:
                    continue
                ch, is_kana = c.cell(k)
                level = LEVELS - 1 if k == 0 else max(0, int((LEVELS - 2) * (1 - k / c.length) ** 1.6))
                if c.word and not is_kana:
                    level = max(level, LEVELS - 5)  # legible if you look, not shouting
                cx, cy = min(W - 1, c.x + L.col_w // 2), min(H - 1, max(0, y + L.size // 2))
                boost = mask_px[cx, cy] > 128
                g = L.glyph(ch, level, boost, is_kana)
                canvas.alpha_composite(g, (c.x, y))
                if k == 0 and L.scale > 0.6:  # bloom for mid/near heads
                    r = L.size * 0.55
                    bd.ellipse([(c.x + L.col_w / 2 - r) / 4, (y + L.size / 2 - r) / 4,
                                (c.x + L.col_w / 2 + r) / 4, (y + L.size / 2 + r) / 4],
                               fill=(30, 150, 60) if not boost else (60, 190, 90))
        if L.blur:
            canvas = canvas.filter(ImageFilter.GaussianBlur(L.blur))
        base.paste(canvas, (0, 0), canvas)

    bloom = bloom.filter(ImageFilter.GaussianBlur(3)).resize((W, H), Image.BILINEAR)
    base = ImageChops.add(base, bloom)
    base = Image.composite(base, Image.new("RGB", (W, H), BG), vig)
    if PREVIEW:
        if f == n_frames - 1:
            base.save(PREVIEW)
            sys.exit(print("preview ->", PREVIEW))
        continue
    proc.stdin.write(base.tobytes())
    if f % (FPS * 5) == 0:
        print(f"  frame {f}/{n_frames}", flush=True)

proc.stdin.close()
proc.wait()

# seamless loop: the output is rain[FADE .. SECONDS+FADE]; over its last FADE
# seconds it dissolves into rain[0 .. FADE]. So the final frame is rain[FADE],
# exactly the first frame, and the dissolve hides the cut.
subprocess.run(
    ["ffmpeg", "-y", "-loglevel", "error", "-i", RAW, "-filter_complex",
     f"[0:v]split=2[a][b];[a]trim={FADE}:{RENDER},setpts=PTS-STARTPTS[fa];"
     f"[b]trim=0:{FADE},setpts=PTS-STARTPTS[fb];"
     f"[fa][fb]xfade=transition=fade:duration={FADE}:offset={SECONDS - FADE}[v]",
     "-map", "[v]", "-c:v", "libopenh264", "-b:v", "4M", "-pix_fmt", "yuv420p", OUT],
    check=True,
)
os.remove(RAW)
print(f"wrote {OUT} ({SECONDS}s seamless loop, {FPS}fps, {W}x{H})")

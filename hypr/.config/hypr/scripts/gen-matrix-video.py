#!/usr/bin/env python3
"""Generate a SEAMLESS-looping matrix rain video for the desktop wallpaper.

Pure Python + ffmpeg (no numpy needed): renders falling katakana columns,
encodes to a looping mp4 that mpvpaper plays behind everything.

Seamless loop technique:
  1. Render S + FADE seconds of continuous rain.
  2. Crossfade the LAST FADE seconds over the FIRST FADE seconds:
       output = rain[0 .. S-FADE]                       (clean head)
              + crossfade(rain[S-FADE..S], rain[S..S+FADE])  (dissolve tail->head)
  3. The video's final frames visually match its first frames, so when
     mpvpaper restarts the loop there is no jump -- the rain just keeps falling.

Usage: python3 gen-matrix-video.py [output.mp4]
"""
import os
import random
import subprocess
import sys

W, H = 1720, 720           # half-res: mpvpaper upscales, rain is abstract -- 8x less decode work
FPS = 8
SECONDS = 45               # final loop length
FADE = 4                   # crossfade duration in seconds
RENDER = SECONDS + FADE    # we render a bit extra so the tail can dissolve
RAW = "/tmp/matrix-rain-raw.mp4"
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/.local/share/wallpapers/matrix-rain-loop.mp4"
)

random.seed(1995)          # the year of the first input device. obviously.

# katakana + digits, the classic character set
CHARS = "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ0123456789"
FONT = "/usr/share/fonts/google-noto-sans-mono-cjk-vf-fonts/NotoSansMonoCJK-VF.ttc"
if not os.path.exists(FONT):
    FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"

from PIL import Image, ImageDraw, ImageFont

font = ImageFont.truetype(FONT, 22)
COL_W = 28                  # column width in px
cols = W // COL_W

# each column: a "lead" position and speed; rain falls, leaves fade
class Column:
    def __init__(self):
        self.reset()

    def reset(self):
        self.y = random.randint(-H, 0)          # start above the screen
        self.speed = random.uniform(2.5, 7)     # px per frame -- gentle drift, not a downpour
        self.length = random.randint(8, 26)     # trail length in chars
        self.char = random.choice(CHARS)

    def step(self):
        self.y += self.speed
        if random.random() < 0.15:
            self.char = random.choice(CHARS)    # characters mutate as they fall
        if self.y - self.length * 22 > H:
            self.reset()

columns = [Column() for _ in range(cols)]

# Warm up the simulation so frame 0 already has fully-developed rain.
# Without this, the video starts with an empty screen (columns still falling
# in from above), and the loop point would blend "full rain" into "empty rain".
# We advance the sim by FADE seconds' worth of frames before recording.
WARMUP_FRAMES = int(FPS * FADE)
for _ in range(WARMUP_FRAMES):
    for col in columns:
        col.step()

# pre-render character glyphs in a few brightness levels for speed
# (head = bright white-green, body = phosphor green, tail = dark green)
def make_glyph(ch, color):
    img = Image.new("RGBA", (COL_W, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.text((2, 0), ch, font=font, fill=color)
    return img

glyphs = {}
def glyph(ch, level):
    key = (ch, level)
    if key not in glyphs:
        if level == 2:
            color = (220, 255, 235, 255)      # bright head
        elif level == 1:
            color = (0, 255, 65, 255)         # phosphor body
        else:
            color = (0, 90 + level * 30, 30, 255)  # fading tail
        glyphs[key] = make_glyph(ch, color)
    return glyphs[key]

# pipe frames to ffmpeg (intermediate file, will be crossfaded next)
proc = subprocess.Popen(
    [
        "ffmpeg", "-y",
        "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS),
        "-i", "-",
        "-c:v", "libopenh264", "-pix_fmt", "yuv420p", "-crf", "23",
        "-preset", "fast",
        RAW,
    ],
    stdin=subprocess.PIPE,
    stdout=subprocess.DEVNULL,
    stderr=subprocess.DEVNULL,
)

bg = Image.new("RGB", (W, H), (2, 6, 3))  # near-black with a green whisper

n_frames = int(FPS * RENDER)
for frame in range(n_frames):
    img = bg.copy()
    d = ImageDraw.Draw(img)

    for i, col in enumerate(columns):
        col.step()
        x = i * COL_W
        # draw the trail: brightest at the head, fading upward
        for j in range(col.length):
            y = int(col.y) - j * 22
            if y < -22 or y > H:
                continue
            level = 2 if j == 0 else (1 if j < col.length * 0.4 else 0)
            ch = col.char if j == 0 else random.choice(CHARS) if j % 3 == 0 else CHARS[(ord(col.char) + j) % len(CHARS)]
            img.paste(glyph(ch, level), (x, y), glyph(ch, level))

    proc.stdin.write(img.tobytes())
    if frame % (FPS * 4) == 0:
        print(f"  frame {frame}/{n_frames}", flush=True)

proc.stdin.close()
proc.wait()

# Crossfade the tail into the head for a seamless loop:
#   A = rain[0 .. S]           (the body we keep)
#   B = rain[S .. S+FADE]      (the overflow tail)
#   xfade(A, B, offset=S-FADE, duration=FADE):
#     t <  S-FADE        -> A[t]                (clean)
#     S-FADE <= t <= S   -> blend(A[t], B[t-(S-FADE)])
#   Output length = S. At t=S the blend shows B's end; at t=0 the video
#   shows A's head. Because B is the CONTINUATION of A, the dissolve at
#   the loop point mixes "rain still falling" with "rain from the start" --
#   visually continuous, no jump.
subprocess.run(
    [
        "ffmpeg", "-y",
        "-i", RAW,
        "-filter_complex",
        f"[0:v]split=2[a][b];"
        f"[a]trim=0:{SECONDS},setpts=PTS-STARTPTS[fa];"
        f"[b]trim={SECONDS}:{RENDER},setpts=PTS-STARTPTS[fb];"
        f"[fa][fb]xfade=transition=fade:duration={FADE}:offset={SECONDS-FADE}[v]",
        "-map", "[v]",
        "-c:v", "libopenh264", "-pix_fmt", "yuv420p", "-crf", "23",
        "-preset", "fast",
        OUT,
    ],
    check=True,
    stdout=subprocess.DEVNULL,
    stderr=subprocess.DEVNULL,
)
os.remove(RAW)
print(f"wrote {OUT} ({SECONDS}s seamless loop, {FPS}fps, {W}x{H})")
#!/usr/bin/env python3
"""Generate a seamless-looping "code rain" wallpaper video.

Same engine as gen-matrix-video.py, but the falling characters are
real code lines from your own repos instead of katakana. The rain
falls line-by-line: each column carries a slice of an actual source
file, characters dripping down like the machine is dreaming in code.

Source files are picked from ~/Dev (skipping node_modules, worktrees,
vendor dirs). Deterministic seed -> same dream every time.

Usage: python3 gen-code-rain.py [output.mp4]
"""
import os
import random
import subprocess
import sys

W, H = 1720, 720           # half-res ultrawide: mpvpaper upscales, rain is abstract so it looks fine -- 8x less decode work
FPS = 12
SECONDS = 15
FRAMES = FPS * SECONDS
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.local/share/wallpapers/code-rain-loop.mp4")

random.seed(1995)

# -- collect real code lines from the user's repos -------------------------
DEV = os.path.expanduser("~/Dev")
SKIP_DIRS = {"node_modules", ".git", ".claude", "vendor", "target", "dist", "build", "__pycache__", ".venv", "venv"}
EXTS = {".go", ".py", ".rs", ".js", ".ts", ".lua", ".toml", ".yaml", ".yml", ".sh", ".c", ".h"}

lines = []
for root, dirs, files in os.walk(DEV):
    dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not d.startswith(".")]
    for f in files:
        if os.path.splitext(f)[1] in EXTS:
            try:
                with open(os.path.join(root, f), encoding="utf-8", errors="ignore") as fh:
                    for ln in fh:
                        ln = ln.rstrip("\n")
                        # keep only lines that look like real code (not comments/blank/too long)
                        s = ln.strip()
                        if 4 < len(s) < 90 and not s.startswith(("//", "#", "*", "/*", "--")):
                            lines.append(s)
            except OSError:
                pass
    if len(lines) > 4000:
        break

if len(lines) < 100:
    print("not enough code found, falling back to synthetic lines")
    lines = ["func main() {", "    fmt.Println(\"hello\")", "}", "if err != nil {", "    return err", "}"] * 50

# weight toward interesting lines (keywords, not prose)
KEYWORDS = ("func", "def", "return", "if ", "for ", "while", "import", "from ", "class", "struct", "map[", "chan ", "go ", "defer", "const", "var ", "type ", "async", "await", "yield", "raise", "try:", "except", "switch", "case ", "else", "println", "print(", "log.", "fmt.", "self.")
weighted = [ln for ln in lines if any(k in ln for k in KEYWORDS)] * 3 + lines
random.shuffle(weighted)
lines = weighted[:5000]
print(f"collected {len(lines)} code lines from ~/Dev")

FONT = "/usr/share/fonts/google-noto-sans-mono-cjk-vf-fonts/NotoSansMonoCJK-VF.ttc"
if not os.path.exists(FONT):
    FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"

from PIL import Image, ImageDraw, ImageFont

font = ImageFont.truetype(FONT, 18)
CHAR_W = 10                 # monospace advance at 18px
LINE_H = 22
cols = W // (CHAR_W * 8)    # each "column" is a stream of code, 8 chars wide chunks

# Each column = one falling stream of code text. It scrolls upward like
# the machine is reading itself. Head line is bright, tail fades out.
class Stream:
    def __init__(self):
        self.reset()

    def reset(self):
        self.y = random.randint(-H, -100)       # start above screen
        self.speed = random.uniform(1.5, 4.5)   # px per frame -- gentle scroll
        self.lines = random.sample(lines, 40)   # its personal code excerpt
        self.idx = 0

    def step(self):
        self.y += self.speed
        if self.y > H + 40 * LINE_H:
            self.reset()

streams = [Stream() for _ in range(cols)]

# glyph cache: (char, brightness level) -> rendered image
glyphs = {}
def glyph(ch, level):
    key = (ch, level)
    if key not in glyphs:
        img = Image.new("RGBA", (CHAR_W + 2, LINE_H), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        if level == 2:
            color = (220, 255, 235, 255)      # bright head
        elif level == 1:
            color = (0, 255, 65, 255)         # phosphor body
        else:
            color = (0, 70 + level * 25, 25, 255)  # fading tail
        d.text((1, 0), ch, font=font, fill=color)
        glyphs[key] = img
    return glyphs[key]

proc = subprocess.Popen(
    [
        "ffmpeg", "-y",
        "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS),
        "-i", "-",
        "-c:v", "libopenh264", "-pix_fmt", "yuv420p", "-crf", "23",
        "-preset", "fast",
        OUT,
    ],
    stdin=subprocess.PIPE,
    stdout=subprocess.DEVNULL,
    stderr=subprocess.DEVNULL,
)

bg = Image.new("RGB", (W, H), (2, 6, 3))

for frame in range(FRAMES):
    img = bg.copy()

    for i, st in enumerate(streams):
        st.step()
        x0 = i * CHAR_W * 8
        # draw the stream: brightest at the head (bottom of the falling text), fading upward
        n_lines = len(st.lines)
        for j in range(n_lines):
            y = int(st.y) - j * LINE_H
            if y < -LINE_H or y > H:
                continue
            text = st.lines[(st.idx + j) % n_lines]
            # head = the line closest to st.y (the "now" line), everything above is history
            dist = j
            level = 2 if dist == 0 else (1 if dist < 6 else 0)
            # render the text chars
            for ci, ch in enumerate(text[:40]):
                if ch == " ":
                    continue
                gx = x0 + ci * CHAR_W
                if gx > W:
                    break
                g = glyph(ch, level)
                img.paste(g, (gx, y), g)
        st.idx += 1 if random.random() < 0.02 else 0  # occasionally advance the excerpt

    proc.stdin.write(img.tobytes())
    if frame % (FPS * 3) == 0:
        print(f"  frame {frame}/{FRAMES}", flush=True)

proc.stdin.close()
proc.wait()
print(f"wrote {OUT} ({SECONDS}s loop, {FPS}fps, {W}x{H})")
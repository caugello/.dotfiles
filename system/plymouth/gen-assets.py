#!/usr/bin/env python3
"""Render the matrix Plymouth theme's PNG assets (run once; outputs are committed).

  strip-N.png   pre-rendered falling glyph columns (mirrored half-width katakana,
                bright head at the bottom, trail fading upward) — the script moves
                each as ONE sprite, so full-screen rain stays cheap at boot
  card.png      HUD panel: translucent fill, #003B00 border, #00FF41 corner brackets
  logo.png      mirrored ク in a phosphor box
  mode-*.png    status labels;  bar.png / bar-bg.png progress;  bullet.png
"""
import random, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "../usr/share/plymouth/themes/matrix")
OUT.mkdir(parents=True, exist_ok=True)
random.seed(1337)

CJK = "/usr/share/fonts/google-noto-sans-cjk-vf-fonts/NotoSansCJK-VF.ttc"
MONO = "/usr/share/fonts/adobe-source-code-pro-fonts/SourceCodePro-Bold.otf"
GREEN, MID, DIM, BORDER, HEAD = (0, 255, 65), (0, 184, 46), (0, 143, 17), (0, 59, 0), (204, 255, 216)

def cjk_font(size):
    # the .ttc holds several CJK faces; pick the JP one
    for i in range(12):
        try:
            f = ImageFont.truetype(CJK, size, index=i)
        except OSError:
            break
        if "JP" in " ".join(f.getname()):
            try: f.set_variation_by_name("Bold")
            except Exception: pass
            return f
    return ImageFont.truetype(CJK, size)

GLYPHS = "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ0123456789Z:=*+<>"
CELL, TRAIL, NSTRIPS = 28, 22, 16
gfont = cjk_font(22)

def glyph(ch, color, alpha):
    im = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.text((CELL / 2, CELL / 2), ch, font=gfont, fill=color + (int(255 * alpha),), anchor="mm")
    return im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)       # mirrored, like the film

for n in range(NSTRIPS):
    strip = Image.new("RGBA", (CELL, CELL * TRAIL), (0, 0, 0, 0))
    for k in range(TRAIL):                                    # k = 0 top (faint) .. TRAIL-1 head
        t = k / (TRAIL - 1)
        if k == TRAIL - 1:
            color, alpha = HEAD, 1.0
        else:
            color = GREEN if random.random() < 0.85 else MID
            alpha = 0.08 + 0.85 * t ** 1.6
        strip.alpha_composite(glyph(random.choice(GLYPHS), color, alpha), (0, k * CELL))
    # soft phosphor bloom
    glow = strip.filter(ImageFilter.GaussianBlur(3))
    out = Image.alpha_composite(glow, strip)
    out.save(OUT / f"strip-{n}.png")

# ── HUD card ──
CW, CH, ARM = 440, 128, 14
card = Image.new("RGBA", (CW, CH), (2, 10, 4, 235))
d = ImageDraw.Draw(card)
d.rectangle([0, 0, CW - 1, CH - 1], outline=BORDER + (255,), width=1)
for (x, y, dx, dy) in [(0, 0, 1, 1), (CW - 1, 0, -1, 1), (0, CH - 1, 1, -1), (CW - 1, CH - 1, -1, -1)]:
    d.rectangle(sorted([x, x + dx * (ARM - 1)]) and [min(x, x + dx * (ARM - 1)), min(y, y + dy), max(x, x + dx * (ARM - 1)), max(y, y + dy)], fill=GREEN + (255,))
    d.rectangle([min(x, x + dx), min(y, y + dy * (ARM - 1)), max(x, x + dx), max(y, y + dy * (ARM - 1))], fill=GREEN + (255,))
card.save(OUT / "card.png")

# ── logo: mirrored ク in a box, with glow ──
LS = 44
logo = Image.new("RGBA", (LS + 24, LS + 24), (0, 0, 0, 0))
inner = Image.new("RGBA", (LS, LS), (0, 0, 0, 0))
di = ImageDraw.Draw(inner)
di.rectangle([0, 0, LS - 1, LS - 1], outline=GREEN + (255,), width=2)
k = Image.new("RGBA", (LS, LS), (0, 0, 0, 0))
ImageDraw.Draw(k).text((LS / 2, LS / 2 + 1), "ク", font=cjk_font(30), fill=GREEN + (255,), anchor="mm")
inner.alpha_composite(k.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
logo.alpha_composite(inner, (12, 12))
logo = Image.alpha_composite(logo.filter(ImageFilter.GaussianBlur(5)), logo)
logo.save(OUT / "logo.png")

# ── text labels ──
mfont = ImageFont.truetype(MONO, 13)
def label(text, color, name, spacing=3):
    w = sum(mfont.getlength(c) + spacing for c in text) + 4
    im = Image.new("RGBA", (int(w), 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x = 2
    for c in text:
        d.text((x, 10), c, font=mfont, fill=color + (255,), anchor="lm")
        x += mfont.getlength(c) + spacing
    im.save(OUT / f"{name}.png")

label("// SYSTEM BOOT", DIM, "caption")
label("INITIALIZING", GREEN, "mode-boot")
label("SHUTTING DOWN", GREEN, "mode-shutdown")
label("REBOOTING", GREEN, "mode-reboot")
label("RESUMING", GREEN, "mode-resume")
label("UPDATING", GREEN, "mode-updates")
label("// PASSPHRASE", DIM, "prompt")

# ── progress bar + password bullet ──
Image.new("RGBA", (300, 2), BORDER + (255,)).save(OUT / "bar-bg.png")
Image.new("RGBA", (300, 2), GREEN + (255,)).save(OUT / "bar.png")
b = Image.new("RGBA", (16, 20), (0, 0, 0, 0))
ImageDraw.Draw(b).text((8, 10), random.choice("ｱｸﾈﾐ"), font=cjk_font(16), fill=GREEN + (255,), anchor="mm")
b.transpose(Image.Transpose.FLIP_LEFT_RIGHT).save(OUT / "bullet.png")
print("assets written to", OUT)

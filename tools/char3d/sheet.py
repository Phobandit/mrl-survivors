"""Turnaround sheet: big views, game-size views (4x), and the current sprite for comparison.
python -I tools/char3d/sheet.py <render_dir> <out.png>"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "stage_art"))
from PIL import Image, ImageDraw, ImageFont, ImageFilter
o, out = sys.argv[1:]

import gamesprite

names = ["front", "quarter", "side", "back"]
W, H = 420, 525
sheet = Image.new("RGB", (W * 4, H + 440), (40, 52, 46)); d = ImageDraw.Draw(sheet)
f = ImageFont.truetype("arialbd.ttf", 24)
for i, n in enumerate(names):
    a = Image.open(os.path.join(o, n + ".png")).convert("RGBA").resize((W, H), Image.LANCZOS)
    sheet.paste(a, (i * W, 0), a); d.text((i * W + 10, 8), n, font=f, fill="white")
shots = [gamesprite.sprite(o, n) for n in names]
now = Image.open("assets/heroes/vixen_voss_c.png").convert("RGBA"); now = now.crop(now.getbbox())
for i, s in enumerate(shots + [now]):
    big = s.resize((s.width * 4, s.height * 4), Image.NEAREST)
    x = 20 + i * 330
    sheet.paste(big, (x, H + 420 - big.height), big)
    d.text((x, H - 14), "game size" if i < 4 else "current sprite", font=f, fill="white")
sheet.save(out)

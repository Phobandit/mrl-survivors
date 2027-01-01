"""Puts the three bedroom renders on one labelled sheet. python -I bedroom_sheet.py <render_dir> <out.png> [peri|fida]
Low-poly styles render small: they are dithered to 15-bit colour and scaled up without smoothing."""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
S, OUT = sys.argv[1], sys.argv[2]
STYLE = sys.argv[3] if len(sys.argv) > 3 else ""
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16


def load(name, size):
    im = Image.open(S + "/bedroom_%s%s.png" % (name, "_" + STYLE if STYLE else "")).convert("RGB")
    if STYLE:
        a = np.asarray(im, np.float32) / 255
        h, w = a.shape[:2]
        d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w, None]
        im = Image.fromarray((np.floor(a * 31 + d).clip(0, 31) * 255 / 31).astype(np.uint8))
    return im.resize(size, Image.NEAREST if STYLE else Image.LANCZOS)

font = ImageFont.load_default(30)
out = Image.new("RGB", (1280, 1080), (12, 10, 18))
out.paste(load("room", (1280, 720)), (0, 0))
if STYLE:
    load("room", (1440, 810)).save(OUT.replace(".png", "_room.png"))
for i, name in enumerate(("shelf", "pc")):
    out.paste(load(name, (640, 360)), (i * 640, 720))
d = ImageDraw.Draw(out)
for x, y, text in ((0, 0, "Room (the menu)"), (0, 720, "Click the shelves"), (640, 720, "Click the PC")):
    d.rectangle((x, y, x + 290, y + 42), fill=(0, 0, 0))
    d.text((x + 10, y + 4), text, fill=(255, 255, 255), font=font)
out.save(OUT)

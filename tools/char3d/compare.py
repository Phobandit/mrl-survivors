"""Her sheet's front view beside the model, then the model's other views and head.
python -I tools/char3d/compare.py <sheet_front.png> <render_dir> <out_compare.png> <out_views.png>"""
import sys, os
from PIL import Image, ImageDraw, ImageFont

ref, o, out_a, out_b = sys.argv[1:5]
f = ImageFont.truetype("arialbd.ttf", 30)
BG = (96, 100, 112)

def on_bg(im):
    base = Image.new("RGB", im.size, BG)
    base.paste(im, (0, 0), im if im.mode == "RGBA" else None)
    return base

def row(items, path):
    w = sum(i.width for _, i in items)
    h = max(i.height for _, i in items)
    sheet = Image.new("RGB", (w, h), BG); d = ImageDraw.Draw(sheet); x = 0
    for label, im in items:
        sheet.paste(im, (x, 0)); d.text((x + 16, 10), label, font=f, fill="white"); x += im.width
    sheet.save(path)

load = lambda n: on_bg(Image.open(os.path.join(o, n + ".png")).convert("RGBA"))
r = Image.open(ref).convert("RGB")
a = r.copy()
mask = Image.eval(r.convert("L"), lambda v: 0 if v > 252 else 255)
ground = Image.new("RGB", r.size, BG); ground.paste(a, (0, 0), mask)
row([("your sheet", ground), ("model", load("front"))], out_a)
row([("quarter", load("quarter")), ("side", load("side")), ("back", load("back"))], out_b)

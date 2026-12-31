"""Builds the Test Lab park art for Moonlit Meadow: path paving, street lamp, its glow and flat litter.
usage (from the project root): python tools/stage_art/park.py"""
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
from meadow import SRC, OUT, LUMA, flood

P = SRC.replace("meadow_", "park_")

def paving():
    a = np.array(Image.open(P + "paving.png").convert("RGB")).astype(float)
    lum = a @ LUMA
    a = (54 + (lum - lum.mean()) * 0.9)[..., None] * np.array([0.97, 0.99, 1.08])
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((512, 512), Image.BOX).save(OUT + "paving.png")

def prop(name, height, keep=None):
    """The largest object on a flat grey sheet, shrunk to `height` px. keep: rectangles to look inside."""
    im = Image.open(P + name + ".png").convert("RGB")
    bg = im.getpixel((6, 6))
    if keep:  # blank out stray shapes beside the object
        m = Image.new("L", im.size, 0)
        for box in keep:
            ImageDraw.Draw(m).rectangle(box, fill=255)
        im = Image.composite(im, Image.new("RGB", im.size, bg), m)
    mask = np.abs(np.array(im).astype(int) - np.array(bg)).sum(2) > 28
    fat = np.array(Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
    done, best = np.zeros_like(fat), None
    for y, x in zip(*np.nonzero(fat)):
        if done[y, x]:
            continue
        comp = flood(fat, [(y, x)])
        done |= comp
        if best is None or comp.sum() > best.sum():
            best = comp
    ys, xs = np.nonzero(best)
    box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    solid = np.pad(mask[box[1]:box[3], box[0]:box[2]] & best[box[1]:box[3], box[0]:box[2]], 8)
    solid = np.array(Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))) > 0
    out = im.crop(box).convert("RGBA")
    out.putalpha(Image.fromarray(((~flood(~solid, [(0, 0)]))[8:-8, 8:-8] * 255).astype(np.uint8)))
    small = out.convert("RGBa").resize((max(1, round(out.width * height / out.height)), height), Image.BOX).convert("RGBA")
    small.putalpha(small.getchannel("A").point(lambda v: 255 if v > 127 else 0))
    return small

def glow():
    y, x = np.mgrid[-70:70, -120:120]
    k = np.clip(1 - np.hypot(x / 120, y / 70), 0, 1)
    a = np.zeros((140, 240, 4), np.uint8)
    a[..., :3] = (255, 205, 120)
    a[..., 3] = (k * 80).astype(np.uint8)
    Image.fromarray(a, "RGBA").save(OUT + "glow.png")

def manhole():
    """A closed iron cover lying flush with the walk: seating ring, studded lid, two lifting slots."""
    yy, xx = np.mgrid[0:26, 0:42].astype(float)
    u, v = (xx - 20.5) / 20.0, (yy - 12.5) / 12.0
    r = np.hypot(u, v)
    a = np.zeros((26, 42, 4), np.uint8)
    def paint(mask, col):
        a[mask] = (*col, 255)
    paint(r <= 1.0, (24, 22, 32))                                   # gap in the paving
    paint(r <= 0.93, (112, 110, 124))                               # ring
    paint((r <= 0.93) & (v > 0.35), (86, 84, 98))
    paint(r <= 0.74, (40, 38, 50))                                  # seam
    paint(r <= 0.68, (96, 94, 108))                                 # lid, as light as the slabs or lighter
    stud = ((xx.astype(int) + 2 * (yy.astype(int) // 3)) % 4 < 2) & (yy.astype(int) % 3 == 0)
    paint((r <= 0.6) & stud, (134, 132, 146))
    paint((r <= 0.6) & np.roll(stud, 1, axis=0), (70, 68, 82))
    for x in (13, 26):
        a[12:14, x:x + 3] = (34, 32, 44, 255)
    Image.fromarray(a, "RGBA").save(OUT + "manhole.png")

if __name__ == "__main__":
    paving()
    glow()
    prop("lamp_0", 124, keep=[(0, 0, 1023, 610), (492, 600, 548, 800)]).save(OUT + "lamp.png")
    manhole()
    prop("litter_0", 15).save(OUT + "litter.png")
    prop("litter_2", 10).save(OUT + "can.png")

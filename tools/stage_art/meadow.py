"""Builds the Test Lab Moonlit Meadow art from the picked generations (ground option 2, decor B + a few C).
usage (from the project root): python tools/stage_art/meadow.py"""
from collections import deque
from PIL import Image, ImageFilter
import numpy as np

SRC, OUT = "tools/stage_art/sources/meadow_", "assets/stages/meadow/"
LUMA = np.array([0.299, 0.587, 0.114])

def ground():
    a = np.array(Image.open(SRC + "ground.png").convert("RGB")).astype(float)
    lum = a @ LUMA
    tint = np.array([70, 120, 90], float)
    tint /= tint @ LUMA
    a = (36 + (lum - lum.mean()) * 36 / lum.mean())[..., None] * tint
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((512, 512), Image.BOX).save(OUT + "ground.png")

def flood(mask, seeds):  # 4-connected fill over True cells
    seen = np.zeros_like(mask)
    q = deque(p for p in seeds if mask[p])
    for p in q:
        seen[p] = True
    while q:
        y, x = q.popleft()
        for v, u in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= v < mask.shape[0] and 0 <= u < mask.shape[1] and mask[v, u] and not seen[v, u]:
                seen[v, u] = True
                q.append((v, u))
    return seen

def pieces(name, height):
    """The separate objects on a flat grey sheet, biggest holes filled, shrunk to `height` px."""
    im = Image.open(SRC + name + ".png").convert("RGB")
    a = np.array(im).astype(int)
    bg = np.median(np.concatenate([a[:8].reshape(-1, 3), a[-8:].reshape(-1, 3)]), axis=0)
    m = Image.fromarray(((np.abs(a - bg).sum(2) > 28) * 255).astype(np.uint8))
    fat = np.array(m.filter(ImageFilter.MaxFilter(5))) > 0
    done = np.zeros_like(fat)
    out = []
    for y0, x0 in zip(*np.nonzero(fat)):
        if done[y0, x0]:
            continue
        comp = flood(fat, [(y0, x0)])
        done |= comp
        ys, xs = np.nonzero(comp)
        box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
        w, h = box[2] - box[0], box[3] - box[1]
        if len(ys) < 900 or w > 420 or w > h * 3.5:
            continue
        solid = np.pad((np.array(m.crop(box)) > 0) & comp[box[1]:box[3], box[0]:box[2]], 8)
        solid = np.array(Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))) > 0
        outside = flood(~solid, [(0, 0)])
        rgba = im.crop(box).convert("RGBA")
        rgba.putalpha(Image.fromarray(((~outside)[8:-8, 8:-8] * 255).astype(np.uint8)))
        small = rgba.convert("RGBa").resize((max(1, round(w * height / h)), height), Image.BOX).convert("RGBA")
        small.putalpha(small.getchannel("A").point(lambda v: 255 if v > 127 else 0))
        out.append(small)
    return out

def grade(im, tint=None, gain=1.0, sat=1.0):
    a = np.array(im).astype(float)
    rgb, lum = a[..., :3], a[..., :3] @ LUMA
    if tint is not None:
        t = np.array(tint, float)
        t /= t @ LUMA
        rgb = lum[..., None] * t
    else:
        rgb = lum[..., None] + (rgb - lum[..., None]) * sat
    a[..., :3] = np.clip(rgb * gain, 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")

if __name__ == "__main__":
    ground()
    b = pieces("dec_B1", 20) + pieces("dec_B2", 18)
    c3, c0 = pieces("dec_C3", 24), pieces("dec_C0", 26)
    plants = [b[i] for i in (2, 3, 6, 18, 19, 20, 22, 24)]
    c = c3 + c0
    extras = [c[i - 28 + 0] for i in (33, 34, 35, 47, 50, 51)]  # two rock piles, two mushroom clumps, two pale mushrooms
    for i, p in enumerate(plants):
        grade(p, tint=(85, 140, 100), gain=1.5).save(OUT + "plant_%d.png" % i)
    for i, p in enumerate(extras):  # muted, so blue caps don't read as XP gems
        grade(p, gain=0.85, sat=0.4).save(OUT + "extra_%d.png" % i)

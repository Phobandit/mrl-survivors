"""Cut a generation on a flat grey background into a game sprite.
usage: python cutout.py source.png sprite.png [height=116]"""
import sys
from collections import deque
from PIL import Image

def _pieces(w, h, wanted):
    seen = set()
    for y0 in range(h):
        for x0 in range(w):
            if (x0, y0) in seen or not wanted(x0, y0):
                continue
            q = deque([(x0, y0)])
            seen.add((x0, y0))
            comp = []
            while q:
                x, y = q.popleft()
                comp.append((x, y))
                for u, v in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= u < w and 0 <= v < h and (u, v) not in seen and wanted(u, v):
                        seen.add((u, v))
                        q.append((u, v))
            yield comp

def cutout(im, height=116):
    im = im.convert("RGB")
    w, h = im.size
    px = im.load()
    bg = px[5, 5]
    near = lambda x, y: sum(abs(px[x, y][i] - bg[i]) for i in range(3)) < 30
    alpha = Image.new("L", (w, h), 255)
    a = alpha.load()
    for comp in _pieces(w, h, near):
        edge = any(x in (0, w - 1) or y in (0, h - 1) for x, y in comp)
        if edge or len(comp) > 250:  # outside, or a real gap between limbs
            for p in comp:
                a[p] = 0
    best = max(_pieces(w, h, lambda x, y: a[x, y] > 0), key=len)
    mask = Image.new("L", (w, h), 0)
    m = mask.load()
    for p in best:
        m[p] = 255
    full = im.convert("RGBA")
    full.putalpha(mask)
    full = full.crop(mask.getbbox())
    width = round(full.width * height / full.height)
    small = full.convert("RGBa").resize((width, height), Image.BOX).convert("RGBA")
    small.putalpha(small.getchannel("A").point(lambda v: 255 if v > 127 else 0))
    return small

if __name__ == "__main__":
    cutout(Image.open(sys.argv[1]), int(sys.argv[3]) if len(sys.argv) > 3 else 116).save(sys.argv[2])

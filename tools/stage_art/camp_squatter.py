"""Pixel sprites for the Test Lab squatter camp -> assets/stages/meadow/camp/.
python -I tools/stage_art/camp_squatter.py"""
import os
import numpy as np
from PIL import Image, ImageDraw

OUT = "assets/stages/meadow/camp/"
INK = (16, 11, 24, 255)
os.makedirs(OUT, exist_ok=True)


def new(w, h):
    im = Image.new("RGBA", (w, h))
    return im, ImageDraw.Draw(im)


def poly(d, pts, col):
    d.polygon(pts, fill=col, outline=INK)


def mul(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (255,)


def grime(im, seed, speck=(52, 70, 54), n=10, rust=False):
    """Mottling and a few soft stains, so nothing is one flat colour."""
    r = np.random.default_rng(seed)
    a = np.array(im).astype(float)
    solid = (a[..., 3] > 0) & (a[..., :3].sum(2) > 80)
    noise = r.random(a.shape[:2])
    a[solid & (noise < 0.07), :3] *= 0.86
    a[solid & (noise > 0.95), :3] *= 1.10
    ys, xs = np.nonzero(solid)
    col = np.array((104, 62, 40) if rust else speck)
    for i in r.integers(0, len(xs), n):
        for _ in range(16):
            x, y = int(xs[i] + r.normal(0, 2.0)), int(ys[i] + r.normal(0, 1.5))
            if 0 <= x < im.width and 0 <= y < im.height and solid[y, x]:
                a[y, x, :3] = a[y, x, :3] * 0.55 + col * 0.45
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def save(name, im):
    im.save(OUT + name + ".png")


# ---- tents: a ridge tarp seen three-quarter, door flap, patch, guy ropes ------------------------
for k, col in enumerate(((70, 108, 128, 255), (128, 96, 66, 255), (96, 112, 78, 255))):
    im, d = new(86, 68)
    f, apex, fr = (6, 62), (30, 8), (50, 62)          # front gable
    ba, br = (64, 14), (80, 54)                         # ridge back and far foot
    d.line([apex, (1, 66)], fill=INK)
    d.line([ba, (85, 62)], fill=INK)
    poly(d, [apex, ba, br, fr], mul(col, 0.72))
    poly(d, [f, apex, fr], col)
    poly(d, [(18, 62), apex, (30, 62)], (24, 18, 32, 255))
    poly(d, [(30, 62), apex, (40, 62)], mul(col, 1.18))   # flap tied back
    d.line([apex, ba], fill=mul(col, 1.45), width=2)
    for x0, x1 in ((46, 56), (60, 70)):                  # creases down the long side
        d.line([(x0, 14), (x1, 58)], fill=mul(col, 0.56))
    patch = [(52, 30), (66, 28), (69, 42), (55, 45)]
    poly(d, patch, mul((150, 122, 90), 0.9 if k != 1 else 0.7))
    for x, y in patch:
        d.point((x, y - 2), fill=(214, 200, 160, 255))
    d.line([(30, 8), (30, 1)], fill=INK, width=2)
    d.rectangle([4, 60, 8, 65], fill=(92, 66, 50, 255), outline=INK)
    save("tent_%d" % k, grime(im, 11 + k))

# ---- shack: patched wall boards, corrugated roof, a tarp thrown over one end, a lit gap ---------
im, d = new(98, 86)
d.rectangle([7, 34, 90, 84], fill=(96, 70, 56, 255), outline=INK)
for i, x in enumerate(range(7, 88, 9)):
    d.rectangle([x, 34 + (i % 3), x + 8, 84], fill=mul((104, 76, 58), 0.82 + 0.09 * ((i * 5) % 4)), outline=INK)
    d.point((x + 4, 40), fill=(180, 176, 190, 255))
d.rectangle([54, 50, 76, 84], fill=(22, 16, 30, 255), outline=INK)
poly(d, [(54, 50), (64, 50), (60, 72), (54, 78)], (128, 62, 72, 255))   # a blanket for a door
d.rectangle([18, 52, 38, 66], fill=(255, 208, 128, 255), outline=INK)
d.line([(28, 52), (28, 66)], fill=INK)
d.line([(16, 70), (42, 46)], fill=(60, 44, 40, 255), width=3)
poly(d, [(1, 38), (14, 10), (86, 16), (97, 42)], (116, 122, 138, 255))
for x in range(8, 96, 7):
    d.line([(x + 9, 14 + x // 18), (x, 40 + x // 24)], fill=(80, 84, 102, 255))
    d.line([(x + 11, 14 + x // 18), (x + 2, 40 + x // 24)], fill=(152, 158, 174, 255))
poly(d, [(1, 38), (14, 10), (40, 12), (36, 46), (26, 41), (18, 50), (10, 40)], (70, 106, 128, 255))
d.line([(14, 10), (22, 40)], fill=(100, 142, 166, 255), width=2)
for x, y in ((52, 20), (68, 30)):
    d.ellipse([x, y, x + 9, y + 6], fill=(52, 46, 60, 255), outline=INK)   # tyres weighing it down
save("shack", grime(im, 5, rust=True, n=18))

# ---- lookout: scaffold poles, plank deck, sagging tarp roof -------------------------------------
im, d = new(78, 118)
for x in (12, 64):
    d.rectangle([x - 3, 52, x + 2, 116], fill=(118, 124, 146, 255), outline=INK)
for x in (22, 54):
    d.rectangle([x - 2, 52, x + 1, 102], fill=(84, 90, 112, 255), outline=INK)
d.line([(12, 108), (64, 64)], fill=(84, 90, 112, 255), width=3)
d.line([(12, 64), (64, 108)], fill=(84, 90, 112, 255), width=3)
d.rectangle([4, 52, 73, 64], fill=(112, 82, 60, 255), outline=INK)
for x in range(14, 72, 11):
    d.line([(x, 53), (x, 63)], fill=(70, 50, 42, 255))
for x in (7, 27, 50, 70):
    d.rectangle([x - 1, 22, x + 1, 52], fill=(100, 72, 56, 255), outline=INK)
d.rectangle([6, 38, 71, 41], fill=(132, 98, 70, 255), outline=INK)
poly(d, [(1, 26), (12, 4), (66, 8), (76, 30), (58, 24), (40, 30), (20, 22)], (128, 96, 66, 255))
d.line([(12, 4), (66, 8)], fill=(176, 140, 100, 255), width=2)
poly(d, [(30, 52), (34, 42), (44, 42), (46, 52)], (84, 100, 70, 255))    # a sack on the deck
save("lookout", grime(im, 7, n=8))

# ---- junk piles (where the crates stand) --------------------------------------------------------
im, d = new(64, 54)                                      # shopping cart full of bags
for x, y, r, c in ((24, 16, 11, (52, 50, 66)), (38, 13, 10, (70, 92, 76)), (46, 19, 8, (52, 50, 66))):
    d.ellipse([x - r, y - r, x + r, y + r], fill=c + (255,), outline=INK)
    d.point((x - 3, y - 5), fill=(150, 150, 170, 255))
poly(d, [(8, 18), (58, 18), (50, 40), (16, 40)], (74, 80, 100, 235))
for x in range(14, 54, 6):
    d.line([(x, 20), (x + (32 - x) // 8, 38)], fill=(156, 162, 186, 255))
for y in (19, 29):
    d.line([(10 + (y - 18) // 3, y), (56 - (y - 18) // 3, y)], fill=(156, 162, 186, 255))
d.line([(8, 18), (2, 10)], fill=(170, 70, 68, 255), width=3)
d.line([(18, 40), (20, 47), (48, 47)], fill=(140, 146, 170, 255), width=2)
for x in (21, 46):
    d.ellipse([x - 5, 44, x + 5, 53], fill=(36, 34, 46, 255), outline=INK)
save("junk_0", grime(im, 21, rust=True, n=6))

im, d = new(62, 54)                                      # pallets and a paint tin
for i, y in enumerate((40, 29, 18)):
    x = 4 + i * 3
    d.rectangle([x, y, x + 44, y + 11], fill=mul((128, 96, 66), 0.85 + 0.08 * i), outline=INK)
    d.rectangle([x, y + 4, x + 44, y + 7], fill=(40, 28, 32, 255))
    for px in (x, x + 20, x + 40):
        d.rectangle([px, y + 4, px + 4, y + 7], fill=(100, 74, 54, 255))
d.rectangle([22, 5, 36, 18], fill=(70, 96, 140, 255), outline=INK)
d.ellipse([22, 2, 36, 8], fill=(116, 144, 186, 255), outline=INK)
d.line([(27, 8), (27, 16), (29, 12)], fill=(190, 208, 232, 255))
for x, y in ((53, 46), (56, 37)):
    d.ellipse([x - 8, y - 5, x + 6, y + 5], fill=(40, 38, 52, 255), outline=INK)
    d.ellipse([x - 4, y - 3, x + 2, y + 1], fill=(20, 16, 28, 255))
save("junk_1", grime(im, 22, n=7))

im, d = new(62, 50)                                      # rubbish bags and a box
d.rectangle([34, 16, 58, 42], fill=(146, 112, 78, 255), outline=INK)
poly(d, [(34, 16), (28, 9), (44, 8), (46, 16)], (172, 138, 98, 255))
d.line([(46, 16), (46, 42)], fill=(108, 82, 60, 255), width=3)
for x, y, rx, ry in ((18, 34, 15, 13), (32, 40, 12, 9), (12, 41, 9, 8)):
    d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=(48, 46, 62, 255), outline=INK)
    d.arc([x - rx + 3, y - ry + 3, x + rx - 5, y + 2], 190, 280, fill=(128, 128, 156, 255))
    d.line([(x, y - ry), (x + 3, y - ry - 5)], fill=(128, 128, 156, 255), width=2)
save("junk_2", grime(im, 23, n=4))

# ---- oil drum (the camp fire) ------------------------------------------------------------------
im, d = new(30, 40)
d.rectangle([3, 7, 26, 37], fill=(118, 60, 48, 255), outline=INK)
d.rectangle([5, 8, 10, 36], fill=(150, 82, 62, 255))
d.rectangle([20, 8, 25, 36], fill=(88, 44, 40, 255))
for y in (15, 27):
    d.rectangle([3, y, 26, y + 2], fill=(66, 34, 34, 255))
d.ellipse([3, 34, 26, 39], fill=(88, 44, 40, 255), outline=INK)
d.ellipse([3, 2, 26, 12], fill=(150, 90, 70, 255), outline=INK)
d.ellipse([6, 4, 23, 10], fill=(30, 16, 20, 255))
for x, y in ((9, 21), (17, 22), (13, 31)):
    d.ellipse([x, y, x + 3, y + 3], fill=(255, 150, 60, 255))
save("drum", grime(im, 31, rust=True, n=8))

# ---- fences: 42 px pieces that tile ------------------------------------------------------------
im, d = new(42, 44)                                      # chain-link, seen face on
for x in range(-42, 84, 7):
    d.line([(x, 8), (x + 34, 42)], fill=(108, 114, 136, 255))
    d.line([(x, 42), (x + 34, 8)], fill=(108, 114, 136, 255))
d.rectangle([0, 6, 41, 8], fill=(154, 160, 182, 255))
d.line([(0, 9), (41, 9)], fill=INK)
d.line([(0, 41), (41, 41)], fill=(84, 90, 112, 255))
d.rectangle([0, 2, 4, 43], fill=(132, 138, 160, 255), outline=INK)
save("chainlink", im)

# corrugated sheets and barred gate leaves, the same 42 px width as the chain-link
for k, (base, hi, seed) in enumerate((((112, 118, 136), 1.3, 41), ((126, 84, 66), 1.22, 43), ((84, 112, 122), 1.25, 47))):
    im, d = new(42, 44)
    top = ((8, 5, 9), (4, 7, 6), (7, 9, 4))[k]
    poly(d, [(0, 43), (0, top[0]), (20, top[1]), (41, top[2]), (41, 43)], base + (255,))
    for x in range(2, 40, 6):
        y = top[0] + (top[2] - top[0]) * x // 41
        d.rectangle([x, y + 2, x + 1, 42], fill=mul(base, hi))
        d.rectangle([x + 3, y + 2, x + 4, 42], fill=mul(base, 0.68))
    for x in (5, 36):
        for y in (14, 36):
            d.point((x, y), fill=(206, 204, 214, 255))
    if k == 0:
        poly(d, [(10, 22), (30, 20), (31, 36), (12, 38)], (96, 70, 62, 255))     # a patch riveted on
    save("sheet_%d" % k, grime(im, seed, rust=True, n=10 if k == 1 else 6))

im, d = new(42, 44)                                      # one gate leaf: tube frame, bars, brace
for x in range(5, 40, 6):
    d.line([(x, 8), (x, 40)], fill=(142, 148, 170, 255), width=2)
    d.polygon([(x - 1, 8), (x, 3), (x + 2, 8)], fill=(190, 192, 208, 255))
d.line([(2, 39), (40, 11)], fill=(120, 80, 66, 255), width=3)
for y in (10, 39):
    d.rectangle([0, y, 41, y + 2], fill=(112, 118, 140, 255), outline=INK)
for x in (0, 39):
    d.rectangle([x, 8, x + 2, 43], fill=(112, 118, 140, 255), outline=INK)
save("gate_leaf", grime(im, 49, rust=True, n=5))

im, d = new(12, 12)                                      # chain and padlock for a shut gate
d.arc([2, 0, 9, 8], 180, 360, fill=(196, 198, 214, 255), width=2)
d.rectangle([1, 5, 10, 11], fill=(196, 160, 82, 255), outline=INK)
d.point((5, 8), fill=INK)
save("padlock", im)

for name, mesh in (("chain_side", True), ("sheet_side", False)):     # a run going away from the viewer
    im, d = new(12, 42)
    if mesh:
        d.rectangle([4, 0, 7, 41], fill=(104, 110, 132, 255))
        for y in range(2, 42, 5):
            d.line([(3, y), (8, y + 4)], fill=(154, 160, 182, 255))
            d.line([(8, y), (3, y + 4)], fill=(84, 90, 112, 255))
    else:
        d.rectangle([3, 0, 8, 41], fill=(112, 118, 136, 255))
        d.line([(2, 0), (2, 41)], fill=INK)
        d.line([(9, 0), (9, 41)], fill=INK)
        for y in range(0, 42, 7):
            d.rectangle([3, y, 8, y + 2], fill=(150, 154, 172, 255))
            d.line([(3, y + 4), (8, y + 4)], fill=(120, 80, 66, 255))
    save(name, im)

im, d = new(14, 52)                                      # steel post (gates, panel joints)
d.rectangle([4, 6, 9, 50], fill=(112, 118, 140, 255), outline=INK)
d.line([(5, 8), (5, 48)], fill=(176, 182, 204, 255))
d.ellipse([3, 2, 10, 8], fill=(150, 156, 178, 255), outline=INK)
for y in (44, 38):
    d.ellipse([0, y, 13, y + 8], fill=(40, 38, 52, 255), outline=INK)   # tyres round the foot
save("post", im)
if os.path.exists(OUT + "pallet.png"):
    os.remove(OUT + "pallet.png")
    if os.path.exists(OUT + "pallet.png.import"):
        os.remove(OUT + "pallet.png.import")
print("ok", sorted(os.listdir(OUT)))

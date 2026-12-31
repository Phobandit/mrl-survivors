"""Park parts drawn pixel by pixel at game size, where painting over gives mushy lines: swing set, restroom windows."""
import math
import numpy as np
from PIL import Image, ImageDraw

INK = (20, 12, 26, 255)
RED = ((70, 28, 42, 255), (124, 48, 54, 255), (170, 78, 72, 255), (206, 118, 100, 255))  # shadow, mid, light, glint
RUST = [(112, 70, 48, 255), (142, 92, 58, 255), (84, 48, 40, 255)]
STEEL = ((62, 66, 86, 255), (128, 136, 158, 255), (196, 204, 220, 255))
WOOD = ((66, 42, 42, 255), (108, 76, 62, 255), (150, 112, 82, 255), (184, 146, 104, 255))

def pipe(d, a, b, w, ramp=RED):
    """A round tube lit from the upper left: outline, shadow side, body, highlight."""
    (x0, y0), (x1, y1) = a, b
    n = math.hypot(x1 - x0, y1 - y0)
    px, py = -(y1 - y0) / n, (x1 - x0) / n
    if px + py > 0:
        px, py = -px, -py  # (px, py) points towards the light
    def line(off, width, col):
        d.line([(x0 + px * off, y0 + py * off), (x1 + px * off, y1 + py * off)], fill=col, width=width)
    line(0, w + 2, INK)
    line(0, w, ramp[1])
    line(-w * 0.30, max(2, w // 3), ramp[0])
    line(w * 0.22, max(2, w // 3), ramp[2])
    line(w * 0.30, 1, ramp[3])

def joint(d, x, y, r=5):
    d.ellipse([x - r, y - r, x + r, y + r], fill=RED[1], outline=INK)
    d.arc([x - r + 2, y - r + 2, x + r - 2, y + r - 2], 180, 300, fill=RED[3])
    d.rectangle([x - 1, y - 1, x, y], fill=STEEL[2])

def chain(d, a, b):
    """Interlocked links: face-on ovals alternating with edge-on bars."""
    (x0, y0), (x1, y1) = a, b
    n = math.hypot(x1 - x0, y1 - y0)
    for i in range(int(n // 4) + 1):
        t = min(1.0, i * 4 / n)
        x, y = round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t)
        if i % 2 == 0:
            d.ellipse([x - 2, y - 3, x + 2, y + 3], outline=STEEL[1])
            d.point((x - 2, y - 1), fill=STEEL[2]); d.point((x + 2, y + 1), fill=STEEL[0])
        else:
            d.line([(x, y - 2), (x, y + 2)], fill=STEEL[2], width=1)
            d.line([(x + 1, y - 2), (x + 1, y + 2)], fill=STEEL[0], width=1)

def plank(d, pts, lip=5):
    """A wooden seat: top face (quad: back-left, back-right, front-right, front-left) plus its front edge."""
    bl, br, fr, fl = pts
    d.polygon([fl, fr, (fr[0], fr[1] + lip), (fl[0], fl[1] + lip)], fill=WOOD[1], outline=INK)
    d.polygon(pts, fill=WOOD[2], outline=INK)
    d.line([(bl[0] + 1, bl[1] + 1), (br[0] - 1, br[1] + 1)], fill=WOOD[3])
    mid = lambda p, q: ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
    d.line([mid(bl, fl), mid(br, fr)], fill=WOOD[1])
    for p in (mid(bl, fl), mid(br, fr)):
        x = p[0] + (4 if p[0] < (bl[0] + br[0]) / 2 else -4)
        d.rectangle([x - 1, p[1] - 1, x + 1, p[1] + 1], fill=STEEL[2], outline=INK)

def swing():
    im = Image.new("RGBA", (232, 158))
    d = ImageDraw.Draw(im)
    L, R, top = 34, 198, 18
    for x in (L, R):  # back legs first: they stand higher on screen
        pipe(d, (x, top), (x + 24, 130), 7, (RED[0], (94, 38, 50, 255), RED[1], RED[2]))
    pipe(d, (L - 8, top), (R + 8, top), 10)
    for x in (L, R):
        pipe(d, (x, top), (x - 24, 150), 9)
        pipe(d, (x - 13, 92), (x + 14, 84), 4)        # brace
        joint(d, x, top, 7)
        for fx, fy in ((x - 24, 150), (x + 24, 130)):  # concrete footings
            d.ellipse([fx - 8, fy - 2, fx + 8, fy + 6], fill=(92, 92, 108, 255), outline=INK)
            d.line([(fx - 5, fy), (fx + 2, fy)], fill=(140, 140, 156, 255))
    for x in (62, 94, 132, 164):                       # hanger clamps
        d.rectangle([x - 3, top - 7, x + 3, top + 7], fill=STEEL[0], outline=INK)
        d.line([(x - 2, top - 5), (x - 2, top + 4)], fill=STEEL[2])
    # left seat: whole
    chain(d, (62, top + 8), (63, 108)); chain(d, (94, top + 8), (93, 108))
    plank(d, [(60, 106), (98, 106), (101, 115), (57, 115)])
    # right seat: one chain snapped, the seat hangs crooked
    chain(d, (132, top + 8), (134, 100))
    chain(d, (164, top + 8), (165, 62)); d.line([(165, 64), (168, 70)], fill=STEEL[1])
    plank(d, [(132, 98), (158, 126), (152, 132), (126, 104)], 4)
    r = np.random.default_rng(8)
    a = np.array(im)
    red = (a[..., 3] > 0) & (a[..., 0].astype(int) - a[..., 2] > 24) & (a[..., 0] < 190)
    ys, xs = np.nonzero(red)
    for i in r.integers(0, len(xs), 26):               # rust patches
        for _ in range(int(r.integers(5, 16))):
            x, y = int(xs[i] + r.normal(0, 1.6)), int(ys[i] + r.normal(0, 1.6))
            if 0 <= x < 232 and 0 <= y < 158 and red[y, x]:
                a[y, x] = RUST[int(r.integers(0, 3))]
    a[..., :3] = (a[..., :3] * np.array([0.82, 0.83, 0.90])).astype(np.uint8)  # sit in the moonlight
    return Image.fromarray(a)

def restroom_windows(im):
    """Two lit, barred windows and a wall lantern between the doors (coordinates fit the 196 px restroom)."""
    im = im.copy()
    w = im.width
    wall = im.crop((w // 2 - 36, 132, w // 2 + 36, 171))
    im.paste(wall, (w // 2 - 36, 93), wall)              # same course spacing: the old window disappears
    d = ImageDraw.Draw(im)
    frame, frame_hi, frame_lo = (170, 176, 194, 255), (214, 218, 232, 255), (92, 96, 118, 255)
    for k, x in enumerate((w // 2 - 39, w // 2 + 7)):
        y, ww, hh = 100, 32, 38
        d.rectangle([x - 3, y - 8, x + ww + 2, y - 2], fill=(150, 156, 174, 255), outline=INK)      # lintel
        d.line([(x - 2, y - 7), (x + ww + 1, y - 7)], fill=frame_hi)
        d.rectangle([x - 1, y - 1, x + ww, y + hh], fill=frame, outline=INK)
        d.line([(x, y), (x + ww - 1, y)], fill=frame_hi); d.line([(x, y), (x, y + hh - 1)], fill=frame_hi)
        gx0, gy0, gx1, gy1 = x + 3, y + 3, x + ww - 4, y + hh - 4
        for yy in range(gy0, gy1 + 1):                    # warm light inside, brightest low down
            t = (yy - gy0) / (gy1 - gy0)
            c = (int(150 + 100 * t), int(96 + 92 * t), int(70 + 40 * t), 255)
            d.line([(gx0, yy), (gx1, yy)], fill=c)
        d.line([(gx0, gy1), (gx0 + 11, gy0)], fill=(255, 226, 170, 255))                           # glass reflections
        d.line([(gx0 + 4, gy1), (gx0 + 15, gy0)], fill=(246, 208, 150, 255))
        d.rectangle([gx0 - 1, gy0 - 1, gx1 + 1, gy1 + 1], outline=frame_lo)
        for bx in (gx0 + 6, gx0 + 12, gx0 + 19):          # bars
            d.line([(bx, gy0), (bx, gy1)], fill=(52, 40, 52, 255), width=2)
        d.rectangle([gx0, y + 15, gx1, y + 17], fill=(52, 40, 52, 255))
        d.rectangle([x - 4, y + hh + 1, x + ww + 3, y + hh + 5], fill=frame, outline=INK)          # sill
        d.line([(x - 3, y + hh + 2), (x + ww + 2, y + hh + 2)], fill=frame_hi)
        d.line([(x - 2, y + hh + 6), (x + ww + 1, y + hh + 6)], fill=(44, 40, 60, 255), width=2)
        if k == 1:                                        # one pane smashed
            d.polygon([(gx1 - 9, gy1), (gx1 - 6, gy1 - 8), (gx1 - 3, gy1 - 5), (gx1, gy1 - 13), (gx1, gy1)], fill=(34, 24, 40, 255))
            d.line([(gx1 - 6, gy1 - 8), (gx1 - 12, gy1 - 14)], fill=(255, 236, 200, 255))
    cx = w // 2                                           # wall lantern
    d.rectangle([cx - 1, 66, cx + 1, 72], fill=INK)
    d.polygon([(cx - 8, 76), (cx - 4, 71), (cx + 4, 71), (cx + 8, 76)], fill=(70, 66, 86, 255), outline=INK)
    d.polygon([(cx - 6, 77), (cx + 6, 77), (cx + 4, 87), (cx - 4, 87)], fill=(255, 214, 138, 255), outline=INK)
    d.rectangle([cx - 2, 79, cx + 1, 84], fill=(255, 244, 206, 255))
    d.rectangle([cx - 3, 88, cx + 3, 90], fill=(70, 66, 86, 255), outline=INK)
    return im

BLUE = ((34, 48, 84, 255), (58, 86, 132, 255), (90, 124, 170, 255), (140, 172, 206, 255))

def weathered(im, seed, patches):
    """Rust on the red paint, then the same moonlight dim as the swings."""
    r = np.random.default_rng(seed)
    a = np.array(im)
    red = (a[..., 3] > 0) & (a[..., 0].astype(int) - a[..., 2] > 24) & (a[..., 0] < 190) & (a[..., 1] < 80)
    ys, xs = np.nonzero(red)
    for i in r.integers(0, len(xs), patches):
        for _ in range(int(r.integers(5, 16))):
            x, y = int(xs[i] + r.normal(0, 1.6)), int(ys[i] + r.normal(0, 1.6))
            if 0 <= x < im.width and 0 <= y < im.height and red[y, x]:
                a[y, x] = RUST[int(r.integers(0, 3))]
    a[..., :3] = (a[..., :3] * np.array([0.82, 0.83, 0.90])).astype(np.uint8)
    return Image.fromarray(a)

def slide():
    im = Image.new("RGBA", (150, 146))
    d = ImageDraw.Draw(im)
    # ladder: two rails leaning back, treads with a lit top
    for y in range(130, 52, -13):
        t = (138 - y) / 90
        x0, x1 = int(12 + 10 * t), int(40 + 10 * t)
        d.rectangle([x0, y, x1, y + 3], fill=STEEL[1], outline=INK)
        d.line([(x0 + 1, y + 1), (x1 - 1, y + 1)], fill=STEEL[2])
    pipe(d, (11, 140), (23, 30), 6); pipe(d, (41, 140), (53, 30), 6)
    pipe(d, (76, 52), (76, 134), 6, ((44, 40, 60, 255), STEEL[0], STEEL[1], STEEL[2]))  # support leg
    # chute: far wall, polished bed, near wall, curled lip
    bed = [(52, 46), (68, 46), (128, 120), (146, 122), (146, 134), (120, 134), (112, 128), (50, 58)]
    d.polygon(bed, fill=STEEL[1], outline=INK)
    d.polygon([(58, 49), (66, 49), (124, 122), (142, 126), (124, 128), (117, 124)], fill=STEEL[2])
    d.line([(62, 52), (118, 121)], fill=(230, 238, 250, 255), width=2)
    pipe(d, (68, 45), (129, 119), 4, BLUE); pipe(d, (129, 120), (147, 122), 4, BLUE)
    pipe(d, (50, 58), (113, 129), 5, BLUE); pipe(d, (113, 130), (145, 133), 5, BLUE)
    # platform and guard hoop
    d.polygon([(20, 46), (54, 42), (64, 50), (30, 55)], fill=BLUE[2], outline=INK)
    d.polygon([(30, 55), (64, 50), (64, 56), (30, 61)], fill=BLUE[1], outline=INK)
    d.line([(22, 46), (53, 43)], fill=BLUE[3])
    for x, y in ((24, 46), (54, 43)):
        pipe(d, (x, y), (x, y - 26), 5)
    pipe(d, (24, 20), (33, 10), 5); pipe(d, (33, 10), (45, 9), 5); pipe(d, (45, 9), (54, 17), 5)
    for fx, fy in ((11, 140), (41, 140), (76, 134)):
        d.ellipse([fx - 7, fy - 2, fx + 7, fy + 5], fill=(92, 92, 108, 255), outline=INK)
    return weathered(im, 21, 14)

def seesaw():
    im = Image.new("RGBA", (156, 76))
    d = ImageDraw.Draw(im)
    green, green_hi, green_lo = (66, 112, 84, 255), (104, 154, 112, 255), (40, 72, 62, 255)
    d.polygon([(68, 70), (78, 40), (90, 70)], fill=(78, 80, 100, 255), outline=INK)   # pivot
    d.line([(78, 43), (71, 68)], fill=(140, 146, 166, 255))
    d.polygon([(8, 62), (142, 24), (148, 32), (14, 70)], fill=green, outline=INK)     # plank top
    d.polygon([(14, 70), (148, 32), (148, 37), (14, 75)], fill=green_lo, outline=INK) # plank edge
    d.line([(10, 62), (141, 25)], fill=green_hi)
    for x in (44, 104):                                                               # worn paint, bare wood
        y = 62 - (x - 8) * 38 / 134 + 4
        d.line([(x, y), (x + 9, y - 3)], fill=WOOD[2], width=2)
    d.ellipse([74, 41, 82, 49], fill=STEEL[1], outline=INK)
    for x, y in ((26, 62), (126, 34)):                                                # seats and handles
        d.polygon([(x - 11, y + 1), (x + 8, y - 5), (x + 12, y), (x - 7, y + 6)], fill=RED[1], outline=INK)
        d.line([(x - 9, y + 1), (x + 8, y - 4)], fill=RED[3])
        hx = x + (20 if x < 78 else -20)
        hy = 62 - (hx - 8) * 38 / 134
        pipe(d, (hx, hy + 2), (hx, hy - 17), 4, ((44, 40, 60, 255), STEEL[0], STEEL[1], STEEL[2]))
        pipe(d, (hx - 8, hy - 17), (hx + 8, hy - 17), 4, ((44, 40, 60, 255), STEEL[0], STEEL[1], STEEL[2]))
    return weathered(im, 5, 6)

def restroom_doors(im):
    """Two steel doors in frames: left shut, right standing ajar with light behind it (for the 318x198 restroom)."""
    im = im.copy()
    d = ImageDraw.Draw(im)
    jamb, jamb_hi = (150, 156, 176, 255), (204, 208, 224, 255)
    doors = ((55, (40, 62, 96, 255), (60, 88, 124, 255), (90, 120, 154, 255), False),
             (208, (80, 40, 66, 255), (112, 58, 86, 255), (146, 86, 110, 255), True))
    r = np.random.default_rng(31)
    for x, lo, mid, hi, ajar in doors:
        x1, y0, y1 = x + 54, 99, 191
        d.rectangle([x, y0, x1, y1], fill=jamb, outline=INK)                                    # frame
        d.line([(x + 1, y0 + 1), (x1 - 1, y0 + 1)], fill=jamb_hi); d.line([(x + 1, y0 + 1), (x + 1, y1 - 1)], fill=jamb_hi)
        ix0, iy0, ix1 = x + 5, y0 + 5, x1 - 5
        d.rectangle([ix0 - 1, iy0 - 1, ix1 + 1, y1], fill=INK)
        leaf = ix1
        if ajar:                                                                                # warm gap on the latch side
            leaf = ix1 - 7
            for gx in range(leaf + 1, ix1 + 1):
                t = (gx - leaf) / (ix1 - leaf)
                d.line([(gx, iy0), (gx, y1 - 1)], fill=(int(120 + 130 * t), int(78 + 110 * t), int(52 + 60 * t), 255))
        d.rectangle([ix0, iy0, leaf, y1 - 1], fill=mid)
        d.line([(ix0, iy0), (leaf, iy0)], fill=hi); d.line([(ix0, iy0), (ix0, y1 - 1)], fill=hi)
        d.line([(leaf, iy0), (leaf, y1 - 1)], fill=lo, width=2)
        px0, px1 = ix0 + 6, leaf - 6
        d.rectangle([px0, iy0 + 7, px1, iy0 + 27], fill=lo)                                     # frosted pane
        d.rectangle([px0 + 2, iy0 + 9, px1 - 2, iy0 + 25], fill=(120, 140, 164, 255))
        d.line([(px0 + 4, iy0 + 23), (px0 + 14, iy0 + 11)], fill=(186, 204, 222, 255), width=2)
        d.line([((px0 + px1) // 2, iy0 + 9), ((px0 + px1) // 2, iy0 + 25)], fill=lo, width=2)
        d.rectangle([px0, iy0 + 33, px1, iy0 + 55], outline=lo)                                 # raised panel
        d.line([(px0 + 1, iy0 + 54), (px1, iy0 + 54)], fill=hi); d.line([(px1 - 1, iy0 + 34), (px1 - 1, iy0 + 54)], fill=hi)
        for vy in range(iy0 + 61, iy0 + 73, 4):                                                 # louvres
            d.line([(px0 + 3, vy), (px1 - 3, vy)], fill=INK)
            d.line([(px0 + 3, vy + 1), (px1 - 3, vy + 1)], fill=hi)
        d.rectangle([ix0 + 2, y1 - 9, leaf - 3, y1 - 2], fill=(108, 114, 136, 255), outline=INK)  # kick plate
        d.line([(ix0 + 3, y1 - 8), (leaf - 4, y1 - 8)], fill=(170, 176, 196, 255))
        for hy in (iy0 + 9, iy0 + 40, iy0 + 70):                                                # hinges
            d.rectangle([ix0 - 2, hy, ix0 + 1, hy + 7], fill=STEEL[1], outline=INK)
        hx = leaf - 8                                                                           # plate and lever
        d.rectangle([hx, iy0 + 40, hx + 4, iy0 + 52], fill=STEEL[1], outline=INK)
        d.rectangle([hx - 7, iy0 + 42, hx + 2, iy0 + 45], fill=STEEL[2], outline=INK)
        d.point((hx + 2, iy0 + 49), fill=INK)
        for _ in range(16):                                                                     # scuffs and rust, low down
            sx, sy = int(r.integers(ix0 + 2, leaf - 3)), int(y1 - 3 - abs(r.normal(0, 16)))
            d.line([(sx, sy), (sx + int(r.integers(0, 3)), sy - int(r.integers(0, 2)))], fill=RUST[int(r.integers(0, 3))])
        d.rectangle([x - 3, y1, x1 + 3, y1 + 4], fill=(96, 98, 116, 255), outline=INK)          # step
        d.line([(x - 2, y1 + 1), (x1 + 2, y1 + 1)], fill=(160, 164, 182, 255))
    return im

def bicycle():
    im = Image.new("RGBA", (116, 76))
    d = ImageDraw.Draw(im)
    rear, front, crank = (27, 49), (88, 49), (54, 51)
    dark = ((44, 40, 60, 255), STEEL[0], STEEL[1], STEEL[2])
    paint = ((96, 30, 44, 255), (172, 52, 58, 255), (222, 96, 80, 255), (244, 156, 128, 255))
    for cx, cy in (rear, front):
        for k in range(10):
            a = k * math.pi / 5 + 0.3
            d.line([(cx, cy), (cx + 19 * math.cos(a), cy + 19 * math.sin(a))], fill=STEEL[1])
        d.ellipse([cx - 23, cy - 23, cx + 23, cy + 23], outline=INK, width=6)                   # tyre
        d.arc([cx - 22, cy - 22, cx + 22, cy + 22], 170, 290, fill=(92, 92, 112, 255), width=2)
        d.ellipse([cx - 18, cy - 18, cx + 18, cy + 18], outline=STEEL[2], width=1)              # rim
        d.arc([cx - 26, cy - 26, cx + 26, cy + 26], 205, 335, fill=INK, width=4)                # mudguard
        d.arc([cx - 25, cy - 25, cx + 25, cy + 25], 208, 332, fill=paint[1], width=2)
    d.line([(rear[0], rear[1] - 3), (crank[0], crank[1] - 7)], fill=STEEL[0])                   # chain
    d.line([(rear[0], rear[1] + 3), (crank[0], crank[1] + 7)], fill=STEEL[0])
    saddle, head_top, head_low = (44, 23), (76, 22), (79, 33)
    for a, b in ((rear, crank), (rear, (46, 29)), (crank, (46, 29)), ((46, 29), head_top), (crank, head_low), (head_top, head_low)):
        pipe(d, a, b, 4, paint)
    pipe(d, head_low, front, 4, dark)                                                           # fork
    pipe(d, (46, 29), saddle, 3, dark)
    d.polygon([(35, 19), (50, 19), (53, 22), (44, 25), (36, 23)], fill=WOOD[1], outline=INK)    # saddle
    d.line([(37, 20), (50, 20)], fill=WOOD[3])
    pipe(d, head_top, (73, 12), 3, dark); pipe(d, (73, 12), (65, 11), 3, dark)                  # handlebar
    d.rectangle([60, 9, 66, 13], fill=WOOD[0], outline=INK)
    d.polygon([(82, 13), (108, 13), (104, 29), (86, 29)], fill=WOOD[2], outline=INK)            # wicker basket
    for bx in range(87, 106, 5):
        d.line([(bx, 15), (bx - 1, 28)], fill=WOOD[0])
    for by in (18, 23):
        d.line([(85, by), (106, by)], fill=WOOD[1])
    d.line([(82, 13), (108, 13)], fill=WOOD[3], width=2)
    pipe(d, (86, 27), (78, 27), 2, dark)
    d.ellipse([crank[0] - 8, crank[1] - 8, crank[0] + 8, crank[1] + 8], outline=STEEL[2], width=2)
    pipe(d, crank, (61, 62), 2, dark)
    d.rectangle([57, 62, 66, 65], fill=STEEL[1], outline=INK)                                   # pedal
    pipe(d, (47, 54), (40, 72), 2, dark)                                                        # kickstand
    for c in (rear, front, crank):
        d.ellipse([c[0] - 3, c[1] - 3, c[0] + 3, c[1] + 3], fill=STEEL[1], outline=INK)
    return weathered(im, 12, 5)

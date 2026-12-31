"""Paints Vixen's face decal, laid over her head from the front by vixen.py.
The canvas is 30 x 30 model units (x -15..15, z 82.5..112.5) at 40 px a unit.
python -I tools/char3d/face_paint.py"""
import os
from PIL import Image, ImageDraw, ImageFilter

S = 2                                   # supersample
im = Image.new("RGBA", (1200 * S, 1200 * S), (0, 0, 0, 0))

def layer(blur=0):
    class L:
        def __enter__(s):
            s.im = Image.new("RGBA", im.size, (0, 0, 0, 0)); return ImageDraw.Draw(s.im)
        def __exit__(s, *a):
            im.alpha_composite(s.im.convert("RGBa").filter(ImageFilter.GaussianBlur(blur * S)).convert("RGBA") if blur else s.im)   # premultiplied: no grey halo
    return L()

def curve(pts, n=64):
    P = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    for i in range(1, len(P) - 2):
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * (2 * P[i][j] + (-P[i - 1][j] + P[i + 1][j]) * t + (2 * P[i - 1][j] - 5 * P[i][j] + 4 * P[i + 1][j] - P[i + 2][j]) * t * t
                                    + (-P[i - 1][j] + 3 * P[i][j] - 3 * P[i + 1][j] + P[i + 2][j]) * t ** 3) * S for j in range(2)))
    out.append((pts[-1][0] * S, pts[-1][1] * S))
    return out

def stroke(d, pts, widths, colour):
    path = curve(pts)
    for i, p in enumerate(path):
        f = i / (len(path) - 1) * (len(widths) - 1)
        a = int(f); b = min(a + 1, len(widths) - 1)
        r = (widths[a] + (widths[b] - widths[a]) * (f - a)) * S / 2
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=colour)

def oval(d, c, rx, ry, colour):
    d.ellipse([(c[0] - rx) * S, (c[1] - ry) * S, (c[0] + rx) * S, (c[1] + ry) * S], fill=colour)

SIDES = (-1, 1)
m = lambda s, pts: [(600 + s * x, y) for x, y in pts]

with layer(26) as d:                     # blush
    for s in SIDES:
        oval(d, (600 + s * 160, 652), 78, 38, (246, 104, 134, 205))
with layer(12) as d:                     # red eye shadow: over the lids and out past the corners
    for s in SIDES:
        oval(d, (600 + s * 145, 566), 90, 40, (232, 74, 92, 225))
        oval(d, (600 + s * 205, 570), 40, 40, (196, 40, 66, 235))
        oval(d, (600 + s * 140, 628), 68, 16, (232, 84, 96, 190))

# eyes, nose and mouth measured off the doll head's front photo
for s in SIDES:
    upper = m(s, [(74, 612), (108, 594), (164, 586), (214, 584), (240, 572)])        # heavy, half-closed lids like the doll's
    lower = m(s, [(240, 572), (206, 605), (160, 617), (112, 618), (74, 612)])
    mask = Image.new("L", im.size, 0); ImageDraw.Draw(mask).polygon(curve(upper) + curve(lower), fill=255)
    eye = Image.new("RGBA", im.size, (244, 232, 236, 255)); d = ImageDraw.Draw(eye)
    cx = 600 + s * 148
    oval(d, (cx, 594), 43, 38, (84, 44, 90, 255))
    oval(d, (cx, 600), 34, 27, (158, 110, 158, 255))
    oval(d, (cx, 612), 26, 13, (206, 152, 190, 255))
    oval(d, (cx, 592), 14, 18, (36, 14, 40, 255))
    oval(d, (cx - 18, 586), 9, 7, (255, 255, 255, 255))
    im.paste(eye, (0, 0), mask)
    with layer() as d:
        stroke(d, m(s, [(70, 616), (104, 594), (164, 583), (214, 581), (244, 569), (264, 553)]), [7, 18, 27, 26, 15, 2], (34, 10, 28, 255))
        stroke(d, m(s, [(92, 572), (158, 558), (224, 562)]), [2, 5, 2], (150, 46, 62, 235))                              # lid crease
        for x0, y0, x1, y1 in ((170, 580, 190, 556), (200, 581, 230, 562), (230, 576, 262, 568), (140, 584, 150, 562)):
            stroke(d, m(s, [(x0, y0), ((x0 + x1) // 2 + 3, (y0 + y1) // 2), (x1, y1)]), [8, 5, 1], (34, 10, 28, 255))   # long lashes
        stroke(d, m(s, [(92, 622), (150, 626), (206, 610), (236, 584)]), [3, 9, 11, 3], (226, 40, 46, 255))              # red liner
        stroke(d, m(s, [(100, 546), (158, 534), (228, 540)]), [3, 6, 2], (226, 84, 92, 220))
        stroke(d, m(s, [(62, 520), (128, 496), (212, 500)]), [2, 6, 2], (186, 108, 170, 255))                            # thin brow
        stroke(d, m(s, [(60, 540), (78, 530), (98, 530)]), [6, 15, 6], (234, 98, 66, 255))                               # the orange brow mark

# nose and mouth, placed against the eyes as on the doll: corners high (level with the nose), short philtrum, open lower mouth
face, im = im, Image.new("RGBA", im.size, (0, 0, 0, 0))       # drawn apart, then sized to the doll's proportions
with layer(9) as d:
    oval(d, (600, 728), 44, 30, (240, 150, 150, 100))
LINE = (52, 18, 26, 255)
LIFT = 14                               # the lips sit this far up, to meet the crease in the muzzle (the nose stays put)
with layer() as d:
    d.polygon(curve([(561, 697), (600, 688), (639, 697)]) + curve([(639, 697), (624, 721), (600, 743), (576, 721), (561, 697)]), fill=(136, 74, 64, 255))
    stroke(d, [(564, 701), (578, 722), (600, 742), (622, 722), (636, 701)], [2, 4, 7, 4, 2], LINE)
    oval(d, (589, 700), 11, 5, (224, 158, 140, 255))
    stroke(d, [(600, 740), (600, 776 - LIFT)], [7, 6], LINE)
    up = lambda pts: [(x, y - LIFT) for x, y in pts]
    for s in SIDES:
        stroke(d, up(m(s, [(0, 776), (26, 794), (52, 793), (82, 778), (108, 759), (127, 741), (141, 728)])), [6, 8, 9, 9, 8, 7, 3], LINE)
        stroke(d, up(m(s, [(137, 724), (146, 732)])), [6, 2], LINE)                                       # the little tick at the corner

SX, SY, AX, AY = 0.88, 0.86, 600 * S, 688 * S
im = im.convert("RGBa").transform(im.size, Image.AFFINE, (1 / SX, 0, AX - AX / SX, 0, 1 / SY, AY - AY / SY), Image.BICUBIC).convert("RGBA")
face.alpha_composite(im); im = face

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "vixen_face.png")
im.resize((1200, 1200), Image.LANCZOS).save(out)

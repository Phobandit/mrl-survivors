"""Two-handed axe variants as toon models, for picking the great-axe design.
blender -b --factory-startup -P tools/fx_art/blender_axes.py -- <out_dir>
Shapes are written in the haft's own frame: u runs from the butt to the top, v out towards the main blade."""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "stage_art")); sys.dont_write_bytecode = True
import bmesh
from mathutils import Matrix
import blib as B

OUT = sys.argv[sys.argv.index("--") + 1]
W, H = 80, 76
ANG = math.radians(42)
U0 = (-25.0, 8.0)  # the butt of the haft
HU = 52.0          # where the head sits along the haft
M = {}


def P(u, v):
    return (U0[0] + u * math.cos(ANG) - v * math.sin(ANG), U0[1] + u * math.sin(ANG) + v * math.cos(ANG))


def start():
    B.reset()
    B.ELEV = math.radians(12)
    for key, ramp in {
        "iron": [(34, 30, 58), (58, 58, 94), (92, 100, 140), (150, 164, 202)],
        "edge": [(128, 138, 180), (180, 194, 226), (222, 232, 252), (255, 255, 255)],
        "wood": [(52, 28, 38), (92, 54, 50), (138, 88, 64), (180, 128, 86)],
        "red": [(84, 18, 48), (146, 30, 60), (214, 62, 76), (255, 142, 130)],
        "gold": [(108, 62, 38), (168, 112, 46), (228, 176, 70), (255, 232, 160)],
    }.items():
        M[key] = B.toon(key, ramp)


def rod(u0, v0, u1, v1, r, col, y=0.0):
    a, b = P(u0, v0), P(u1, v1)
    B.tube((a[0], y, a[1]), (b[0], y, b[1]), r, M[col], hull=0.9)


def knob(u, v, r, col, y=0.0):
    x, z = P(u, v)
    B.ball((x, y, z), r, M[col], hull=0.8)


def plate(pts, col, depth=3.4, y=0.0, hull=0.9):
    """A flat shape in the side view, given thickness. pts are (u, v) relative to the head."""
    pts = [P(HU + u, v) for u, v in pts]
    bm = bmesh.new()
    front = [bm.verts.new((x, y - depth / 2, z)) for x, z in pts]
    back = [bm.verts.new((x, y + depth / 2, z)) for x, z in pts]
    bm.faces.new(front); bm.faces.new(back[::-1])
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((front[j], front[i], back[i], back[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(0.9, depth * 0.3), segments=1, affect="EDGES", clamp_overlap=True)
    B.add("plate", bm, M[col], None, Matrix(), hull, smooth=False)


def smooth(pts, n=5):
    """Catmull-Rom through the points, so cutting edges are curves."""
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * (2 * p1[c] + (p2[c] - p0[c]) * t + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * t * t
                                    + (3 * p1[c] - p0[c] - 3 * p2[c] + p3[c]) * t ** 3) for c in (0, 1)))
    return out + [pts[-1]]


def blade(edge, back, centre, band=0.3, col="iron"):
    """A head: `edge` is the cutting curve (top tip to bottom tip), `back` the outline from the bottom tip round to the top tip.
    The sharpened band along the edge is a brighter strip pulled towards `centre`."""
    e = smooth(edge)
    plate(e + back, col, hull=0.45)  # a thinner hull: the full one spurs out past the sharp tips
    n = len(e) - 1
    inner = []
    for i, p in enumerate(e):
        k = band * math.sin(math.pi * i / n) ** 0.5 if 0 < i < n else 0.0  # the band closes to a point at both tips
        inner.append((p[0] + (centre[0] - p[0]) * k, p[1] + (centre[1] - p[1]) * k))
    plate(e + inner[::-1][1:-1], "edge", depth=1.0, y=-2.4, hull=0)


def haft(top=58.0, r=2.3):
    rod(0, 0, top, 0, r, "wood")
    for a, b in ((3, 14), (24, 33)):  # two grips, one for each hand
        rod(a, 0, b, 0, r + 0.7, "red")
        for u in range(a + 2, b, 3):
            rod(u, 0, u + 0.8, 0, r + 1.0, "iron")
    knob(-1, 0, 3.4, "gold")


def socket(u0=-6, u1=6, r=3.6, col="gold"):
    rod(HU + u0, 0, HU + u1, 0, r, "iron")
    for u in (u0, u1):
        rod(HU + u - 0.9, 0, HU + u + 0.9, 0, r + 0.8, col)


def axe1_dane():
    haft(61)
    blade([(14, 19), (7, 23.5), (-1, 24), (-8, 22), (-14, 17)], [(-6, 10), (-3, 5), (-3, 0), (4, 0), (4, 5), (7, 10)], (0, 6))
    plate([(-3, 0), (-2, -6), (3, -6), (4, 0)], "iron")
    socket(-5, 6, 3.2)


def axe2_bearded():
    haft(61)
    blade([(7, 18), (1, 22), (-8, 22.5), (-17, 19), (-26, 9)], [(-19, 11), (-11, 12), (-6, 8), (-5, 0), (5, 0), (5, 7), (6, 13)], (-3, 9))
    plate([(-4, 0), (-3, -7), (3, -7), (4, 0)], "iron")
    socket(-6, 6)
    knob(HU, 0, 2.0, "red", y=-4)


def axe3_double():
    haft(60)
    for s in (1, -1):
        blade([(u, v * s) for u, v in [(15, 16), (9, 21), (0, 23), (-9, 21), (-15, 16)]],
              [(u, v * s) for u, v in [(-8, 11), (-4, 6), (-4, 0), (4, 0), (4, 6), (8, 11)]], (0, 6 * s))
    plate([(6, -2.6), (17, 0), (6, 2.6)], "edge")
    socket(-7, 7, 4.0)
    knob(HU, 0, 2.6, "red", y=-4.5)


def axe4_bardiche():
    haft(60, 2.4)
    blade([(22, 3), (17, 12), (7, 17.5), (-5, 18.5), (-16, 15), (-23, 8), (-26, 2)],
          [(-19, 0), (-17, 6), (-11, 8.5), (-5, 7.5), (-2, 4), (0, 0), (7, 0), (10, 5), (13, 0)], (-2, 8), band=0.34)
    rod(HU - 23, 0, HU - 18, 0, 3.4, "gold")
    socket(-1, 9, 3.4)


def axe5_poleaxe():
    haft(60)
    blade([(12, 16), (6, 19), (-2, 19.5), (-9, 17), (-13, 13)], [(-5, 8), (-4, 0), (4, 0), (5, 8)], (0, 5))
    plate([(3, 0), (2, -6), (-3, -17), (-2, -7), (-4, 0)], "iron")
    plate([(5, -2.4), (9, -3.2), (21, 0), (9, 3.2), (5, 2.4)], "edge")
    rod(HU - 18, 0, HU - 6, 0, 2.9, "iron")  # langets down the haft
    for u in (-16, -11):
        knob(HU + u, 0, 1.1, "gold", y=-3.6)
    socket(-6, 6)
    knob(HU, 0, 2.0, "red", y=-4)


def axe6_reaver():
    haft(59, 2.6)
    blade([(20, 15), (13, 23), (2, 27), (-10, 25), (-18, 19), (-22, 10)],
          [(-13, 14), (-9, 13), (-10, 9), (-6, 7), (-6, 0), (7, 0), (8, 6), (13, 11)], (0, 7), band=0.3)
    plate([(6, 0), (5, -8), (10, -14), (0, -13), (-6, -9), (-6, 0)], "iron")
    plate([(-7.5, 13), (-2, 17), (4, 14), (-1, 12.5)], "red", depth=1.2, y=-2.6, hull=0.4)  # inlay in the cheek
    plate([(7, -2.6), (16, 0), (7, 2.6)], "edge")
    socket(-8, 8, 4.2)
    knob(HU, 0, 3.0, "red", y=-4.5)


for fn in (axe1_dane, axe2_bearded, axe3_double, axe4_bardiche, axe5_poleaxe, axe6_reaver):
    start()
    fn()
    B.render(OUT, fn.__name__, W, H, 1, None, below=0)

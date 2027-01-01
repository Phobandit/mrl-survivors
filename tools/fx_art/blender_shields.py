"""The notched riot shield as a curved 3D model with a bevelled metal rim and raised emblems, four designs,
rendered large for the repaint (paint_shields.py).
blender -b --factory-startup -P tools/fx_art/blender_shields.py -- <out_dir>"""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "stage_art")); sys.dont_write_bytecode = True
import bmesh
from mathutils import Matrix
import blib as B

OUT = sys.argv[sys.argv.index("--") + 1]
HALF, LOW, TOP, DEPTH = 18.0, 6.0, 62.0, 8.0
BODY = [(-18, 62), (-8, 62), (-5, 58), (5, 58), (8, 62), (18, 62), (18, 26), (0, 6), (-18, 26)]
M = {}


def curve(x):
    return -DEPTH * (1.0 - min(1.0, (x / HALF) ** 2))


def clip(pts, x, keep):
    out = []
    for a, b in zip(pts, pts[1:] + pts[:1]):
        ia, ib = (a[0] - x) * keep >= 0, (b[0] - x) * keep >= 0
        if ia:
            out.append(a)
        if ia != ib:
            t = (x - a[0]) / (b[0] - a[0])
            out.append((x, a[1] + (b[1] - a[1]) * t))
    return out


def drape(pts, mat, lift=0.0):
    """A painted or raised shape lying on the curved face, `lift` proud of it."""
    xs = [p[0] for p in pts]
    lo, hi = min(xs), max(xs)
    n = max(2, int((hi - lo) / 1.2))
    bm = bmesh.new()
    for i in range(n):
        a, b = lo + (hi - lo) * i / n, lo + (hi - lo) * (i + 1) / n
        strip = clip(clip(pts, a, 1), b, -1)
        vs = []
        for x, z in strip:
            v = (x, curve(x) - lift, z)
            if not vs or (v[0], v[2]) != (vs[-1].co.x, vs[-1].co.z):
                vs.append(bm.verts.new(v))
        if len(vs) > 2:
            bm.faces.new(vs)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.01)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.y > 0:
            f.normal_flip()
    return B.add("drape", bm, M[mat], None, Matrix(), 0.0)


def trim(pts, radius, mat, lift=0.0, hull=0.5, closed=True):
    dense = []
    for a, b in zip(pts, pts[1:] + pts[:1]) if closed else zip(pts, pts[1:]):
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 1.5))
        dense += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
    if not closed:
        dense.append(pts[-1])
    B.sweep([(x, curve(x) - lift, z) for x, z in dense], radius, M[mat], hull=hull, closed=closed)


def plate(pts, mat, lift, edge="ink", thick=0.45):
    drape(pts, mat, lift)
    trim(pts, thick, edge, lift, hull=0.0)


def spike(base, tip, mat, forward=0.0):
    """A four-sided blade from a base edge to a point: its facets catch the light like forged metal."""
    (ax, az), (bx, bz) = base
    mx, mz = (ax + bx) / 2, (az + bz) / 2
    y = curve(mx) - forward
    bm = bmesh.new()
    a, b, t = bm.verts.new((ax, y, az)), bm.verts.new((bx, y, bz)), bm.verts.new((tip[0], y - 1.0, tip[1]))
    f, k = bm.verts.new((mx, y - 2.6, mz)), bm.verts.new((mx, y + 1.5, mz))
    for tri in ((a, f, t), (f, b, t), (b, k, t), (k, a, t), (a, b, f), (b, a, k)):
        bm.faces.new(tri)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for edge in ([(ax, y - 0.8, az), (tip[0], y - 1.6, tip[1])], [(bx, y - 0.8, bz), (tip[0], y - 1.6, tip[1])]):
        B.sweep(edge, 0.55, M["ink"], hull=0.0)
    return B.add("spike", bm, M[mat], None, Matrix(), 0.0, smooth=False)


def both(fn, pts, *rest, **kw):
    fn(pts, *rest, **kw)
    fn([(-x, z) for x, z in reversed(pts)], *rest, **kw)


def spikes_both(base, tip, mat):
    spike(base, tip, mat)
    spike([(-x, z) for x, z in base], (-tip[0], tip[1]), mat)


def rivets(spots, mat="steel"):
    for x, z in spots:
        B.ball((x, curve(x) - 1.6, z), 1.15, M[mat], hull=0.35)


def shell(face, rim, studs="steel"):
    drape(BODY, face)
    trim(BODY, 2.6, "ink", -0.8, hull=0.0)
    trim(BODY, 1.9, rim, 0.6, hull=0.0)
    trim([(x * 0.86, 34 + (z - 34) * 0.88) for x, z in BODY], 0.35, "ink", 0.3, hull=0.0)  # the inner panel line
    rivets([(-15, 59), (15, 59), (-15.5, 29), (15.5, 29), (0, 10)], studs)


def eyes(glass, brow):
    both(plate, [(-14.5, 53.5), (-1.5, 47), (-2.5, 42), (-11.5, 44)], "ink", 0.9)
    both(plate, [(-13, 51.5), (-2.8, 46.4), (-3.6, 43.6), (-10.8, 45.2)], glass, 1.5, thick=0.25)
    both(drape, [(-12, 50.2), (-8.5, 48.6), (-10.4, 46.6)], "white", 1.9)
    both(plate, [(-16, 55), (-1, 48.5), (-1.5, 46.5), (-16, 51.8)], brow, 2.2)


def face_design():
    shell("red", "steel")
    spikes_both([(-17, 57), (-10, 62)], (-27, 72), "gold")
    plate([(-2, 57), (2, 57), (0, 45)], "gold", 2.4)
    eyes("gold", "black")
    plate([(-12, 36), (12, 36), (7, 20), (-7, 20)], "ink", 1.0, thick=0.7)
    for i in range(4):
        x = -11 + i * 5.6
        plate([(x, 35), (x + 4.6, 35), (x + 2.3, 28)], "white", 1.7, thick=0.3)
    for i in range(3):
        x = -7 + i * 4.8
        plate([(x, 21), (x + 4.2, 21), (x + 2.1, 27)], "white", 1.7, thick=0.3)
    both(plate, [(-17, 40), (-13, 36), (-9, 22), (-16, 29)], "dred", 1.0, edge="ink")


def star_design():
    shell("white", "black", "gold")
    pts = []
    for i in range(16):
        a = math.tau * i / 16 + math.pi / 2
        r = (19.0 if i % 4 == 0 else 10.0) if i % 2 == 0 else 3.6
        pts.append((math.cos(a) * r * 0.86, 32 + math.sin(a) * r))
    for i in range(16):
        plate([(0, 32), pts[i], pts[(i + 1) % 16]], "black" if i % 2 else "ink", 1.2, edge="ink", thick=0.2)
    plate([(0, 38), (4, 32), (0, 26), (-4, 32)], "red", 2.4, edge="gold", thick=0.7)
    for x in (-11, 0, 11):
        star = []
        for i in range(10):
            a = math.tau * i / 10 + math.pi / 2
            r = 4.4 if i % 2 == 0 else 1.9
            star.append((x + math.cos(a) * r, 52.5 + math.sin(a) * r))
        plate(star, "gold", 1.6)
    plate([(-16, 58.5), (-8.5, 58.5), (-7, 57), (-16, 57)], "red", 1.0)
    plate([(16, 58.5), (8.5, 58.5), (7, 57), (16, 57)], "red", 1.0)


def scourge_design():
    shell("black", "orange", "black")
    for z in (52, 41, 30):
        spikes_both([(-17, z + 5), (-17, z - 3)], (-27, z + 3), "orange")
    spikes_both([(-17, 61), (-9, 62)], (-18, 74), "orange")
    spike([(-6, 12), (6, 12)], (0, -3), "orange")
    plate([(-15, 53), (15, 55), (13, 46), (-13, 44)], "ink", 1.0, thick=0.8)
    plate([(-12.5, 50.5), (12.5, 52.5), (11.5, 49), (-11.5, 47.5)], "orange", 1.6, thick=0.25)
    drape([(-11, 49.8), (-2, 50.6), (-9, 48.4)], "white", 2.1)
    plate([(0, 40), (10, 27), (0, 13), (-10, 27)], "orange", 1.4)
    plate([(0, 35), (5.5, 27), (0, 18.5), (-5.5, 27)], "black", 2.4)
    plate([(0, 30.5), (2.4, 27), (0, 23), (-2.4, 27)], "gold", 3.2)


def flame_design():
    shell("black", "steel")
    spikes_both([(-16, 58), (-8, 62)], (-26, 71), "red")
    flames = [(-17, 27), (-17, 38), (-12, 31), (-10, 44), (-5, 33), (0, 46), (5, 33), (10, 44), (12, 31), (17, 38), (17, 27), (0, 8)]
    for mat, k, lift in (("red", 1.0, 0.9), ("orange", 0.72, 1.4), ("gold", 0.45, 1.9)):
        plate([(x * (0.45 + 0.55 * k) if z > 8 else x, 10 + (z - 10) * (0.35 + 0.65 * k) if z > 27 else 10 + (z - 10) * (0.5 + 0.5 * k)) for x, z in flames], mat, lift)
    eyes("cyan", "steel")
    plate([(-9, 59), (-5, 58), (0, 52), (5, 58), (9, 59), (0, 46)], "gold", 2.6)


for fn in (face_design, star_design, scourge_design, flame_design):
    B.reset()
    B.ELEV = math.radians(8)
    B.SS = 12
    for key, ramp in {
        "red": [(104, 10, 38), (168, 16, 46), (226, 34, 50), (255, 112, 96)],
        "dred": [(60, 8, 32), (104, 10, 38), (150, 18, 46), (196, 40, 58)],
        "black": [(16, 12, 24), (32, 27, 46), (58, 52, 80), (116, 112, 156)],
        "white": [(150, 150, 186), (196, 198, 222), (236, 236, 244), (255, 255, 255)],
        "gold": [(140, 66, 20), (214, 128, 20), (255, 196, 36), (255, 244, 160)],
        "steel": [(62, 62, 96), (112, 118, 154), (176, 186, 214), (248, 250, 255)],
        "orange": [(132, 36, 18), (206, 70, 14), (255, 130, 20), (255, 214, 104)],
        "cyan": [(20, 90, 130), (30, 160, 200), (80, 226, 250), (220, 255, 255)],
        "ink": [(14, 6, 18), (14, 6, 18), (14, 6, 18), (14, 6, 18)],
    }.items():
        M[key] = B.toon(key, ramp)
    fn()
    B.render(OUT, fn.__name__, 60, 86, 1, None, below=6)

"""Deployed and carried things (sentry turret, drone, mine, carried shield) as toon models at game size.
blender -b --factory-startup -P tools/fx_art/blender_objects.py -- <out_dir>"""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "stage_art")); sys.dont_write_bytecode = True
import bmesh
from mathutils import Matrix, Euler
import blib as B

OUT = sys.argv[sys.argv.index("--") + 1]
M = {}


def start(elev):
    B.reset()
    B.ELEV = math.radians(elev)
    for key, ramp in {
        "gun": [(34, 30, 52), (62, 62, 92), (104, 108, 140), (182, 190, 220)],
        "steel": [(74, 72, 110), (126, 134, 170), (184, 196, 224), (240, 246, 255)],
        "mint": [(24, 72, 70), (44, 130, 100), (110, 220, 156), (200, 255, 220)],
        "blue": [(36, 46, 92), (60, 86, 146), (100, 140, 196), (172, 208, 240)],
        "red": [(84, 18, 48), (146, 30, 60), (214, 62, 76), (255, 142, 130)],
        "olive": [(30, 52, 48), (56, 90, 58), (98, 134, 70), (162, 188, 106)],
    }.items():
        M[key] = B.toon(key, ramp)


LIFT = 10  # flat things seen from above reach below z 0, so everything stands this high in the frame


def rod(a, b, r, col):
    B.tube((a[0], a[1], a[2] + LIFT), (b[0], b[1], b[2] + LIFT), r, M[col], hull=0.9)


def ball(c, r, mat, hull=0.9):
    B.ball((c[0], c[1], c[2] + LIFT), r, mat, hull=hull)


def box(c, size, col, rz=0.0, bevel=1.0):
    B.box((c[0], c[1], c[2] + LIFT), size, M[col], rot=Euler((0, 0, rz)), hull=0.9, bevel=bevel)


def plate(pts, col, depth, y=0.0, hull=0.9):
    bm = bmesh.new()
    front = [bm.verts.new((x, y - depth / 2, z)) for x, z in pts]
    back = [bm.verts.new((x, y + depth / 2, z)) for x, z in pts]
    bm.faces.new(front); bm.faces.new(back[::-1])
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((front[j], front[i], back[i], back[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.8, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0, 0, LIFT))
    B.add("plate", bm, M[col], None, Matrix(), hull, smooth=False)


def turret_base():
    for a in (math.radians(-90), math.radians(30), math.radians(150)):
        rod((0, 0, 8), (11 * math.cos(a), 7 * math.sin(a), 1), 1.8, "gun")
        ball((11 * math.cos(a), 7 * math.sin(a), 1.2), 2.2, M["steel"], hull=0.8)
    rod((0, 0, 7), (0, 0, 13), 3.4, "gun")
    rod((0, 0, 11), (0, 0, 13), 5.0, "mint")


def turret_head():  # side view, barrel along +x; the game turns it towards the target
    box((-1, 0, 8), (13, 8, 10), "mint", bevel=2.5)
    box((-8, 0, 8), (4, 9, 7), "gun")
    rod((5, 0, 10), (17, 0, 10), 1.7, "steel")
    rod((5, 0, 6), (17, 0, 6), 1.7, "steel")
    rod((15, 0, 8), (17, 0, 8), 3.4, "gun")
    ball((1, -5, 10), 2.0, M["red"], hull=0.5)


def drone():
    ball((0, 0, 10), 6.5, M["blue"], hull=1.0)
    for s in (-1, 1):
        rod((s * 4, 0, 11), (s * 11, 0, 13), 1.4, "gun")
        rod((s * 11, 0, 12), (s * 11, 0, 16), 1.6, "gun")
        plate([(s * 5, 16.6), (s * 11, 18), (s * 17, 16.6), (s * 11, 15.6)], "steel", 3, hull=0.6)
    ball((0, -6, 9), 2.8, M["red"], hull=0.7)
    rod((0, 0, 3), (0, 0, 1), 1.4, "gun")


def mine():
    rod((0, 0, 0), (0, 0, 4), 9.0, "olive")
    rod((0, 0, 4), (0, 0, 6), 5.5, "gun")
    ball((0, 0, 6.5), 2.8, M["red"], hull=0.7)
    for k in range(6):
        a = k * math.pi / 3 + 0.3
        ball((9 * math.cos(a), 9 * math.sin(a), 3), 1.8, M["steel"], hull=0.6)


def shield():
    pts = [(-9, 31), (9, 31), (10, 13), (0, 2), (-10, 13)]
    plate(pts, "blue", 3)
    for a, b in zip(pts, pts[1:] + pts[:1]):
        rod((a[0], -2, a[1]), (b[0], -2, b[1]), 1.3, "steel")
    box((0, -2.5, 24), (12, 2, 4), "gun", bevel=0.6)
    rod((0, -2.5, 20), (0, -2.5, 9), 1.1, "steel")


for fn, w, h, elev in ((turret_base, 30, 40, 35), (turret_head, 38, 34, 12), (drone, 40, 38, 20), (mine, 26, 38, 45), (shield, 28, 50, 12)):
    start(elev)
    fn()
    B.render(OUT, fn.__name__, w, h, 1, None, below=0)

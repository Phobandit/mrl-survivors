"""The nine weapons as toon models, same pipeline as the gems and park props.
blender -b --factory-startup -P tools/fx_art/blender_weapons.py -- <out_dir>"""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "stage_art")); sys.dont_write_bytecode = True
import bmesh
from mathutils import Vector, Matrix, Euler
import blib as B

OUT = sys.argv[sys.argv.index("--") + 1]
W, H = 72, 56


def start():
    B.reset()
    B.ELEV = math.radians(14)
    M = {
        "gun": B.toon("gun", [(34, 30, 52), (62, 62, 92), (104, 108, 140), (182, 190, 220)]),
        "steel": B.toon("blade", [(74, 72, 110), (126, 134, 170), (184, 196, 224), (240, 246, 255)]),
        "wood": B.toon("stock", [(56, 30, 40), (98, 56, 52), (146, 92, 66), (188, 134, 90)]),
        "pink": B.toon("pink", [(104, 20, 84), (178, 36, 128), (240, 84, 168), (255, 176, 220)]),
        "gold": B.toon("gold", [(108, 62, 38), (168, 112, 46), (228, 176, 70), (255, 232, 160)]),
        "green": B.toon("green", [(30, 52, 48), (56, 90, 58), (98, 134, 70), (162, 188, 106)]),
        "blue": B.toon("blue", [(36, 46, 92), (60, 86, 146), (100, 140, 196), (172, 208, 240)]),
        "red": B.toon("red2", [(84, 18, 48), (146, 30, 60), (214, 62, 76), (255, 142, 130)]),
    }
    return M


def box(M, x, z, w, h, col, depth=6.0, ang=0.0, y=0.0, bevel=1.2):
    """A block given by its centre in the side view."""
    B.box((x, y, z), (w, depth, h), M[col], rot=Euler((0, -math.radians(ang), 0)), hull=0.9, bevel=min(bevel, w / 3, h / 3))


def rod(M, a, b, r, col, y=0.0):
    B.tube((a[0], y, a[1]), (b[0], y, b[1]), r, M[col], hull=0.9)


def plate(M, pts, col, depth=3.0, y=0.0):
    """A flat shape in the side view, given thickness."""
    bm = bmesh.new()
    front = [bm.verts.new((x, y - depth / 2, z)) for x, z in pts]
    back = [bm.verts.new((x, y + depth / 2, z)) for x, z in pts]
    bm.faces.new(front); bm.faces.new(back[::-1])
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((front[j], front[i], back[i], back[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(1.1, depth * 0.4), segments=1, affect="EDGES", clamp_overlap=True)  # edges that catch the light
    B.add("plate", bm, M[col], None, Matrix(), 0.9, smooth=False)


def pistol(M):
    box(M, 2, 30, 34, 9, "steel", 7)
    box(M, 0, 24, 30, 5, "gun", 6)
    box(M, -10, 14, 10, 17, "pink", 7, ang=-14)
    rod(M, (19, 30), (23, 30), 2.6, "gun")
    for x in (-12, -8, -4):
        box(M, x, 30, 2, 6, "gun", 8, bevel=0)
    B.ring((0, 0, 20), 5, 0.9, M["gun"], hull=0.6, arc=(180, 360))
    box(M, 9, 34.8, 3, 2, "pink", 4)


def shotgun(M):
    rod(M, (-2, 31), (32, 31), 3.0, "steel")
    rod(M, (-2, 25), (26, 25), 2.6, "gun")
    box(M, 12, 25, 16, 8, "wood", 9)
    for x in (7, 11, 15, 19):
        box(M, x, 25, 1.6, 8, "gun", 10, bevel=0)
    box(M, -6, 28, 16, 11, "gun", 8)
    plate(M, [(-13, 33), (-13, 22), (-33, 14), (-35, 27)], "wood", 6)
    box(M, -10, 19, 6, 11, "wood", 6, ang=-24)
    box(M, -5, 29, 7, 3, "gold", 9)


def smg(M):
    box(M, 0, 30, 30, 12, "gun", 9)
    rod(M, (15, 31), (26, 31), 3.2, "steel")
    rod(M, (26, 31), (30, 31), 2.2, "gun")
    box(M, 4, 16, 8, 18, "green", 6, ang=8)
    box(M, -10, 18, 8, 13, "gun", 7, ang=-16)
    rod(M, (-15, 33), (-29, 33), 1.6, "steel")
    rod(M, (-29, 34), (-29, 22), 1.8, "steel")
    box(M, -2, 38, 16, 3, "steel", 5)
    box(M, 2, 31, 12, 3, "green", 10)


def rifle(M):
    box(M, -2, 28, 26, 10, "gun", 8)
    box(M, 17, 28, 16, 8, "blue", 9)
    rod(M, (24, 29), (37, 29), 1.8, "steel")
    box(M, 36, 29, 4, 5, "gun", 5)
    plate(M, [(-14, 33), (-14, 23), (-34, 17), (-34, 31)], "blue", 6)
    box(M, 3, 17, 7, 14, "gun", 6, ang=18)
    box(M, -9, 18, 6, 12, "gun", 6, ang=-20)
    rod(M, (-8, 39), (10, 39), 3.4, "gun")
    rod(M, (10, 39), (13, 39), 4.0, "blue")
    box(M, -3, 35, 3, 4, "steel", 4)
    box(M, 6, 35, 3, 4, "steel", 4)


def launcher(M):
    rod(M, (-24, 30), (16, 30), 8.0, "green")
    for x in (-24, -8, 16):
        rod(M, (x, 30), (x + 3, 30), 9.0, "gun")
    rod(M, (19, 30), (24, 30), 6.0, "gold")
    B.ball((25, 0, 30), 5.2, M["red"], hull=0.9)
    box(M, -4, 17, 7, 13, "gun", 6, ang=-14)
    box(M, 10, 18, 6, 11, "gun", 6, ang=10)
    box(M, -2, 41, 7, 5, "gun", 5)
    plate(M, [(-24, 36), (-24, 24), (-32, 20), (-32, 40)], "gun", 8)


def riot_shield(M):
    pts = [(-17, 50), (17, 50), (18, 20), (0, 3), (-18, 20)]
    plate(M, pts, "blue", 4)
    for a, b in zip(pts, pts[1:] + pts[:1]):
        rod(M, a, b, 1.8, "steel", y=-2.5)
    box(M, 0, 40, 22, 7, "gun", 3, y=-2.5)
    box(M, 0, 40, 17, 2.5, "blue", 3, y=-3.5)
    rod(M, (0, 32), (0, 14), 1.6, "steel", y=-3)
    for x, z in ((-12, 46), (12, 46), (-13, 24), (13, 24)):
        B.ball((x, -3, z), 1.8, M["steel"], hull=0.5)


def greataxe(M):
    rod(M, (-27, 6), (14, 41), 2.6, "wood")
    for t in (0.04, 0.14, 0.24):
        x, z = -27 + 41 * t, 6 + 35 * t
        rod(M, (x - 1, z - 0.8), (x + 1, z + 0.8), 3.4, "red")
    B.ball((-28, 0, 5), 3.6, M["gold"], hull=0.9)
    plate(M, [(8, 41), (2, 52), (-10, 52), (-17, 42), (-14, 31), (-4, 30), (-2, 36), (6, 36)], "steel", 4)
    plate(M, [(15, 36), (24, 40), (32, 33), (32, 22), (24, 17), (19, 24), (20, 30), (12, 33)], "steel", 4)
    rod(M, (9, 36), (15, 41), 4.2, "gun")
    plate(M, [(4, 48), (-9, 48), (-13, 42), (-11, 35), (-3, 34), (-1, 39), (4, 39)], "gun", 2, y=-3)  # dark cheek inside the bright edge
    plate(M, [(17, 34), (24, 36), (28, 31), (28, 24), (24, 21), (22, 26), (22, 31), (15, 33)], "gun", 2, y=-3)
    B.ball((12, -4, 39), 2.8, M["red"], hull=0.6)
    rod(M, (15, 41), (19, 47), 1.8, "steel")


def rapier(M):
    plate(M, [(-10, 19), (-13, 22), (32, 52), (35, 53), (34, 50)], "steel", 2.4)
    B.ring((-12, 0, 17), 8, 1.4, M["gold"], hull=0.7, arc=(130, 390))
    rod(M, (-20, 24), (-4, 11), 1.5, "gold")
    rod(M, (-13, 17), (-24, 8), 2.4, "wood")
    B.ball((-26, 0, 6), 3.4, M["gold"], hull=0.9)
    B.ball((-13, -2, 18), 2.4, M["blue"], hull=0.6)


def grenade(M):
    B.ball((0, 0, 21), 15.0, M["green"], hull=1.0)
    for x in (-8, 0, 8):
        B.ring((x, 0, 21), 0.01, 0.01, M["gun"], hull=0)
    for z in (15, 27):
        rod(M, (-12.5, z), (12.5, z), 1.0, "gun", y=-9)
    for x in (-6, 6):
        rod(M, (x, 10), (x, 32), 1.0, "gun", y=-13)
    box(M, 0, 37, 10, 7, "steel", 8)
    plate(M, [(3, 42), (9, 41), (18, 29), (15, 27), (8, 37), (3, 38)], "steel", 4, y=-4)
    B.ring((-8, -3, 42), 5.5, 1.4, M["gold"], hull=0.7)


for fn in (pistol, shotgun, smg, rifle, launcher, riot_shield, greataxe, rapier, grenade):
    M = start()
    fn(M)
    B.render(OUT, fn.__name__, W, H, 1, None, below=0)

"""The park's breakables: picnic basket (crate), lost backpack (urn), duffel of coins (cluster). blender -b --factory-startup -P tools/stage_art/blender_props.py -- <out_dir>"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import bmesh
from mathutils import Matrix, Vector
import blib as B

OUT = sys.argv[sys.argv.index("--") + 1]

def slab(bottom, top, z0, z1, mat, hull=1.0):
    """A box whose top is wider or narrower than its base; bottom/top are (half width, half depth)."""
    bm = bmesh.new()
    vs = [[bm.verts.new((sx * w, sy * d, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for (w, d), z in ((bottom, z0), (top, z1))]
    bm.faces.new(vs[0][::-1]); bm.faces.new(vs[1])
    for k in range(4):
        bm.faces.new((vs[0][k], vs[0][(k + 1) % 4], vs[1][(k + 1) % 4], vs[1][k]))
    return B.add("slab", bm, mat, None, Matrix(), hull, smooth=False)

def basket():
    wick = B.toon("wick", [(66, 44, 36), (102, 72, 50), (136, 100, 68), (170, 134, 90)])
    dark = B.flat("weave", (78, 52, 40))
    lite = B.flat("strand", (168, 130, 88))
    cloth = B.toon("cloth", [(74, 24, 34), (112, 34, 42), (146, 48, 52), (176, 74, 72)])
    slab((13, 7), (16, 9), 0, 18, wick)
    def face_x(z):
        return 13 + 3 * z / 18, -(7 + 2 * z / 18) - 0.3
    for i in range(-4, 5):  # diagonal weave across the front
        for s in (-1, 1):
            z0, z1 = 1.5, 16.5
            x0, x1 = i * 4.2 - s * 5, i * 4.2 + s * 5
            (w0, y0), (w1, y1) = face_x(z0), face_x(z1)
            if abs(x0) < w0 - 1 and abs(x1) < w1 - 1:
                B.tube((x0, y0, z0), (x1, y1, z1), 0.5, lite if s > 0 else dark, hull=0)
    slab((17, 10), (17, 10), 17, 21, wick)
    for k in range(-15, 17, 4):
        B.tube((k, -10.3, 17.5), (k + 2, -10.3, 20.5), 0.55, dark, hull=0)
    B.sweep([(math.cos(a) * 11, 0, 20 + math.sin(a) * 15) for a in [math.pi * i / 16 for i in range(17)]], 1.9, wick, hull=0.9)
    B.quad([(5, -10.8, 21), (13, -10.8, 21), (12, -10.8, 9), (6, -10.8, 11)], cloth, hull=0)
    for x, z in ((7, 18.5), (11, 18.5), (9, 15.5), (7, 13), (11, 13)):
        B.quad([(x - 1, -11.2, z - 1.4), (x + 1, -11.2, z - 1.4), (x + 1, -11.2, z + 1.4), (x - 1, -11.2, z + 1.4)], B.flat("check", (190, 100, 92)), hull=0)
    B.render(OUT, "crate", 48, 56, below=14)

def soft(c, size, mat, round_by, hull=1.0):
    """A stuffed bag panel: a box with well rounded edges."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=round_by, segments=3, affect="EDGES")
    return B.add("soft", bm, mat, None, Matrix.Translation(c), hull, smooth=False)

def backpack():
    cloth = B.toon("pack", [(30, 56, 60), (46, 88, 88), (66, 122, 114), (104, 164, 148)])
    trim = B.toon("packtrim", [(24, 42, 48), (34, 62, 66), (50, 88, 88), (76, 120, 116)])
    black = B.flat("strap", (30, 24, 36))
    zipm = B.flat("zip", (176, 196, 206))
    flap = B.toon("packflap", [(48, 90, 90), (72, 126, 118), (100, 160, 146), (140, 194, 172)])
    soft((0, 0, 17), (27, 14, 34), cloth, 7)
    soft((0, -1.5, 28), (25, 15, 12), flap, 5, hull=0)           # top flap: a lighter band, no outline
    soft((0, -8.4, 10), (19, 3, 14), trim, 1.5, hull=0)          # front pocket
    for x in (-14.6, 14.6):
        soft((x, -1, 11), (4.5, 8, 15), trim, 2, hull=0.8)       # side pockets
    B.sweep([(math.cos(a) * 6, 0, 34 + math.sin(a) * 4.5) for a in [math.pi * i / 12 for i in range(13)]], 1.4, black, hull=0.6)
    B.tube((-7, -10.4, 14), (7, -10.4, 14), 0.7, zipm, hull=0)   # pocket zip
    B.tube((0, -9.6, 27), (0, -9.8, 22), 1.3, black, hull=0)     # the flap's strap and buckle
    B.box((0, -10.4, 22.5), (4.4, 1.4, 3.4), zipm, hull=0, bevel=0)
    B.render(OUT, "urn", 44, 52, below=12)

def duffel():
    cloth = B.toon("duf", [(38, 42, 68), (60, 68, 104), (86, 98, 140), (128, 142, 184)])
    black = B.flat("dstrap", (32, 26, 40))
    gold = B.toon("gold", [(128, 82, 30), (188, 130, 40), (236, 184, 64), (255, 232, 140)])
    def barrel(x0, x1, r0, r1, z):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=r0, radius2=r1, depth=x1 - x0)
        m = Matrix.Translation(((x0 + x1) / 2, 0, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
        B.add("barrel", bm, cloth, None, m, 1.0)
    barrel(-24, -17, 8, 11.5, 11.5); barrel(-17, 17, 11.5, 11.5, 11.5); barrel(17, 24, 11.5, 8, 11.5)
    for x in (-13, 13):                                              # the two bands that carry the handles
        B.sweep([(x, math.cos(a) * 12, 11.5 + math.sin(a) * 12) for a in [2 * math.pi * i / 24 for i in range(24)]], 1.3, black, closed=True, hull=0)
    B.quad([(-11, -7.5, 21.5), (11, -7.5, 21.5), (9, -3, 24), (-9, -3, 24)], black, hull=0)  # the open mouth
    B.box((0, 0, 22), (20, 10, 2), black, hull=0, bevel=0)
    face = B.flat("coin_face", (255, 222, 110))
    dent = B.flat("coin_mark", (176, 116, 36))
    for x, y, z, tip in ((-8, -2, 25, -18), (0, 0, 26, 8), (8, -2, 25, 20), (-4, -6, 24.5, 6), (5, -6, 24.5, -12), (-1, 1, 30, -6), (6, 1, 29, 16),
                         (-13, -10.5, 5, 10), (13, -11, 2.5, -8), (19, -9, 2.5, 4)):   # a few spilled by the bag
        turn = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(tip), 4, "Y")
        for rad, depth, m, hull, off in ((3.6, 1.2, gold, 0.8, 0.0), (2.4, 0.4, face, 0, -0.9), (0.9, 0.3, dent, 0, -1.2)):
            bm = bmesh.new()
            bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=rad, radius2=rad, depth=depth)
            B.add("coin", bm, m, None, turn @ Matrix.Translation((0, off, 0)) @ Matrix.Rotation(math.pi / 2, 4, "X"), hull, smooth=False)
    B.sweep([(math.cos(a) * 14, 3, 21 + math.sin(a) * 16) for a in [math.pi * i / 16 for i in range(17)]], 1.0, black, hull=0.6)
    B.box((-19, -11.2, 9), (5, 1.4, 6), black, hull=0.5, bevel=0.6)
    B.render(OUT, "cluster", 64, 56, below=18)

for fn in (basket, backpack, duffel):
    B.ELEV = math.radians(24)
    B.reset(); fn(); print("DONE", fn.__name__, flush=True)

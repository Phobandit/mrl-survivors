"""Effect shapes as toon models (first half of the park's 3D to 2D pipeline).
blender -b --factory-startup -P tools/fx_art/blender_fx.py -- <out_dir>"""
import sys, os, math, random
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "stage_art")); sys.dont_write_bytecode = True
import bmesh
from mathutils import Vector, Matrix
import blib as B

OUT = sys.argv[sys.argv.index("--") + 1]
PINK = [(104, 20, 112), (206, 44, 148), (255, 122, 196), (255, 232, 246)]
FIRE = [(150, 52, 70), (232, 124, 60), (255, 196, 86), (255, 248, 214)]
SMOKE = [(44, 36, 64), (72, 62, 96), (106, 96, 132), (150, 142, 174)]
RED = [(86, 18, 66), (164, 30, 82), (232, 72, 104), (255, 226, 222)]


def start():
    B.reset()
    B.ELEV = math.radians(8)


def slab(pts, col, y, depth=2.0, name="f"):
    """A flat shape facing the camera; nested slabs step the colour toward the hot centre."""
    bm = bmesh.new()
    front = [bm.verts.new((x, y - depth / 2, z)) for x, z in pts]
    back = [bm.verts.new((x, y + depth / 2, z)) for x, z in pts]
    bm.faces.new(front); bm.faces.new(back[::-1])
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((front[j], front[i], back[i], back[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    B.add(name, bm, B.flat(name + str(len(B.sc.objects)), col), None, Matrix(), 0.0, smooth=False)


def star(cx, cz, lengths, angles, inner, ramp):
    for k, scale in enumerate((1.0, 0.74, 0.46)):
        pts = []
        for i, (r, a) in enumerate(zip(lengths, angles)):
            nxt = angles[(i + 1) % len(angles)] + (2 * math.pi if i == len(angles) - 1 else 0)
            pts.append((cx + math.cos(a) * r * scale, cz + math.sin(a) * r * scale))
            b = (a + nxt) / 2
            pts.append((cx + math.cos(b) * inner * scale, cz + math.sin(b) * inner * scale))
        slab(pts, ramp[1 + k], -k * 3.0)


def cloud(cx, cz, r, ramp, seed, n=15, hull=0.8, y=0.0):
    """A clump of lit lobes."""
    rnd = random.Random(seed)
    mat = B.toon("cloud%d" % seed, ramp, patch=[ramp[0], ramp[0], ramp[1], ramp[2]], patch_scale=0.12, patch_at=0.6)
    B.ball((cx, y, cz), r * 0.66, mat, hull=hull)
    for i in range(n):
        a = i * 2 * math.pi / n * 1.0 + rnd.uniform(-.3, .3)
        d = r * rnd.uniform(.45, .72)
        q = r * rnd.uniform(.26, .46)
        B.ball((cx + math.cos(a) * d, y + rnd.uniform(-r * .55, r * .25), cz + math.sin(a) * d * .85), q, mat, hull=hull)


def debris(cx, cz, r0, r1, n, seed, ramp, size=2.2):
    rnd = random.Random(seed)
    for _ in range(n):
        a, r = rnd.uniform(0, 6.28), rnd.uniform(r0, r1)
        p = Vector((cx + math.cos(a) * r, -r0, cz + math.sin(a) * r))
        d = Vector((math.cos(a), 0, math.sin(a))) * size * rnd.uniform(.8, 2.0)
        B.tube(p, p + d, 0.8, B.flat("d%d" % len(B.sc.objects), rnd.choice(ramp[1:])), hull=0)


def even(n, a0=0.0):
    return [a0 + i * 2 * math.pi / n for i in range(n)]


def boom0():
    star(0, 48, [34, 22, 30, 20, 36, 22, 30, 21], even(8, .25), 10, FIRE)


def boom1():
    cloud(0, 48, 34, FIRE, 4)
    cloud(-3, 53, 15, [FIRE[1], FIRE[2], FIRE[3], FIRE[3]], 6, n=8, hull=0)
    debris(0, 48, 40, 50, 14, 5, FIRE, 3)


def boom2():
    cloud(0, 54, 36, SMOKE, 31, n=17)
    cloud(9, 36, 15, FIRE, 32, n=7, y=-34)  # in front of the smoke
    debris(0, 50, 42, 52, 12, 6, FIRE)


def smoke():
    cloud(0, 48, 17, SMOKE, 9, n=9)


def muzzle():
    star(-20, 48, [34, 19, 26, 8, 8, 26, 19], [0.0, .42, .85, 2.0, 4.28, 5.43, 5.86], 7, PINK)


def blast():
    star(-28, 48, [58, 42, 50, 30, 8, 8, 30, 50, 42], [0.0, .24, .5, .86, 2.2, 4.08, 5.42, 5.78, 6.04], 13, FIRE)


def hit():
    star(0, 48, [24, 20, 22, 19], even(4, .42), 6, PINK)


def bolt():
    for k, (l, w) in enumerate(((34, 6.5), (23, 4.2), (11, 2.2))):
        slab([(12 - k * 2, 48), (-2, 48 + w), (-l, 48), (-2, 48 - w)], PINK[1 + k], -k * 3.0)


def slash():
    def cres(r, a0, a1, thick, col, y, inset):
        out, inn = [], []
        for i in range(33):
            t = i / 32.0
            a = a1 + (a0 - a1) * t
            w = thick * math.sin(math.pi * min(.985, (1 - t) * 1.12 + 0.02)) ** 0.8
            out.append((-44 + math.cos(a) * (r - inset * w), 62 + math.sin(a) * (r - inset * w)))
            inn.append((-44 + math.cos(a) * (r - w), 62 + math.sin(a) * (r - w)))
        slab(out + inn[::-1], col, y)
    # swings from the top down, thick at the leading (lower) end
    cres(80, -1.15, 1.25, 34, RED[0], 0, 0)
    cres(79, -1.15, 1.15, 27, RED[1], -3, .04)
    cres(78, -1.15, .95, 19, RED[2], -6, .06)
    cres(77, -1.15, .5, 10, RED[3], -9, .08)


SIZES = {"boom0": (80, 96), "boom1": (110, 108), "boom2": (110, 112), "smoke": (52, 80), "muzzle": (72, 80),
         "blast": (90, 96), "hit": (60, 80), "bolt": (60, 72), "slash": (112, 150)}
for fn in (boom0, boom1, boom2, smoke, muzzle, blast, hit, bolt, slash):
    start()
    fn()
    w, h = SIZES[fn.__name__]
    B.render(OUT, fn.__name__, w, h, 1, None, below=(14 if fn is not slash else 20))

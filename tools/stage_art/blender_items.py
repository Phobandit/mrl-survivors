"""XP gems, crystal and shrine models. blender -b --factory-startup -P tools/stage_art/blender_items.py -- <out_dir>"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import bmesh
from mathutils import Vector, Matrix
import blib as B

OUT = sys.argv[sys.argv.index("--") + 1]
# name: half width, half height, colours (shadow, mid, light, glint); values keep the game's gem meanings
GEMS = {"gem0": (6, 10, [(52, 76, 172), (48, 138, 232), (92, 200, 255), (232, 250, 255)]),
        "gem1": (7, 11.5, [(24, 112, 84), (40, 184, 120), (108, 240, 148), (232, 255, 232)]),
        "gem2": (8.5, 13.5, [(132, 24, 56), (220, 44, 66), (255, 104, 108), (255, 232, 226)]),
        "crystal": (10.5, 16.5, [(164, 24, 122), (234, 62, 188), (255, 144, 222), (255, 236, 250)])}

def cut_gem(half_w, half_h, mat, parent, sides=6, z=0.0, ridge=None):
    """The painted shape: a tall point above, a longer one below, sharp girdle with inked ridges."""
    bm = bmesh.new()
    top, bot = bm.verts.new((0, 0, half_h)), bm.verts.new((0, 0, -half_h))
    ring = [(math.cos(2 * math.pi * k / sides) * half_w, math.sin(2 * math.pi * k / sides) * half_w, half_h * 0.2) for k in range(sides)]
    row = [bm.verts.new(p) for p in ring]
    for k in range(sides):
        j = (k + 1) % sides
        bm.faces.new((top, row[k], row[j]))
        bm.faces.new((row[k], bot, row[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = B.add("gem", bm, mat, parent, Matrix.Translation((0, 0, z)), 0.0, smooth=False)
    if ridge:
        for k in range(sides):
            p, q = Vector(ring[k]) + Vector((0, 0, z)), Vector(ring[(k + 1) % sides]) + Vector((0, 0, z))
            for a, b in ((p, q), (p, Vector((0, 0, z + half_h))), (p, Vector((0, 0, z - half_h)))):
                B.tube(a, b, 0.22, ridge, parent=parent, hull=0)
    return ob

def gem(name):
    w, h, cols = GEMS[name]
    B.ELEV = math.radians(14)
    pivot = B.empty((0, 0, h))
    cut_gem(w, h, B.toon(name, cols), pivot, ridge=B.flat(name + "_ridge", cols[0]))
    def spin(t):
        pivot.rotation_euler.z = t * math.radians(60)  # six sides: a sixth of a turn loops
    B.render(OUT, name, 48, 56, 8, spin, below=8)

def stone():
    return B.toon("shrine_stone", [(52, 56, 62), (74, 78, 90), (94, 98, 110), (128, 134, 146)], patch=[(40, 52, 38), (62, 78, 48), (84, 104, 58), (108, 130, 70)], patch_scale=0.11, patch_at=0.6)

def drum(r_low, r_high, z0, z1, mat, sides=24, hull=1.0, x=0.0, y=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r_low, radius2=r_high, depth=z1 - z0)
    return B.add("drum", bm, mat, None, Matrix.Translation((x, y, (z0 + z1) / 2)) @ Matrix.Rotation(math.pi / sides, 4, "Z"), hull, smooth=False)

def shrine_stone():
    st = stone()
    seam = B.flat("seam", (40, 40, 52))
    top = B.toon("shrine_top", [(92, 96, 110), (122, 128, 142), (146, 152, 164), (170, 176, 186)], patch=[(52, 66, 42), (74, 92, 52), (98, 120, 62), (122, 146, 74)], patch_scale=0.11, patch_at=0.6)
    for r, z0, z1 in ((27, 0, 7), (19, 7, 14), (11.5, 14, 18)):
        drum(r, r, z0, z1, st)
        drum(r - 0.6, r - 0.6, z1, z1 + 0.5, top, hull=0)  # the lit tread of the step
        for k in range(9):  # joints between the blocks of each step
            a = -math.pi + k * math.pi / 8 + z0 * 0.07
            B.tube((math.cos(a) * r, math.sin(a) * r, z0), (math.cos(a) * r, math.sin(a) * r, z1), 0.45, seam, hull=0)
    drum(10, 9, 18, 22, st)
    drum(7.5, 7, 22, 46, st)
    for x in (-4.5, 4.5):  # flutes
        B.tube((x, -6.2, 23), (x * 0.93, -5.8, 45), 0.55, seam, hull=0)
    drum(9, 9, 46, 49, st); drum(8, 13, 49, 55, st); drum(14, 14, 55, 58, st)
    for sx in (-1, 1):  # the curls under the lip
        B.sweep([(sx * 12, -4, 56), (sx * 15, -4, 53), (sx * 13, -4, 50), (sx * 11, -4, 52)], 1.8, st, hull=0.8)
    drum(10, 10, 57.6, 58.4, seam, hull=0)  # the hollow of the bowl
    B.render(OUT, "shrine", 72, 100, below=20)

def shrine_orb():
    """The floating orb, a faceted stone in greys (tinted in game) inside a turning ring."""
    B.ELEV = math.radians(20)
    grey = B.toon("orb", [(96, 96, 104), (156, 156, 166), (206, 206, 216), (255, 255, 255)])
    body = B.empty((0, 0, 16))
    cut_gem(12, 13, grey, body, sides=8)
    tilt = B.empty((0, 0, 16)); tilt.rotation_euler.x = math.radians(18)
    ring = B.empty((0, 0, 0), tilt)
    for k in range(8):
        a, b = 2 * math.pi * k / 8, 2 * math.pi * (k + 0.6) / 8
        B.sweep([(math.cos(t) * 18, math.sin(t) * 18, 0) for t in (a, (a + b) / 2, b)], 1.6, grey, ring, hull=0.8)
    def spin(t):
        ring.rotation_euler.z = t * math.radians(45)
        body.rotation_euler.z = t * math.radians(45)
    B.render(OUT, "orb", 48, 48, 8, spin, below=8)

for name in GEMS:
    B.reset(); gem(name); print("DONE", name, flush=True)
for fn in (shrine_stone, shrine_orb):
    B.ELEV = math.radians(30)
    B.reset(); fn(); print("DONE", fn.__name__, flush=True)

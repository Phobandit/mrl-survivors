"""Twelve favourite shields weathered to sit in the park: muted moonlit paint, rust, chips, scratches, moss, chains.
blender -b --factory-startup -P tools/fx_art/blender_shields5.py -- <out_dir>"""
import os, math, random
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender_shields4.py"), encoding="utf-8").read().split("DESIGNS = (coffin")[0])

RUST = [(38, 20, 24), (70, 36, 30), (104, 56, 38), (142, 86, 52)]
BARE = [(30, 30, 42), (54, 56, 74), (86, 90, 110), (132, 138, 158)]
RAMPS = {  # ramp, and what shows where the paint has gone
    "red": ([(40, 14, 28), (70, 24, 38), (106, 36, 48), (148, 62, 66)], BARE),
    "dred": ([(28, 10, 22), (46, 16, 30), (70, 24, 38), (100, 36, 48)], None),
    "pink": ([(54, 22, 48), (90, 36, 70), (134, 56, 96), (178, 100, 132)], BARE),
    "purple": ([(22, 16, 38), (40, 28, 60), (62, 46, 86), (98, 80, 124)], RUST),
    "black": ([(12, 11, 20), (24, 23, 36), (40, 40, 58), (70, 72, 96)], RUST),
    "white": ([(72, 72, 92), (112, 112, 128), (156, 154, 162), (196, 192, 188)], RUST),
    "gold": ([(52, 30, 22), (98, 64, 30), (140, 100, 44), (184, 148, 82)], [(26, 34, 30), (46, 62, 50), (66, 90, 70), (96, 122, 92)]),
    "steel": ([(34, 36, 52), (62, 66, 86), (98, 104, 126), (152, 160, 182)], RUST),
    "cyan": ([(18, 40, 54), (32, 70, 86), (58, 108, 122), (114, 164, 170)], None),
    "ink": ([(14, 8, 18)] * 4, None),
    "rust": (RUST, None),
    "moss": ([(18, 30, 26), (32, 52, 40), (52, 78, 54), (80, 108, 72)], None),
}
CHAINED = {"coffin", "buckler", "tombstone", "spiderweb", "pierced_design", "succubus_design"}


def inside(x, z, pts):
    hit = False
    for (ax, az), (bx, bz) in zip(pts, pts[1:] + pts[:1]):
        if (az > z) != (bz > z) and x < ax + (z - az) * (bx - ax) / (bz - az):
            hit = not hit
    return hit


def wear(shape, seed, chained):
    r = random.Random(seed)
    lo, hi = min(z for _, z in shape), max(z for _, z in shape)
    left, right = min(x for x, _ in shape), max(x for x, _ in shape)

    def spot(zmax=None):
        for _ in range(300):
            x, z = r.uniform(left, right), r.uniform(lo, zmax or hi)
            if all(inside(x + dx, z + dz, shape) for dx, dz in ((0, 0), (3, 0), (-3, 0), (0, 3), (0, -3))):
                return x, z
        return None

    for _ in range(11):  # scratches: a dark cut with a bright lip
        p = spot()
        if p:
            a, n = r.uniform(0.5, 1.2) * r.choice((1, -1)), r.uniform(2.5, 7.0)
            q = (p[0] + math.cos(a) * n, p[1] + math.sin(a) * n)
            if inside(q[0], q[1], shape):
                trim([p, q], 0.28, "ink", 4.6, hull=0.0, closed=False)
                trim([(p[0] + .5, p[1] - .4), (q[0] + .5, q[1] - .4)], 0.18, "steel", 4.5, hull=0.0, closed=False)
    for _ in range(6):  # rust running down
        p = spot()
        if p:
            n = r.uniform(5, 12)
            streak = [(p[0] - .8, p[1]), (p[0] + .8, p[1]), (p[0] + .15, p[1] - n), (p[0] - .15, p[1] - n)]
            if all(inside(x, z, shape) for x, z in streak):
                drape(streak, "rust", 4.4)
    for _ in range(9):  # moss creeping up from the ground end
        p = spot(lo + (hi - lo) * 0.3)
        if p:
            drape([(p[0] + math.cos(a) * s, p[1] + math.sin(a) * s * 0.7) for a, s in
                   [(math.tau * i / 9, r.uniform(0.8, 3.2)) for i in range(9)]], "moss", 4.3)
    if chained:
        top = hi - 8
        a, b = (left + 5, top), (right - 7, lo + (hi - lo) * 0.34)
        B.chain((a[0], curve(a[0]) - 6, a[1]), (b[0], curve(b[0]) - 6, b[1]), None)


DESIGNS = (bat, coffin, kitty, crescent, buckler, gem, tombstone, spiderweb, rose, pierced, sweetheart, succubus_design)
_drape = drape
for number, fn in enumerate(DESIGNS):
    name = fn.__name__ if fn.__name__ != "pierced" else "pierced_design"
    B.reset()
    B.ELEV = math.radians(8)
    B.SS = 12
    for key, (ramp, under) in RAMPS.items():
        M[key] = B.toon(key, ramp, patch=under, patch_scale=0.13, patch_at=0.6)
    B.STEEL = M["steel"]
    shapes = []

    def drape(pts, mat, lift=0.0):
        if not shapes:
            shapes.append(list(pts))
        return _drape(pts, mat, lift)

    fn()
    drape = _drape
    wear(shapes[0], 40 + number, name in CHAINED)
    B.render(OUT, fn.__name__ + "_design", 76, 90, 1, None, below=7)

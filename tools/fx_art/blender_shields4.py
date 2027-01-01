"""A dozen shields that each have their own outline.
blender -b --factory-startup -P tools/fx_art/blender_shields4.py -- <out_dir>"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender_shields3.py"), encoding="utf-8").read().split("DESIGNS = (")[0])


def body(shape, face, rim, studs=(), stud="steel"):
    drape(shape, face)
    trim(shape, 2.6, "ink", -0.8, hull=0.0)
    trim(shape, 1.9, rim, 0.6, hull=0.0)
    if studs:
        rivets(studs, stud)


def inset(shape, k, mat, lift=0.5, thick=0.5, cz=36):
    trim([(x * k, cz + (z - cz) * k) for x, z in shape], thick, mat, lift, hull=0.0)


def mirror(half):
    """A symmetric outline from its right side, listed top to bottom."""
    return half + [(-x, z) for x, z in reversed(half) if x != 0]


def coffin():
    s = mirror([(8, 70), (20, 52), (10, 4), (0, 4)])
    body(s, "purple", "steel", [(-14, 55), (14, 55), (-8, 10), (8, 10)])
    inset(s, 0.8, "black")
    plate([(-3, 60), (3, 60), (3, 47), (11, 47), (11, 40), (3, 40), (3, 17), (-3, 17), (-3, 40), (-11, 40), (-11, 47), (-3, 47)], "pink", 1.4, thick=0.6)
    plate(heart(0, 43.5, 6), "red", 2.4, thick=0.4)


def bat():
    s = mirror([(5, 60), (11, 70), (13, 57), (33, 66), (29, 46), (31, 30), (22, 35), (20, 22), (12, 28), (0, 5)])
    body(s, "black", "purple")
    for x in (1, -1):
        for end in ((31, 62), (29, 33), (20, 25)):
            trim([(x * 9, 48), (x * end[0], end[1])], 0.6, "purple", 1.2, closed=False)
    both(plate, [(-13, 51), (-3, 45), (-6, 40), (-11, 44)], "red", 2.0, thick=0.5)
    both(drape, [(-11, 49), (-8, 47), (-9.5, 45.5)], "white", 2.6)
    smirk(29, 10)
    plate([(-6, 28), (-3, 27.5), (-4.6, 23)], "white", 2.8, thick=0.3)


def kitty():
    s = mirror([(7, 56), (21, 72), (22, 48), (24, 32), (15, 14), (0, 6)])
    body(s, "pink", "black", [(-20, 40), (20, 40)])
    both(plate, [(-18.5, 66), (-10, 56), (-18.5, 52)], "black", 1.2, thick=0.3)
    lashes_eye(-9, 39, "cyan")
    wink_eye(9, 39)
    both(plate, circle(-14, 29, 3.6, 2.0), "red", 1.4, thick=0.2)
    plate(heart(0, 30, 2.6), "black", 2.0, thick=0.2)
    trim([(-6, 24), (-3, 22), (0, 25), (3, 22), (6, 24)], 0.7, "ink", 2.4, closed=False)


def crescent():
    outer = [(-2 + 30 * math.cos(a), 38 + 33 * math.sin(a)) for a in [math.radians(62 + 236 * i / 30) for i in range(31)]]
    inner = [(13 + 23 * math.cos(a), 38 + 26 * math.sin(a)) for a in [math.radians(262 - 164 * i / 24) for i in range(25)]]
    s = outer + inner
    body(s, "gold", "black")
    for x, z, r in ((-22, 45, 2.6), (-17, 24, 3.4), (-9, 62, 1.8)):
        plate(circle(x, z, r), "white", 1.2, thick=0.35)
    plate(heart(12, 38, 11), "purple", 2.0, thick=0.8)
    plate(heart(12, 38.4, 7.5), "pink", 2.8, thick=0.35)
    trim([(2, 58), (9, 50), (12, 45)], 0.5, "steel", 1.0, closed=False)


def buckler():
    for i in range(12):
        a = math.tau * i / 12
        spike([(25 * math.cos(a - 0.17), 38 + 25 * math.sin(a - 0.17)), (25 * math.cos(a + 0.17), 38 + 25 * math.sin(a + 0.17))],
              (35 * math.cos(a), 38 + 35 * math.sin(a)), "steel")
    s = circle(0, 38, 26, n=40)
    body(s, "black", "pink")
    inset(s, 0.72, "gold", cz=38, thick=0.9)
    rivets([(22 * math.cos(math.tau * i / 8), 38 + 22 * math.sin(math.tau * i / 8)) for i in range(8)], "gold")
    plate(heart(0, 38, 13), "red", 2.2, thick=0.9)
    drape(circle(-5, 42, 1.8, 2.6), "white", 3.0)


def gem():
    s = [(-12, 68), (12, 68), (25, 52), (0, 4), (-25, 52)]
    body(s, "cyan", "gold", [(-22, 52), (22, 52)], "gold")
    for a, b in (((-12, 68), (-9, 52)), ((12, 68), (9, 52)), ((-25, 52), (25, 52)), ((-9, 52), (0, 4)), ((9, 52), (0, 4))):
        trim([a, b], 0.55, "white", 1.4, closed=False)
    drape([(-11, 66), (-3, 66), (-8, 53), (-22, 53)], "white", 1.0)
    plate(heart(0, 40, 9), "pink", 2.2, thick=0.7)


def tombstone():
    s = [(21 * math.cos(a), 48 + 22 * math.sin(a)) for a in [math.radians(180 - 180 * i / 24) for i in range(25)]] + [(21, 8), (-21, 8)]
    body(s, "steel", "black", [(-17, 12), (17, 12)])
    inset(s, 0.82, "black", cz=38)
    plate(heart(0, 51, 8), "pink", 1.6, thick=0.6)
    trim([(0, 57), (-2.5, 52), (1.5, 49), (-0.5, 43)], 0.6, "ink", 2.4, closed=False)
    plate(circle(0, 22, 11, 12), "white", 2.0, thick=0.7)
    lashes_eye(-4.4, 25, "purple")
    wink_eye(5, 25)
    both(plate, circle(-8, 18, 2.2, 1.3), "pink", 2.8, thick=0.2)
    drape([(-21, 11), (-14, 17), (-9, 11), (-3, 15), (4, 10), (12, 16), (21, 11), (21, 8), (-21, 8)], "purple", 3.2)


def spiderweb():
    s = mirror([(9, 70), (24, 55), (24, 28), (9, 8), (0, 8)])
    body(s, "black", "steel", [(-21, 53), (21, 53), (-21, 30), (21, 30)])
    centre = (0, 40)
    ends = [(math.cos(math.tau * i / 10 + 0.3), math.sin(math.tau * i / 10 + 0.3)) for i in range(10)]
    for c, d in ends:
        trim([centre, (c * 21, 40 + d * 27)], 0.4, "white", 1.0, closed=False)
    for k in (7, 13, 19):
        trim([(c * k, 40 + d * k * 1.25) for c, d in ends], 0.4, "white", 1.0)
    plate(heart(0, 40, 9), "red", 2.2, thick=0.7)
    drape([(-2.6, 44), (2.6, 44), (0, 40)], "ink", 3.0)
    drape([(0, 40), (2.6, 35), (-2.6, 35)], "ink", 3.0)


def ninetails():
    s = mirror([(20, 66), (22, 40), (13, 18), (0, 4)])
    for i in range(9):
        a = math.radians(-4 + 188 * i / 8)
        tip = (33 * math.cos(a), 40 + 34 * math.sin(a))
        spike([(13 * math.cos(a - 0.5), 40 + 13 * math.sin(a - 0.5)), (13 * math.cos(a + 0.5), 40 + 13 * math.sin(a + 0.5))], tip, "pink" if i % 2 == 0 else "purple")
    body(s, "black", "gold", [(-17, 62), (17, 62)], "gold")
    plate([(-14, 52), (-6, 47), (0, 50), (6, 47), (14, 52), (10, 32), (0, 20), (-10, 32)], "white", 1.4)
    both(plate, [(-14, 52), (-8, 48), (-10, 41)], "pink", 2.0, thick=0.25)
    both(plate, [(-9, 39), (-2.5, 37), (-5, 34.5)], "gold", 2.4, thick=0.5)
    plate(heart(0, 25, 2.4), "pink", 2.4, thick=0.2)


def rose():
    s = mirror([(7, 62), (19, 68), (23, 44), (13, 20), (0, 3)])
    body(s, "black", "red", [(-18, 60), (18, 60)], "gold")
    trim([(0, 36), (-3, 26), (2, 17), (0, 8)], 1.1, "cyan", 1.4, closed=False)
    for x, z in ((-3, 27), (2, 18), (-1.5, 13)):
        spike([(x - 1, z - 1.6), (x - 1, z + 1.6)], (x - 6, z + 2), "cyan", 1.2)
    for r, mat, lift in ((14, "red", 1.6), (10, "dred", 2.4), (6.5, "red", 3.2), (3.4, "dred", 4.0)):
        turn = r * 0.5
        plate([(r * (1 + 0.14 * math.cos(5 * a)) * math.cos(a + turn), 43 + r * (1 + 0.14 * math.cos(5 * a)) * math.sin(a + turn)) for a in [math.tau * i / 40 for i in range(40)]], mat, lift, thick=0.5)
    M.setdefault("dred", M["red"])


def moth():
    s = mirror([(4, 58), (14, 70), (31, 62), (27, 42), (16, 36), (26, 28), (20, 10), (6, 18), (0, 10)])
    body(s, "purple", "black")
    both(plate, circle(-18, 53, 7, 7.5), "pink", 1.2, thick=0.6)
    both(plate, circle(-18, 53, 3.4, 3.8), "black", 2.0, thick=0.2)
    both(drape, circle(-19.5, 55, 1.2), "white", 2.6)
    both(plate, heart(-14, 23, 5), "cyan", 1.4, thick=0.4)
    plate(circle(0, 36, 4.6, 19), "black", 2.4, thick=0.8)
    plate(circle(0, 53, 5.4), "white", 3.0, thick=0.5)
    both(plate, heart(-2.2, 53.5, 2.2), "pink", 3.8, thick=0.15)
    for x in (-1, 1):
        trim([(x * 2, 58), (x * 5, 66), (x * 10, 69)], 0.9, "black", 3.0, closed=False)


def pumpkin():
    s = mirror([(5, 62), (17, 66), (27, 48), (25, 26), (14, 10), (0, 14)])
    body(s, "gold", "black")
    for k in (-14, 0, 14):
        trim([(k * 0.5, 61), (k * 1.25, 40), (k * 0.7, 15)], 0.6, "red", 0.9, closed=False)
    plate([(-3, 62), (-2, 74), (6, 76), (4, 71), (2, 62)], "cyan", 1.6, thick=0.5)
    both(plate, heart(-11, 43, 6.5), "black", 1.8, thick=0.4)
    both(drape, circle(-13, 45, 1.5), "white", 2.6)
    plate([(-18, 31), (-11, 27), (-6, 30), (0, 26), (6, 30), (11, 27), (18, 31), (11, 18), (0, 15), (-11, 18)], "black", 1.6, thick=0.5)
    for x in (-8, 5):
        plate([(x, 27), (x + 4, 27.5), (x + 2, 22)], "white", 2.4, thick=0.3)


DESIGNS = (coffin, bat, kitty, crescent, buckler, gem, tombstone, spiderweb, ninetails, rose, moth, pumpkin)
for fn in DESIGNS:
    B.reset()
    B.ELEV = math.radians(8)
    B.SS = 12
    for key, ramp in {
        "red": [(104, 10, 38), (168, 16, 46), (226, 34, 50), (255, 112, 96)],
        "dred": [(60, 8, 32), (104, 10, 38), (150, 18, 46), (196, 40, 58)],
        "pink": [(122, 14, 92), (196, 26, 128), (255, 62, 170), (255, 170, 220)],
        "purple": [(34, 14, 58), (62, 28, 98), (104, 50, 150), (176, 122, 226)],
        "black": [(16, 12, 24), (32, 27, 46), (58, 52, 80), (116, 112, 156)],
        "white": [(150, 150, 186), (196, 198, 222), (236, 236, 244), (255, 255, 255)],
        "gold": [(140, 66, 20), (214, 128, 20), (255, 196, 36), (255, 244, 160)],
        "steel": [(62, 62, 96), (112, 118, 154), (176, 186, 214), (248, 250, 255)],
        "cyan": [(20, 90, 130), (30, 160, 200), (80, 226, 250), (220, 255, 255)],
        "ink": [(14, 6, 18), (14, 6, 18), (14, 6, 18), (14, 6, 18)],
    }.items():
        M[key] = B.toon(key, ramp)
    fn()
    B.render(OUT, fn.__name__ + "_design", 76, 90, 1, None, below=7)

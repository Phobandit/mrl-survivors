"""A dozen more riot shields: three outlines, emblems from this game's own world, dark, cute and cheeky.
blender -b --factory-startup -P tools/fx_art/blender_shields3.py -- <out_dir>"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender_shields2.py"), encoding="utf-8").read().split("for fn in (wink_design")[0])

HEARTSHAPE = heart(0, 40, 20.5, 1.35)


def circle(cx, cz, rx, rz=None, n=24):
    return [(cx + rx * math.cos(math.tau * i / n), cz + (rz or rx) * math.sin(math.tau * i / n)) for i in range(n)]


def outline(shape, face, rim, studs="steel"):
    drape(shape, face)
    trim(shape, 2.6, "ink", -0.8, hull=0.0)
    trim(shape, 1.9, rim, 0.6, hull=0.0)
    if shape is not HEARTSHAPE:
        rivets([(-15, 57), (15, 57), (-16, 34), (16, 34)], studs)


def horns(mat, tip=(-24, 74)):
    spikes_both([(-17, 58), (-8, 61)], tip, mat)


def wings(mat):
    for base, tip in (([(-17, 55), (-17, 47)], (-33, 65)), ([(-17, 47), (-17, 39)], (-30, 46)), ([(-17, 39), (-16, 32)], (-25, 31))):
        spikes_both(base, tip, mat)


def lashes_eye(cx, cz, glass):
    plate(circle(cx, cz, 5.2, 4.2), "white", 1.6, thick=0.5)
    plate(circle(cx + 0.6, cz - 0.3, 2.6, 3.0), glass, 2.2, thick=0.2)
    drape(circle(cx - 0.4, cz + 1.0, 0.9), "white", 2.8)
    trim([(cx - 5.6, cz + 1.5), (cx - 2, cz + 4.8), (cx + 3, cz + 4.6), (cx + 5.8, cz + 2)], 1.0, "ink", 2.6, closed=False)


def wink_eye(cx, cz):
    trim([(cx - 5, cz + 0.5), (cx, cz - 2.2), (cx + 5, cz + 0.8)], 1.0, "ink", 2.4, closed=False)
    trim([(cx + 4, cz), (cx + 7, cz - 2.5)], 0.6, "ink", 2.4, closed=False)


def smirk(cz, width=8):
    trim([(-width, cz + 1.5), (-width * 0.3, cz - 2), (width * 0.45, cz - 1.6), (width, cz + 3)], 0.9, "ink", 2.4, closed=False)
    plate([(2.5, cz - 1.6), (5.5, cz - 1.2), (3.6, cz - 5.2)], "white", 2.8, thick=0.3)


def bell(cz):
    plate(circle(0, cz, 4.6), "gold", 3.6, thick=0.5)
    drape([(-3.2, cz - .6), (3.2, cz - .6), (3.2, cz - 1.6), (-3.2, cz - 1.6)], "ink", 4.3)
    drape(circle(0, cz - 3, 1.0), "ink", 4.3)
    drape(circle(-1.6, cz + 1.8, 1.0), "white", 4.3)


def sweetheart():       # a heart-shaped shield, lace and a padlock
    outline(HEARTSHAPE, "black", "pink")
    trim([(x * 0.78, 40 + (z - 40) * 0.78) for x, z in HEARTSHAPE], 0.9, "white", 1.2, hull=0.3)
    plate([(-5, 40), (5, 40), (5, 46), (3, 49), (-3, 49), (-5, 46)], "steel", 1.6)
    plate(heart(0, 34, 9), "gold", 2.6, thick=0.6)
    drape(circle(0, 35, 1.6), "ink", 3.4)
    drape([(-1, 35), (1, 35), (1.5, 29.5), (-1.5, 29.5)], "ink", 3.4)
    horns("black", (-23, 70))


def collar():           # a studded choker with a bell
    outline(BODY, "purple", "steel")
    horns("black")
    plate([(-19, 44), (19, 44), (19, 34), (-19, 34)], "black", 1.4, thick=0.5)
    for x in (-14, -9, 9, 14):
        spike([(x - 2, 37), (x + 2, 37)], (x, 43), "steel", 2.6)
    trim(circle(0, 38, 4.5), 0.9, "gold", 3.0)
    bell(28)
    plate(heart(0, 51, 5), "pink", 1.8, thick=0.4)


def cherries():
    outline(OVAL, "black", "red", "gold")
    spikes_both([(-17, 57), (-9, 62)], (-22, 73), "red")
    trim([(-7, 31), (-3, 45), (3, 52)], 0.9, "cyan", 2.0, closed=False)
    trim([(8, 29), (7, 42), (3, 52)], 0.9, "cyan", 2.0, closed=False)
    plate([(3, 52), (10, 57), (14, 53), (8, 50)], "cyan", 2.4, thick=0.3)
    for x, z, lift in ((-7, 27, 2.2), (8, 25, 3.0)):
        plate(circle(x, z, 7.4), "red", lift, thick=0.7)
        drape(circle(x - 2.4, z + 2.8, 1.8, 2.4), "white", lift + 0.6)


def kisses():
    outline(BODY, "white", "pink", "gold")
    horns("pink", (-22, 71))
    lips(-5, 47, 9.5, 0.3, 1.4)
    lips(6, 33, 10.0, -0.22, 1.8)
    lips(-2, 19.5, 7.0, 0.12, 2.2)
    plate(heart(10, 50, 3), "red", 1.6, thick=0.3)


def paw():
    outline(OVAL, "purple", "pink")
    spikes_both([(-17, 55), (-8, 62)], (-24, 76), "pink")
    lace("white")
    plate(heart(0, 29, 9.5), "pink", 2.0, thick=0.6)
    for x, z in ((-10.5, 39), (-4, 46), (4, 46), (10.5, 39)):
        plate(circle(x, z, 3.1, 3.8), "pink", 2.0, thick=0.5)
        drape(circle(x - 1, z + 1.3, 0.9), "white", 2.6)
    drape(circle(-3.4, 31, 1.4, 2.0), "white", 2.6)


def pierced():          # a heart run through by a devil's tail
    wings("black")
    outline(BODY, "red", "black", "black")
    horns("black")
    plate(heart(0, 37, 13), "black", 1.4, thick=0.8)
    plate(heart(0, 37.5, 9.5), "pink", 2.1, thick=0.3)
    drape(circle(-4.5, 41, 1.6, 2.2), "white", 2.7)
    trim([(-16, 53), (-9, 44), (-4, 40)], 1.3, "purple", 3.0, closed=False)
    trim([(4, 34), (10, 26), (8, 20), (1, 18), (-5, 21)], 1.3, "purple", 3.0, closed=False)
    plate([(-10, 24), (-2, 23), (-8, 16)], "purple", 3.4, thick=0.5)


def corset():
    outline(BODY, "black", "gold", "gold")
    horns("pink", (-22, 72))
    plate([(-9, 52), (9, 52), (5, 14), (-5, 14)], "purple", 1.0)
    rows = [(49, 8.4), (41, 7.5), (33, 6.7), (25, 5.8), (18, 5.2)]
    for (z0, w0), (z1, w1) in zip(rows, rows[1:]):
        trim([(-w0, z0), (w1, z1)], 0.9, "pink", 2.0, closed=False)
        trim([(w0, z0), (-w1, z1)], 0.9, "pink", 2.4, closed=False)
    for z, w in rows:
        for x in (-w, w):
            trim(circle(x, z, 1.5), 0.6, "gold", 2.8)
    both(plate, [(-1, 55), (-12, 62), (-11, 49)], "pink", 3.2)
    plate(circle(0, 55, 2.8), "pink", 3.8, thick=0.5)


def bedroom_eyes():
    outline(OVAL, "purple", "steel")
    horns("black", (-26, 72))
    lashes_eye(-8, 43, "pink")
    wink_eye(8, 43)
    both(plate, circle(-11, 33, 3.4, 1.8), "pink", 1.4, thick=0.2)
    smirk(24)


def lookout():          # a heart window above crossed garters
    outline(BODY, "black", "steel")
    horns("steel", (-21, 73))
    for s in (-1, 1):
        plate([(s * 15, 38), (s * 17, 33), (s * -8, 13), (s * -11, 16)], "pink", 1.6 + (s > 0) * 0.4, thick=0.5)
    plate(heart(0, 45, 12), "gold", 2.0, thick=0.7)
    plate(heart(0, 45.4, 9), "cyan", 2.8, thick=0.3)
    drape([(-5, 47), (-1, 51), (1.5, 51), (-5, 43)], "white", 3.4)
    plate(heart(0, 22, 4.5), "gold", 3.2, thick=0.4)


def nightfall():        # wings, a heart outline and a crescent
    wings("purple")
    outline(HEARTSHAPE, "red", "black")
    horns("black", (-22, 72))
    moon = [(8 * math.cos(a) - 1, 39 + 10 * math.sin(a)) for a in [math.radians(40 + 280 * i / 20) for i in range(21)]]
    moon += [(3 + 6 * math.cos(a), 39 + 7.6 * math.sin(a)) for a in [math.radians(300 - 240 * i / 16) for i in range(17)]]
    plate(moon, "gold", 1.6, thick=0.6)
    plate(heart(6.5, 39, 4), "pink", 2.4, thick=0.4)


def slime():
    outline(OVAL, "black", "cyan")
    drips = [(-18, 59), (18, 59), (18, 44), (14, 42), (13, 30), (10, 30), (9, 43), (3, 44), (2, 36), (-1, 36), (-2, 46), (-8, 44), (-9, 24), (-13, 24), (-14, 45), (-18, 46)]
    plate(drips, "cyan", 1.2, thick=0.5)
    lashes_eye(-7, 52, "purple")
    wink_eye(7, 52)
    drape([(-16, 57), (-12, 58), (-15, 49)], "white", 2.0)
    plate(heart(0, 21, 6), "cyan", 1.8, thick=0.4)
    spikes_both([(-17, 58), (-9, 62)], (-20, 72), "cyan")


def ghost():
    outline(BODY, "purple", "white")
    horns("purple")
    body = [(-11, 20)] + [(11 * math.cos(a), 41 + 12 * math.sin(a)) for a in [math.radians(180 - 180 * i / 14) for i in range(15)]]
    body += [(11, 20), (7.5, 24), (4, 18), (0, 23), (-4, 18), (-7.5, 24)]
    plate(body, "white", 1.2, thick=0.7)
    lashes_eye(-4.6, 42, "pink")
    wink_eye(5, 42)
    both(plate, circle(-7.5, 34, 2.4, 1.4), "pink", 2.0, thick=0.2)
    trim([(-3, 33), (0, 31), (3, 33.4)], 0.7, "ink", 2.4, closed=False)
    plate(heart(0, 55, 3.6), "pink", 1.8, thick=0.3)


DESIGNS = (sweetheart, collar, cherries, kisses, paw, pierced, corset, bedroom_eyes, lookout, nightfall, slime, ghost)
for fn in DESIGNS:
    B.reset()
    B.ELEV = math.radians(8)
    B.SS = 12
    for key, ramp in {
        "red": [(104, 10, 38), (168, 16, 46), (226, 34, 50), (255, 112, 96)],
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
    B.render(OUT, fn.__name__ + "_design", 72, 86, 1, None, below=6)

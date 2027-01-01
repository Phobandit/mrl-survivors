"""Four riot shields from this game's own world: dark, cute and flirty, with anime exaggeration.
blender -b --factory-startup -P tools/fx_art/blender_shields2.py -- <out_dir>"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender_shields.py"), encoding="utf-8").read().split("for fn in (face_design")[0])

OVAL = [(-18, 60), (-9, 63), (-4, 58), (4, 58), (9, 63), (18, 60), (18.5, 34), (12, 18), (0, 5), (-12, 18), (-18.5, 34)]


def heart(cx, cz, r, squash=1.0):
    pts = []
    for i in range(36):
        t = math.tau * i / 36
        x = 16 * math.sin(t) ** 3
        z = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * r / 16.0, cz + z * r / 16.0 * squash))
    return pts


def oval_shell(face, rim, studs="steel"):
    drape(OVAL, face)
    trim(OVAL, 2.6, "ink", -0.8, hull=0.0)
    trim(OVAL, 1.9, rim, 0.6, hull=0.0)
    rivets([(-15, 57), (15, 57), (-16, 35), (16, 35)], studs)


def lace(mat, lift=1.4):
    """A scalloped frill just inside the rim."""
    inner = [(x * 0.84, 34 + (z - 34) * 0.86) for x, z in OVAL]
    dense = []
    for a, b in zip(inner, inner[1:] + inner[:1]):
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 3.4))
        dense += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
    for x, z in dense:
        B.ball((x, curve(x) - lift, z), 1.7, M[mat], hull=0.35)
        B.ball((x, curve(x) - lift - 1.3, z), 0.55, M["ink"], hull=0.0)
    trim(inner, 0.7, mat, lift, hull=0.2)


def lips(cx, cz, w, tilt, lift):
    def turn(pts):
        c, s = math.cos(tilt), math.sin(tilt)
        return [(cx + (x * c - z * s) * w, cz + (x * s + z * c) * w) for x, z in pts]
    plate(turn([(-1, 0), (-.55, .38), (-.25, .46), (0, .3), (.25, .46), (.55, .38), (1, 0), (.4, .06), (0, -.02), (-.4, .06)]), "pink", lift, thick=0.15)
    plate(turn([(-.92, -.1), (-.4, -.08), (0, -.16), (.4, -.08), (.92, -.1), (.5, -.52), (0, -.64), (-.5, -.52)]), "pink", lift, thick=0.15)
    drape(turn([(-.35, -.3), (.05, -.34), (-.02, -.44), (-.32, -.4)]), "white", lift + 0.4)


def wink_design():      # Vixen's wink: a sly fox mask with a kiss and a heart gem
    oval_shell("black", "pink")
    spikes_both([(-17, 59), (-7, 62)], (-19, 76), "black")
    both(drape, [(-15, 60), (-10, 61), (-16.5, 71)], "pink", 1.6)
    plate([(-15, 49), (-5, 52), (0, 47), (5, 52), (15, 49), (11, 33), (0, 24), (-11, 33)], "white", 1.0)
    plate([(-15, 49), (-6, 51), (-9, 41), (-13, 38)], "pink", 1.5, thick=0.25)
    plate([(15, 49), (6, 51), (9, 41), (13, 38)], "pink", 1.5, thick=0.25)
    plate([(-11, 43), (-7, 45.5), (-3, 43), (-7, 40.5)], "gold", 2.2)        # one open eye
    drape([(-7.6, 45), (-6.4, 45), (-6.4, 41), (-7.6, 41)], "ink", 2.6)
    trim([(3, 44), (7, 41), (11.5, 44.5)], 0.9, "ink", 2.4, closed=False)    # the wink, with lashes
    for a, b in (((9.5, 42.6), (11, 39.6)), ((11, 44), (14, 42.4))):
        trim([a, b], 0.55, "ink", 2.4, closed=False)
    plate(heart(0, 29, 3.2), "pink", 2.2, thick=0.3)
    lips(2, 18.5, 9.0, 0.22, 2.6)


def succubus_design():  # wings, a heart-shaped viewing window, a heart-tipped tail
    for base, tip in (([(-17, 56), (-17, 48)], (-33, 66)), ([(-17, 48), (-17, 40)], (-31, 49)), ([(-17, 40), (-16, 33)], (-26, 33))):
        spikes_both(base, tip, "purple")
    spikes_both([(-14, 61), (-7, 61)], (-17, 74), "pink")
    oval_shell("purple", "black", "pink")
    plate(heart(0, 41, 14, 1.0), "black", 1.2, thick=0.8)
    plate(heart(0, 41.5, 11), "cyan", 1.9, thick=0.35)
    drape([(-7, 44), (-2, 49), (1, 49), (-7, 39)], "white", 2.4)
    drape([(1, 36), (6, 45), (7, 44), (3, 36)], "white", 2.4)
    trim([(-13, 22), (-4, 15), (5, 17), (10, 24), (6, 28), (1, 24)], 1.4, "pink", 2.6, closed=False)
    plate([(-19, 24), (-10, 27), (-12, 17)], "pink", 3.2, thick=0.5)
    lace("pink")


def garter_design():    # lace frill, crossed garter straps with buckles, a heart lock and a bow
    oval_shell("black", "gold", "gold")
    lace("white")
    for s in (-1, 1):
        plate([(s * 14, 55), (s * 17, 50), (s * -9, 16), (s * -12, 20)], "pink", 1.8 + (s > 0) * 0.4, thick=0.5)
        bx, bz = s * 8.2, 43.5 + 0.5
        trim([(bx - 3.2, bz - 2.6), (bx + 3.2, bz - 2.6), (bx + 3.2, bz + 2.6), (bx - 3.2, bz + 2.6)], 0.9, "gold", 3.0)
    plate(heart(0, 32, 9), "gold", 3.2, thick=0.6)
    plate(heart(0, 32.5, 6.2), "red", 3.9, thick=0.3)
    drape([(-1.4, 34), (1.4, 34), (.7, 28.5), (-.7, 28.5)], "ink", 4.4)
    both(plate, [(-1, 57), (-13, 64), (-12, 50)], "pink", 3.4)
    both(plate, [(-1, 55), (-8, 44), (-3, 43)], "pink", 3.0)
    B.ball((0, curve(0) - 4.6, 56), 3.0, M["pink"], hull=0.5)


def moon_design():      # a fanged grin under a crescent moon, tongue out, heart eyes
    oval_shell("purple", "steel")
    spikes_both([(-17, 59), (-8, 62)], (-28, 70), "black")
    moon = [(0 + 8 * math.cos(a), 51 + 8 * math.sin(a)) for a in [math.radians(40 + 280 * i / 20) for i in range(21)]]
    moon += [(3.6 + 6 * math.cos(a), 51 + 6 * math.sin(a)) for a in [math.radians(300 - 240 * i / 16) for i in range(17)]]
    plate(moon, "gold", 1.4, thick=0.4)
    both(plate, heart(-9.5, 41, 5.5), "pink", 1.8, thick=0.4)
    both(drape, [(-12.4, 43), (-10.6, 44), (-11.6, 40.6)], "white", 2.5)
    plate([(-13, 31), (-6, 29), (0, 30), (6, 29), (13, 31), (8, 19), (0, 15), (-8, 19)], "ink", 1.2, thick=0.7)
    for x, w in ((-10, 4.5), (5.5, 4.5)):
        plate([(x, 30.4), (x + w, 30), (x + w * 0.55, 23)], "white", 2.0, thick=0.3)


for fn in (wink_design, succubus_design, garter_design, moon_design):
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
    B.render(OUT, fn.__name__, 72, 86, 1, None, below=6)

"""Twelve police and military riot shields, overbuilt anime proportions, with the park's grime.
blender -b --factory-startup -P tools/fx_art/blender_shields6.py -- <out_dir>"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender_shields5.py"), encoding="utf-8").read().split("DESIGNS = (bat")[0])

RAMPS.update({
    "olive": ([(24, 30, 22), (44, 54, 34), (70, 84, 50), (108, 122, 76)], BARE),
    "navy": ([(12, 16, 38), (22, 32, 66), (38, 54, 100), (74, 96, 150)], BARE),
    "tan": ([(60, 48, 36), (96, 80, 56), (134, 114, 80), (176, 156, 116)], BARE),
    "yellow": ([(76, 50, 14), (134, 92, 18), (188, 140, 26), (232, 196, 70)], BARE),
    "glass": ([(40, 66, 82), (66, 100, 118), (100, 142, 158), (170, 208, 214)], None),
    "lampr": ([(140, 18, 30), (220, 34, 44), (255, 86, 76), (255, 190, 170)], None),
    "lampb": ([(20, 50, 160), (34, 100, 236), (86, 170, 255), (200, 236, 255)], None),
})
GLYPHS = {  # strokes on a 2 x 4 grid
    "P": ["00 04 24 22 02"], "O": ["00 04 24 20 00"], "L": ["04 00 20"], "I": ["10 14", "04 24", "00 20"],
    "C": ["24 04 00 20"], "E": ["24 04 00 20", "02 12"], "S": ["24 04 02 22 20 00"], "W": ["04 00 12 20 24"],
    "A": ["00 03 14 23 20", "02 22"], "T": ["04 24", "14 10"], "M": ["00 04 12 24 20"], "R": ["00 04 24 22 02", "12 20"],
    "K": ["00 04", "24 02 20"], "9": ["20 24 04 02 22"], "0": ["00 04 24 20 00"], "1": ["03 14 10", "00 20"], "7": ["04 24 10"],
}


def word(text, z, height, width, mat="white", lift=3.4):
    step = width / len(text)
    w, thick = step * 0.62, max(0.75, height * 0.1)
    for i, ch in enumerate(text):
        x0 = -width / 2 + i * step + (step - w) / 2
        for stroke in GLYPHS[ch]:
            pts = [(x0 + int(p[0]) * w / 2, z + int(p[1]) * height / 4) for p in stroke.split()]
            trim(pts, thick + 0.7, "ink", lift - 0.9, hull=0.0, closed=False)
            trim(pts, thick, mat, lift, hull=0.0, closed=False)


def rect(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def slab(half=20, top=72, low=4, cut=5):
    return [(-half + cut, top), (half - cut, top), (half, top - cut), (half, low + cut), (half - cut, low),
            (-half + cut, low), (-half, low + cut), (-half, top - cut)]


def window(x, z0, z1):
    s = [(-x, z1 - 2), (-x + 2, z1), (x - 2, z1), (x, z1 - 2), (x, z0 + 2), (x - 2, z0), (-x + 2, z0), (-x, z0 + 2)]
    drape(s, "glass", 1.6)
    trim(s, 1.5, "black", 2.2, hull=0.0)
    drape([(-x + 2, z0 + 1), (-x + 6, z0 + 1), (-x + 12, z1 - 1), (-x + 8, z1 - 1)], "white", 2.0)
    rivets([(-x - 1.5, z0 - 1), (x + 1.5, z0 - 1), (-x - 1.5, z1 + 1), (x + 1.5, z1 + 1)])


def stripes(x0, z0, x1, z1):
    drape(rect(x0, z0, x1, z1), "yellow", 1.5)
    h = z1 - z0
    x = x0 - h
    while x < x1:
        band = clip(clip([(x, z0), (x + 4, z0), (x + 4 + h, z1), (x + h, z1)], x0, 1), x1, -1)
        if len(band) > 2:
            drape(band, "ink", 2.0)
        x += 8
    trim(rect(x0, z0, x1, z1), 0.55, "ink", 2.4, hull=0.0)


def bumpers(half, zs, mat="black"):
    for z in zs:
        plate(rect(-half - 2, z - 2.4, -half + 5, z + 2.4), mat, 2.6, thick=0.7)
        plate(rect(half - 5, z - 2.4, half + 2, z + 2.4), mat, 2.6, thick=0.7)
        rivets([(-half + 1.5, z), (half - 1.5, z)])


def lightbar(z):
    plate(rect(-19, z - 3, 19, z + 3), "black", 2.0, thick=0.8)
    for x, mat in ((-13, "lampr"), (-7, "lampr"), (7, "lampb"), (13, "lampb")):
        B.ball((x, curve(x) - 3.4, z + 0.6), 3.0, M[mat], hull=0.6)
    plate(rect(-2.5, z - 2, 2.5, z + 2), "white", 3.0)


def police():
    s = slab()
    body(s, "black", "steel", [(-16, 68), (16, 68), (-16, 8), (16, 8)])
    window(14, 50, 64)
    drape(rect(-18, 32, 18, 45), "white", 1.4)
    word("POLICE", 34, 9, 34, "navy")
    plate(heart(0, 20, 6), "pink", 2.0)
    bumpers(20, (58, 20))


def lights():
    s = slab(20, 68, 4, 6)
    body(s, "navy", "steel", [(-16, 8), (16, 8)])
    lightbar(71)
    window(14, 47, 62)
    word("POLICE", 32, 10, 35)
    star = [(math.sin(math.tau * i / 10) * (9 if i % 2 == 0 else 4), 19 + math.cos(math.tau * i / 10) * (9 if i % 2 == 0 else 4)) for i in range(10)]
    plate(star, "gold", 2.0, thick=0.7)
    plate(heart(0, 19, 3), "pink", 2.8, thick=0.3)


def swat():
    s = [(-14, 74), (14, 74), (23, 62), (19, 40), (23, 24), (10, 3), (-10, 3), (-23, 24), (-19, 40), (-23, 62)]
    body(s, "black", "steel", [(-16, 66), (16, 66), (-14, 14), (14, 14)])
    window(13, 53, 64)
    word("SWAT", 36, 12, 32)
    both(plate, [(-19, 32), (-6, 28), (-6, 10), (-10, 7), (-18, 24)], "steel", 1.8, thick=0.8)
    for x in (-19, 19):
        B.ball((x, curve(x) - 3, 71), 3.6, M["black"], hull=0.6)
        B.ball((x, curve(x) - 5.4, 71), 2.3, M["yellow"], hull=0.35)


def olive():
    s = slab(21, 72, 4, 4)
    body(s, "olive", "tan", [(-17, 68), (17, 68), (-17, 40), (17, 40), (-17, 8), (17, 8)])
    window(13, 52, 63)
    word("07", 25, 20, 26, "tan")
    word("MRL", 9, 9, 22)
    for x in (-13, -9, -5):
        plate(rect(x, 66, x + 2.4, 70), "yellow", 2.0, thick=0.25)


def ballistic():
    s = [(-20, 74), (20, 74), (20, 50), (13, 46), (13, 36), (20, 32), (20, 4), (-20, 4)]
    body(s, "steel", "olive", [(-16, 70), (16, 70), (-16, 30), (16, 26)])
    plate(rect(-17, 52, 13, 67), "olive", 1.8, thick=1.0)
    plate(rect(-13, 57, 9, 62), "glass", 2.6, thick=1.2)
    rivets([(-15, 54.5), (11, 54.5), (-15, 64.5), (11, 64.5)])
    word("MP", 30, 16, 24)
    stripes(-17, 10, 17, 22)


def clear():
    s = slab(21, 74, 2, 8)
    body(s, "glass", "black", [(-17, 68), (17, 68), (-17, 8), (17, 8)])
    inset(s, 0.86, "black", cz=38, thick=0.5)
    for x0, x1 in ((-15, -10), (-6, -4)):
        drape([(x0, 10), (x1, 10), (x1 + 16, 66), (x0 + 16, 66)], "white", 0.9)
    drape(rect(-18, 40, 18, 54), "black", 1.6)
    word("RIOT", 42, 10, 31)
    both(plate, rect(-9, 20, -4, 32), "black", 2.4, thick=0.7)
    plate(rect(-9, 24, 9, 28), "steel", 2.8, thick=0.6)
    plate(heart(10, 63, 6), "red", 1.8)


def hazard():
    s = slab(20, 72, 4, 7)
    body(s, "black", "yellow", [(-16, 68), (16, 68)])
    window(14, 50, 64)
    word("POLICE", 35, 9, 35)
    stripes(-17, 10, 17, 29)
    bumpers(20, (46,), "yellow")


def arch():
    s = [(22 * math.cos(a), 52 + 24 * math.sin(a)) for a in [math.radians(180 - 180 * i / 24) for i in range(25)]] + [(22, 14), (12, 3), (-12, 3), (-22, 14)]
    body(s, "navy", "steel", [(-18, 20), (18, 20), (-18, 50), (18, 50)])
    window(13, 53, 66)
    drape(rect(-20, 34, 20, 47), "black", 1.4)
    word("POLICE", 36, 9, 36)
    plate(circle(0, 22, 9), "white", 2.0, thick=0.7)
    lashes_eye(-3.6, 24, "purple")
    wink_eye(4, 24)
    trim([(-3, 18), (0, 16.5), (3, 18)], 0.6, "ink", 2.8, closed=False)


def breacher():
    s = slab(20, 70, 10, 4)
    for x in (-14, -5, 4, 13):
        spike([(x - 3.6, 12), (x + 3.6, 12)], (x + 0.5, -3), "steel")
    for x, tip in ((-14, -26), (14, 26)):
        spike([(x - 4, 68), (x + 4, 68)], (tip, 79), "steel")
    body(s, "black", "steel", [(-16, 66), (16, 66)])
    window(12, 52, 62)
    for z in (46, 22):
        plate(rect(-23, z - 3, 23, z + 3), "steel", 2.4, thick=0.9)
        rivets([(-19, z), (-7, z), (7, z), (19, z)])
    word("RIOT", 28, 12, 32, "lampr")


def k9():
    s = [(-21, 66), (-16, 78), (-8, 70), (8, 70), (16, 78), (21, 66), (21, 14), (12, 3), (-12, 3), (-21, 14)]
    body(s, "black", "steel", [(-17, 62), (17, 62), (-17, 16), (17, 16)])
    window(13, 53, 64)
    word("K9", 30, 17, 27, "yellow")
    plate(circle(0, 13, 6.5, 4.8), "pink", 2.0)
    for x, z in ((-6.5, 19), (-2.2, 22), (2.2, 22), (6.5, 19)):
        plate(circle(x, z, 1.8, 2.2), "pink", 2.0, thick=0.3)


def juggernaut():
    s = mirror([(10, 76), (25, 66), (21, 50), (26, 34), (18, 24), (20, 10), (8, 2), (0, 2)])
    body(s, "olive", "black", [(-19, 64), (19, 64), (-19, 32), (19, 32)])
    both(plate, [(-22, 66), (-8, 73), (-8, 60), (-19, 53)], "steel", 2.0, thick=0.9)
    plate([(-16, 58), (16, 58), (12, 49), (-12, 49)], "black", 2.4, thick=1.0)
    plate([(-12, 55.5), (12, 55.5), (10, 52), (-10, 52)], "lampr", 3.4, thick=0.3)
    word("01", 25, 18, 24)
    stripes(-14, 9, 14, 19)


def badge():
    s = [(-20, 72), (-7, 68), (7, 68), (20, 72), (22, 44), (17, 20), (0, 2), (-17, 20), (-22, 44)]
    body(s, "black", "gold", [(-16, 65), (16, 65), (-17, 24), (17, 24)], "gold")
    window(13, 51, 62)
    drape(rect(-19, 35, 19, 47), "navy", 1.4)
    word("SWAT", 37, 8.5, 32)
    plate([(-11, 30), (11, 30), (9, 17), (0, 9), (-9, 17)], "gold", 2.0, thick=0.8)
    plate(heart(0, 21, 7), "lampr", 3.0)


DESIGNS = (police, lights, swat, olive, ballistic, clear, hazard, arch, breacher, k9, juggernaut, badge)
_drape = drape
for number, fn in enumerate(DESIGNS):
    B.reset()
    B.ELEV = math.radians(8)
    B.SS = 12
    for key, (ramp, under) in RAMPS.items():
        M[key] = B.toon(key, ramp, patch=under, patch_scale=0.13, patch_at=0.64)
    B.STEEL = M["steel"]
    shapes = []

    def drape(pts, mat, lift=0.0):
        if not shapes:
            shapes.append(list(pts))
        return _drape(pts, mat, lift)

    fn()
    drape = _drape
    random.seed(number)
    # grime only: a few cuts and some moss low down, kept clear of the lettering
    r = random.Random(70 + number)
    for _ in range(7):
        x, z = r.uniform(-15, 13), r.uniform(10, 66)
        trim([(x, z), (x + r.uniform(2, 5), z + r.uniform(-3, 3))], 0.25, "ink", 2.6, hull=0.0, closed=False)
    for _ in range(5):
        x, z = r.uniform(-14, 14), r.uniform(6, 14)
        drape([(x + math.cos(a) * s, z + math.sin(a) * s * 0.7) for a, s in [(math.tau * i / 9, r.uniform(0.7, 2.6)) for i in range(9)]], "moss", 2.9)
    B.render(OUT, fn.__name__ + "_design", 76, 90, 1, None, below=7)

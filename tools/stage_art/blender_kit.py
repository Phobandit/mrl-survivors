"""Park models. blender -b --factory-startup -P tools/stage_art/blender_kit.py -- <out_dir> [name ...]"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import bmesh
from mathutils import Vector, Matrix, Euler
import blib as B

OUT = sys.argv[sys.argv.index("--") + 1]
NAMES = sys.argv[sys.argv.index("--") + 2:]

def seesaw():
    steel = B.STEEL
    for y in (-10, 10):
        B.tube((-18, y, 2), (0, y, 30), 3.6, steel); B.tube((18, y, 2), (0, y, 30), 3.6, steel)
    B.tube((0, -14, 30), (0, 14, 30), 4.2, steel)
    B.box((0, 0, 2), (52, 30, 4), B.STONE, bevel=1.5)
    green = B.toon("green", [(30, 56, 52), (50, 88, 70), (72, 118, 86), (104, 150, 108)], patch=[(58, 40, 40), (90, 66, 52), (118, 90, 68), (140, 112, 86)], patch_scale=0.07, patch_at=0.6)
    plank = B.empty((0, 0, 35))
    B.box((0, 0, 0), (150, 20, 6), green, plank, bevel=1.5)
    for s in (-1, 1):
        B.box((s * 63, 0, 5), (22, 22, 5), B.RED, plank, bevel=2.0)
        B.tube((s * 46, 0, 2), (s * 46, 0, 24), 2.4, steel, plank)
        B.tube((s * 46, -9, 24), (s * 46, 9, 24), 2.4, steel, plank)
        B.ball((s * 46, -10, 24), 3.4, B.RED, plank); B.ball((s * 46, 10, 24), 3.4, B.RED, plank)
        B.tube((s * 72, 0, -2), (s * 72, 0, -9), 5, B.INK, plank, 0)
    def move(t):
        plank.rotation_euler.y = math.radians(2.0) * math.cos(2 * math.pi * t)
    B.render(OUT, "seesaw", 168, 104, 16, move)

def slide():
    red, steel = B.RED, B.STEEL
    blue = B.toon("blue", [(30, 40, 70), (52, 76, 118), (80, 110, 156), (132, 162, 200)])
    shine = B.toon("chute", [(92, 102, 132), (150, 164, 194), (196, 208, 232), (236, 242, 255)])
    B.root.rotation_euler.z = math.radians(-14)          # the low end comes forward
    B.root.scale = (1.2, 1.2, 1.2)                        # as tall as the swing frame asks
    top, x0, x1 = 64, -34, -10                           # platform height, back and front of the deck
    for y in (-15, 15):
        for x in (x0, x1):
            B.tube((x, y, 2), (x, y, top + 26), 2.6, red)
            B.box((x, y, 2), (10, 10, 4), B.STONE, bevel=1.0)
        B.tube((x0, y, top + 26), (x1, y, top + 26), 3.0, red)          # guard rail round the deck
        B.tube((x0, y, top + 14), (x1, y, top + 14), 2.0, red)
        B.tube((x0, y * 0.8, 12), (x1, y * 0.8, top - 8), 1.8, steel)   # cross brace
        # ladder: a stringer each side and a hand rail that runs up into the guard rail
        B.tube((x0 - 46, y * 0.9, 3), (x0, y * 0.9, top), 2.4, red)
        B.sweep([(x0 - 34, y, 44), (x0 - 14, y, top + 20), (x0, y, top + 26)], 1.8, red)
        B.tube((x0 - 34, y, 44), (x0 - 27, y * 0.9, 28), 1.8, red)
        B.box((x0 - 46, y * 0.9, 2), (10, 9, 4), B.STONE, bevel=1.0)
    for i in range(1, 6):                                                # steps
        t = i / 6.0
        B.box((x0 - 46 * (1 - t), 0, 3 + (top - 3) * t), (10, 26, 4.2), B.STEEL, bevel=0.8)
    B.box(((x0 + x1) / 2, 0, top), (x1 - x0 + 4, 32, 5), blue, bevel=1.5)   # deck
    path = [(x1, top + 1), (0, top - 3), (13, top - 14), (30, top - 34), (43, top - 47), (55, 13), (72, 12)]
    for (ax, az), (bx, bz) in zip(path, path[1:]):
        B.quad([(ax, -14, az), (bx, -14, bz), (bx, 14, bz), (ax, 14, az)], shine)
        for y in (-14, 14):                                              # the chute's side walls
            B.quad([(ax, y, az - 2), (bx, y, bz - 2), (bx, y, bz + 6), (ax, y, az + 6)], blue)
    for y in (-14, 14):
        B.sweep([(x, y, z + 6) for x, z in path], 2.3, blue)
    for y in (-9, 9):
        B.tube((44, y * 1.4, 2), (44, y, top - 50), 2.6, steel)
        B.box((44, y * 1.4, 2), (9, 8, 4), B.STONE, bevel=1.0)
    B.render(OUT, "slide", 240, 204)

def bicycle():
    steel, red = B.STEEL, B.RED
    paint = B.toon("paint", [(92, 28, 42), (150, 44, 52), (204, 78, 68), (240, 146, 122)])
    tyre = B.toon("tyre", [(20, 16, 30), (32, 30, 46), (58, 58, 76), (90, 92, 112)])
    seat = B.toon("leather", [(40, 26, 30), (72, 48, 42), (108, 76, 58), (146, 110, 80)])
    B.root.scale.z = 1.12
    rear, front, crank = (-32, 0, 24), (32, 0, 24), (-4, 0, 22)
    for c in (rear, front):
        B.ring(c, 21.5, 2.4, tyre, hull=0.8)
        B.ring(c, 17.5, 0.8, steel, hull=0)
        for k in range(12):
            a = k * math.pi / 6 + 0.25
            B.tube(c, (c[0] + 17 * math.cos(a), 0, c[2] + 17 * math.sin(a)), 0.45, steel, hull=0)
        B.ring(c, 25.5, 1.4, paint, arc=(25, 160), hull=0.8)
        for y in (-3.5, 3.5):
            B.ball((c[0], y, c[2]), 2.8, steel)
    saddle, seat_post, head_top, head_low = (-15, 0, 52), (-13, 0, 46), (20, 0, 49), (23, 0, 39)
    for a, b in ((rear, crank), (rear, seat_post), (crank, seat_post), (seat_post, head_top), (crank, head_low), (head_top, head_low)):
        B.tube(a, b, 2.3, paint, hull=0.9)
    for y in (-3.6, 3.6):
        B.tube((head_low[0], y, head_low[2]), (front[0], y, front[2]), 1.5, steel, hull=0.7)
    B.tube(seat_post, saddle, 1.6, steel)
    B.box((-16, 0, 54), (17, 8, 4), seat, bevel=1.6)
    B.tube(head_top, (18, 0, 61), 1.6, steel)
    B.sweep([(9, -10, 60), (15, -7, 62), (19, 0, 61), (23, 7, 62), (19, 11, 60)], 1.5, steel)
    B.tube((9, -10, 60), (4, -11, 59), 2.4, seat); B.tube((19, 11, 60), (14, 12, 59), 2.4, seat)
    B.ring((crank[0], -4, crank[2]), 7, 0.9, steel, hull=0.6)
    for z in (crank[2] + 6.5, crank[2] - 6.5):
        B.tube((rear[0], -4, rear[2] + (3 if z > crank[2] else -3)), (crank[0], -4, z), 0.6, steel, hull=0)
    B.tube((crank[0], -5, crank[2]), (crank[0] + 6, -5, crank[2] - 11), 1.3, steel, hull=0.6)
    B.box((crank[0] + 6, -7, crank[2] - 11), (9, 5, 3), tyre, bevel=0.8)
    B.tube((-10, -3, 20), (-18, -12, 2), 1.3, steel)
    # wicker basket: slats round a box
    B.box((35, 0, 52), (20, 13, 15), seat, bevel=1.0)
    for x in range(27, 45, 4):
        B.box((x, -7, 52), (1.6, 1, 14), B.WOOD, hull=0, bevel=0)
    for z in (50, 55):
        B.box((35, -7.4, z), (20, 1, 1.4), B.WOOD, hull=0, bevel=0)
    B.box((35, 0, 60), (22, 15, 2.6), B.WOOD, bevel=0.6)
    B.render(OUT, "bicycle", 120, 88)

def vending():
    body = B.toon("body", [(66, 24, 40), (114, 38, 50), (150, 56, 62), (186, 90, 86)], patch=[(62, 34, 34), (90, 52, 40), (112, 68, 48), (134, 86, 58)], patch_scale=0.06, patch_at=0.63)
    dark = B.flat("recess", (30, 24, 42))
    lit = B.flat("lit", (170, 196, 214)); lit_lo = B.flat("litlo", (116, 146, 176))
    steel = B.STEEL
    w, d, h = 58, 30, 108
    B.box((0, 0, h / 2 + 4), (w, d, h), body, bevel=2.5)
    B.box((0, 0, h + 4.5), (w - 2, d - 8, 2.5), body, bevel=0.8)
    for x in (-w / 2 + 7, w / 2 - 7):
        B.box((x, -d / 2 + 5, 2), (8, 8, 5), B.INK, hull=0, bevel=0)
    f = -d / 2
    B.box((-7, f - 0.5, 78), (38, 2, 56), dark, bevel=0.5)
    B.box((-7, f - 1.8, 78), (33, 1, 51), lit, hull=0, bevel=0)
    cans = [B.toon("c%d" % i, [c[0], c[1], c[2], c[3]]) for i, c in enumerate((
        [(90, 30, 40), (170, 56, 56), (214, 90, 78), (246, 160, 130)], [(34, 56, 100), (58, 100, 160), (92, 140, 196), (170, 204, 236)],
        [(120, 84, 34), (190, 140, 52), (226, 182, 78), (250, 224, 150)], [(36, 76, 52), (60, 124, 76), (96, 166, 100), (170, 214, 160)]))]
    for row, z in enumerate((90, 73, 56)):
        B.box((-7, f - 3.2, z - 4), (33, 3, 2.2), lit_lo, hull=0, bevel=0)
        for i in range(4):
            x = -19 + i * 8.2
            mat = cans[(row + i) % 4]
            B.tube((x, f - 4, z - 2.5), (x, f - 4, z + 7.5), 2.9, mat, hull=0.8)
            B.tube((x, f - 4, z + 7.5), (x, f - 4, z + 9), 2.0, steel, hull=0.6)
            B.box((x, f - 3.6, z - 6.6), (4, 1, 2), B.flat("tag", (232, 214, 150)), hull=0, bevel=0)
    B.box((20, f - 1, 76), (11, 3, 38), steel, bevel=1.0)
    for i in range(4):
        B.box((20, f - 3, 90 - i * 7), (6, 1.5, 4), B.flat("btn%d" % i, [(232, 90, 76), (226, 214, 190), (226, 214, 190), (110, 210, 140)][i]), hull=0.6, bevel=0)
    B.box((20, f - 3, 61), (2, 1.5, 7), B.INK, hull=0, bevel=0)
    B.box((-7, f - 0.5, 30), (38, 2, 15), dark, bevel=0.5)
    B.box((-7, f - 2.5, 34), (34, 2.5, 5), steel, bevel=0.8)
    B.box((0, f - 0.6, 15), (w - 8, 1.4, 3), steel, hull=0, bevel=0)
    B.render(OUT, "vending", 80, 128)

def restroom():
    rnd = random.Random(7)
    grime = [(30, 26, 38), (48, 46, 52), (66, 66, 68), (84, 86, 84)]
    blocks = [B.toon("blk%d" % i, [(c - 46, c - 40, c - 20) for c in (v - 14, v, v + 14, v + 24)], patch=grime, patch_scale=0.035, patch_at=0.6) for i, v in enumerate((136, 146, 155))]
    tiles = [B.toon("tile%d" % i, [(v - 24, v - 24, v - 4), (v - 6, v - 2, v + 24), (v + 10, v + 18, v + 46), (v + 30, v + 40, v + 70)]) for i, v in enumerate((46, 52, 58))]
    frame = B.toon("frame", [(66, 68, 92), (116, 122, 146), (160, 166, 188), (206, 212, 232)])
    mortar = B.flat("mortar", (62, 64, 86))
    W, D, H = 268, 64, 120
    f = -D / 2
    B.box((0, 0, H / 2 + 4), (W, D, H), mortar, bevel=0)
    for row in range(10):
        z = 10 + row * 12
        x = -W / 2 + (0 if row % 2 else -12)
        while x < W / 2:
            x0, x1 = max(x, -W / 2), min(x + 24, W / 2)
            if x1 - x0 > 3:
                B.box(((x0 + x1) / 2, f - 0.8, z), (x1 - x0 - 1.4, 2, 10.6), blocks[rnd.randrange(3)], hull=0, bevel=0.5)
            x += 24
    B.box((0, 0, 3), (W + 6, D + 8, 7), B.STONE, bevel=1.5)
    B.box((0, 0, H + 6), (W + 12, D + 16, 7), frame, bevel=1.5)
    # roof: rows of overlapping tiles up to the ridge, gable ends behind them
    y0, z0, y1, z1 = f - 20, H + 8, 8, H + 62
    B.quad([(-W / 2 - 16, y0, z0), (W / 2 + 16, y0, z0), (W / 2 - 4, y1, z1), (-W / 2 + 4, y1, z1)], tiles[0])
    rows, slope = 6, math.atan2(z1 - z0, y1 - y0)
    for r in range(rows):
        t = (r + 0.5) / rows
        half = W / 2 + 16 - 20 * t
        x = -half + (6 if r % 2 else 0)
        while x + 11 <= half:
            B.box((x + 6, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t + 1.5 + r * 0.05), (11.4, (z1 - z0) / math.sin(slope) / rows + 2.5, 3.2),
                  tiles[rnd.randrange(3)], rot=Euler((slope - 0.07, 0, 0)), hull=0.7, bevel=1.2)
            x += 12
    B.tube((-W / 2 + 2, y1, z1 + 2), (W / 2 - 2, y1, z1 + 2), 4.5, tiles[1])
    B.tube((-W / 2 - 16, y0, z0), (W / 2 + 16, y0, z0), 2.6, frame)

    def door(x, cols, ajar):
        paint = B.toon("door%d" % x, cols)
        warm = B.flat("warm", (246, 188, 112))
        for dx in (-23, 23):
            B.box((x + dx, f - 3, 44), (6, 5, 80), frame, bevel=1.0)
        B.box((x, f - 3, 86), (52, 5, 7), frame, bevel=1.0)
        B.box((x, f - 2.2, 43), (40, 1, 78), warm if ajar else B.INK, hull=0, bevel=0)
        hinge = B.empty((x - 20, f - 4, 0))
        B.box((20, 0, 43), (39, 3, 77), paint, hinge, bevel=0.6)
        B.box((20, -2, 68), (24, 1.5, 18), B.flat("pane", (122, 144, 170)), hinge, hull=0.8, bevel=0)
        B.box((20, -3, 68), (2, 1, 18), paint, hinge, hull=0, bevel=0)
        B.box((20, -2, 44), (27, 1.5, 20), paint, hinge, hull=0.8, bevel=0.6)
        for z in (24, 19, 14):
            B.box((20, -2, z), (24, 1.6, 2), B.INK, hinge, hull=0, bevel=0)
        B.box((20, -2, 8), (34, 1.6, 7), B.STEEL, hinge, hull=0.6, bevel=0.4)
        B.box((32, -3, 46), (4, 3, 12), B.STEEL, hinge, hull=0.6, bevel=0.4)
        B.tube((31, -5, 49), (23, -5, 49), 1.6, B.STEEL, hinge, 0.6)
        if ajar:
            hinge.rotation_euler.z = math.radians(-19)
        B.box((x, f - 9, 2), (54, 12, 5), B.STONE, bevel=1.0)

    door(-82, [(30, 46, 78), (48, 72, 108), (68, 98, 136), (104, 134, 166)], False)
    door(82, [(58, 28, 50), (92, 46, 72), (122, 64, 90), (156, 94, 114)], True)
    for k, x in enumerate((-24, 24)):
        B.box((x, f - 3, 90), (38, 8, 5), frame, bevel=1.0)
        B.box((x, f - 3, 65), (32, 4, 46), frame, bevel=1.0)
        for i, c in enumerate([(250, 196, 128), (232, 172, 108), (204, 142, 92), (170, 112, 80)]):
            B.box((x, f - 5.4, 51 + i * 9.5), (24, 0.6, 9.6), B.flat("glow%d%d" % (k, i), c), hull=0, bevel=0)
        for dx in (-7, 0, 7):
            B.tube((x + dx, f - 8, 46), (x + dx, f - 8, 85), 1.2, B.INK, hull=0)
        B.box((x, f - 8, 68), (25, 1.5, 2.6), B.INK, hull=0, bevel=0)
        B.box((x, f - 5, 40), (40, 10, 5), frame, bevel=1.0)
    for x, col in ((-82, (96, 156, 226)), (82, (226, 116, 154))):
        B.box((x, f - 3, 103), (20, 3, 22), B.flat("signbg", (34, 30, 46)), hull=1.0, bevel=1.0)
        m = B.flat("fig%d" % x, col)
        B.ball((x, f - 5.5, 110), 2.8, m, hull=0)
        if x < 0:
            B.box((x, f - 5, 103), (8, 1, 8), m, hull=0, bevel=0)
            for dx in (-2.4, 2.4):
                B.box((x + dx, f - 5, 96), (3, 1, 7), m, hull=0, bevel=0)
        else:
            B.quad([(x - 2, f - 5, 107), (x + 2, f - 5, 107), (x + 7, f - 5, 97), (x - 7, f - 5, 97)], m)
            for dx in (-2.4, 2.4):
                B.box((x + dx, f - 5, 95), (2.4, 1, 5), m, hull=0, bevel=0)
    B.box((0, f - 6, 112), (3, 12, 3), B.INK, hull=0, bevel=0)
    B.box((0, f - 12, 104), (14, 9, 17), B.flat("lantern", (255, 216, 142)), bevel=2.0)
    B.box((0, f - 12, 112), (20, 13, 5), B.toon("cap", [(38, 36, 54), (66, 64, 86), (96, 96, 120), (140, 142, 164)]), bevel=1.5)
    for _ in range(330):  # ivy up the right corner
        t = rnd.random() ** 1.7
        B.ball((W / 2 - abs(rnd.gauss(0, 10)) + 2, f - 2 - rnd.random() * 2, 6 + t * 92), 1.4 + rnd.random() * 1.4,
               B.toon("ivy%d" % _, [(24, 46, 42), (44, 76, 58), (66, 106, 74), (102, 142, 96)]), hull=0.6)
    B.render(OUT, "restroom", 340, 236, below=52)

MODELS = {"seesaw": seesaw, "slide": slide, "bicycle": bicycle, "vending": vending, "restroom": restroom}
for name in NAMES or list(MODELS):
    B.reset()
    MODELS[name]()
    print("DONE", name, flush=True)

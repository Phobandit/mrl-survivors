"""The gun and grenade icons and the deployables, redone to match the police / military shield: gunmetal,
olive and stencil paint, rails, vents, hazard tape and scratches.
blender -b --factory-startup -P tools/fx_art/blender_icons.py -- <out_dir>"""
import os, math, random
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender_weapons.py"), encoding="utf-8").read().split("for fn in (pistol")[0])

GRIM = {
    "gun": [(16, 16, 28), (32, 34, 52), (58, 62, 86), (112, 120, 150)],
    "steel": [(44, 48, 68), (80, 88, 114), (128, 140, 168), (204, 214, 232)],
    "wood": [(34, 20, 24), (60, 38, 36), (92, 62, 48), (132, 98, 72)],
    "pink": [(60, 18, 52), (104, 30, 86), (158, 50, 120), (214, 112, 170)],
    "gold": [(66, 46, 22), (120, 88, 28), (178, 138, 40), (224, 192, 96)],
    "green": [(22, 30, 22), (40, 52, 34), (66, 82, 48), (108, 124, 76)],
    "blue": [(14, 20, 44), (26, 38, 72), (44, 62, 108), (86, 112, 160)],
    "red": [(70, 12, 28), (130, 22, 38), (196, 40, 46), (246, 112, 96)],
}
_start = start


def start():
    M = _start()
    for key, ramp in GRIM.items():
        M[key] = B.toon("grim_" + key, ramp, patch=[tuple(int(c * 0.8) for c in p) for p in ramp],
                        patch_scale=0.16, patch_at=0.62)
    return M


def tape(M, x0, x1, z, h, y=-6.5):
    """Yellow and black hazard tape."""
    box(M, (x0 + x1) / 2, z, x1 - x0, h, "gold", 1.5, y=y, bevel=0)
    x = x0 + 1.5
    while x < x1 - 2:
        plate(M, [(x, z - h / 2), (x + 2, z - h / 2), (x + 3.6, z + h / 2), (x + 1.6, z + h / 2)], "gun", 1.0, y=y - 1.0)
        x += 4.5


def scratches(M, seed, x0, x1, z0, z1, y):
    r = random.Random(seed)
    for _ in range(5):
        x, z = r.uniform(x0, x1), r.uniform(z0, z1)
        rod(M, (x, z), (x + r.uniform(2, 4), z + r.uniform(-2, 2)), 0.35, "steel", y=y)


def grim_pistol(M):
    pistol(M)
    box(M, 6, 36, 20, 2, "gun", 5)                       # top rail
    for x in (-1, 3, 7, 11, 15):
        box(M, x, 37.4, 2, 1.6, "gun", 5, bevel=0)
    box(M, 12, 20.5, 12, 4, "gun", 5)                    # under-barrel lamp
    B.ball((19, -1, 20.5), 2.0, M["red"], hull=0.5)
    tape(M, -15, -5, 13, 4, y=-5)
    scratches(M, 1, -10, 14, 28, 32, -5)


def grim_shotgun(M):
    shotgun(M)
    for x in (2, 8, 14, 20):
        box(M, x, 35, 3, 2.4, "gun", 5, bevel=0)         # heat shield slots
    rod(M, (0, 35), (24, 35), 1.4, "steel")
    box(M, 31, 31, 4, 9, "gun", 8)                       # breacher muzzle
    for z in (28, 34):
        box(M, 34, z, 3, 2.6, "steel", 8, bevel=0.6)     # breacher teeth
    tape(M, -30, -18, 24, 4, y=-5)
    for i in range(3):
        box(M, -10 + i * 3.2, 32, 2.2, 5, "red", 2, y=-7)  # shells on the receiver
    scratches(M, 2, -8, 14, 26, 30, -6)


def grim_smg(M):
    smg(M)
    for x in (-8, -3, 2, 7):
        box(M, x, 33.5, 2.4, 3, "gun", 10.5, bevel=0)    # vents
    rod(M, (26, 31), (35, 31), 3.8, "gun")               # suppressor
    for x in (28, 31, 34):
        rod(M, (x, 31), (x + 0.8, 31), 4.2, "steel")
    B.ring((4, -5.5, 25), 5.5, 2.2, M["gun"], hull=0.8)  # drum
    B.ball((4, -6, 25), 2.2, M["steel"], hull=0.4)
    tape(M, -14, -6, 15, 4, y=-5)
    scratches(M, 3, -12, 12, 28, 34, -6)


def grim_rifle(M):
    rifle(M)
    box(M, 14, 20, 5, 10, "gun", 5)                      # foregrip
    box(M, 16, 34, 18, 2, "gun", 5)
    for x in (10, 14, 18, 22):
        box(M, x, 35.6, 2, 1.8, "gun", 5, bevel=0)
    B.ball((13.5, -2, 39), 2.6, M["red"], hull=0.6)      # scope glass
    box(M, 39, 29, 5, 7, "gun", 6)
    tape(M, -32, -22, 25, 4, y=-5)
    scratches(M, 4, -10, 20, 26, 31, -6)


def grim_launcher(M):
    launcher(M)
    tape(M, -20, -10, 30, 13, y=-9)
    box(M, 4, 30, 14, 7, "gun", 2, y=-9)                  # ID plate
    for x in (0, 4, 8):
        box(M, x, 30, 2, 5, "steel", 1, y=-10.5, bevel=0)
    for z in (26, 34):
        plate(M, [(24, z - 1.6), (31, z), (24, z + 1.6)], "steel", 3)
    box(M, -2, 45, 3, 3, "red", 3)
    scratches(M, 5, -8, 14, 25, 36, -10)


def grim_grenade(M):
    grenade(M)
    tape(M, -13, 13, 21, 6, y=-15)
    B.ball((0, -16, 13), 3.4, M["red"], hull=0.6)
    scratches(M, 6, -9, 7, 12, 30, -15)


def drone(M):
    for s in (-1, 1):
        plate(M, [(s * 6, 20), (s * 25, 24), (s * 27, 29), (s * 8, 27)], "gun", 4)
        rod(M, (s * 17, 31), (s * 31, 31), 1.2, "steel")   # rotor
        rod(M, (s * 24, 27), (s * 24, 31), 1.6, "gun")
        B.ball((s * 26, -3, 25), 1.8, M["red" if s < 0 else "blue"], hull=0.5)
    B.ball((0, 0, 21), 11.0, M["blue"], hull=1.0)
    box(M, 0, 29, 14, 5, "gun", 12)
    B.ball((0, -11, 20), 4.6, M["gun"], hull=0.7)
    B.ball((0, -15, 20), 2.6, M["red"], hull=0.4)
    rod(M, (0, 10), (0, 5), 1.6, "steel")


def turret_base(M):
    for x in (-18, 18):
        rod(M, (0, 20), (x, 5), 2.6, "gun")
        box(M, x, 4, 8, 4, "steel", 8)
    rod(M, (0, 20), (0, 4), 2.6, "gun", y=-5)
    box(M, 0, 21, 16, 9, "green", 10)
    tape(M, -8, 8, 20, 4, y=-6.5)
    rod(M, (0, 25), (0, 29), 4.0, "steel")


def turret_head(M):
    box(M, -4, 21, 24, 15, "green", 12)
    box(M, -17, 21, 5, 11, "gun", 10)
    for z in (17.5, 24.5):
        rod(M, (7, z), (24, z), 2.2, "gun")
        rod(M, (22, z), (27, z), 2.8, "steel")
    box(M, 9, 21, 4, 13, "gun", 11)
    B.ball((-1, -7, 24), 2.8, M["red"], hull=0.5)
    tape(M, -15, -4, 16, 4, y=-7)
    box(M, -8, 30, 10, 3, "gun", 6)


def mine(M):
    B.ball((0, 0, 10), 15.0, M["green"], hull=1.0)
    box(M, 0, 4, 34, 7, "gun", 20)
    tape(M, -15, 15, 5, 5, y=-12)
    for a in (30, 90, 150):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        rod(M, (c * 12, 10 + s * 12), (c * 21, 10 + s * 21), 1.6, "steel")
    B.ball((0, -14, 16), 4.5, M["red"], hull=0.7)


for name, fn in (("pistol", grim_pistol), ("shotgun", grim_shotgun), ("smg", grim_smg), ("rifle", grim_rifle),
                 ("launcher", grim_launcher), ("grenade", grim_grenade), ("drone", drone),
                 ("turret_base", turret_base), ("turret_head", turret_head), ("mine", mine)):
    M = start()
    fn(M)
    B.SS = 12
    B.render(OUT, name, 84, 60, 1, None, below=0)

"""Put the weapon icons, carried weapons, deployed objects and projectile sprites into assets/weapons.
python -I tools/fx_art/install_sprites.py <object_render_dir>
Icons come from shots/fx_painted (paint.py); the great-axe has its own installer (install_axe.py).
Projectiles are two layers: "_tint" is grey and gets the shot's colour, "_core" is drawn as it is."""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "stage_art")); sys.dont_write_bytecode = True
import numpy as np
from PIL import Image, ImageDraw
import kit

ROOT = os.path.join(HERE, "..", "..")
OUT = os.path.join(ROOT, "assets", "weapons")
os.makedirs(os.path.join(OUT, "shots"), exist_ok=True)


def trim(im):
    return im.crop(im.getbbox())


# icons
for wid in ("pistol", "shotgun", "smg", "rifle", "launcher", "riot_shield", "rapier", "grenade"):
    name = wid + ("_render" if wid == "grenade" else "")  # the repaint smooths away the grenade's ridges
    trim(Image.open(os.path.join(ROOT, "shots", "fx_painted", name + ".png")).convert("RGBA")).save(os.path.join(OUT, wid + "_c.png"))

# carried rapier: the icon turned so the blade lies along +x
icon = Image.open(os.path.join(OUT, "rapier_c.png")).convert("RGBA")
a = np.array(icon.getchannel("A")) > 0
ys, xs = np.nonzero(a)
cov = np.cov(np.stack([xs, -ys]))
vals, vecs = np.linalg.eigh(cov)
v = vecs[:, -1] * (1 if vecs[0, -1] > 0 else -1)
ang = math.degrees(math.atan2(v[1], v[0]))
big = icon.resize((icon.width * 8, icon.height * 8), Image.NEAREST).rotate(-ang, Image.NEAREST, expand=True)
held = trim(Image.fromarray(np.array(big)[4::8, 4::8], "RGBA"))
held.save(os.path.join(OUT, "rapier_c_held.png"))
ha = np.array(held.getchannel("A")) > 0
print("rapier held", held.size, "blade row", round(float(np.nonzero(ha[:, held.width * 2 // 3:])[0].mean()), 1))

# deployed objects, straight from the models (too small to repaint)
for name in ("turret_base", "turret_head", "drone", "mine", "shield"):
    im = trim(kit.rim(trim(kit.pixel(os.path.join(sys.argv[1], name + "_00.png")))))
    im.save(os.path.join(OUT, name + "_c.png"))
    print(name, im.size)

# projectiles, flying towards +x
INK, DARK, MID, LIGHT = 18, 150, 215, 255


def shot(name, w, h, tint, core):
    t = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    tint(ImageDraw.Draw(t), w, h // 2)
    t = np.array(t)
    for _ in range(2):
        solid = np.pad(t[..., 3] > 0, 1)
        ring = (np.roll(solid, 1, 0) | np.roll(solid, -1, 0) | np.roll(solid, 1, 1) | np.roll(solid, -1, 1))[1:-1, 1:-1] & (t[..., 3] == 0)
        t[ring] = (INK, INK, INK, 255)
    core(ImageDraw.Draw(c), w, h // 2)
    Image.fromarray(t, "RGBA").save(os.path.join(OUT, "shots", name + "_tint.png"))
    c.save(os.path.join(OUT, "shots", name + "_core.png"))


def g(v):
    return (v, v, v, 255)


WHITE, CREAM = (255, 255, 255, 255), (255, 246, 232, 255)


def orb_t(d, w, m):
    cx = w - 9
    d.polygon([(cx - 2, m - 6), (cx - 17, m), (cx - 2, m + 6)], fill=g(DARK))
    d.ellipse([cx - 6, m - 6, cx + 6, m + 6], fill=g(MID))
    d.ellipse([cx - 4, m - 5, cx + 5, m + 4], fill=g(LIGHT))
    for x, y in ((4, -4), (9, 5)):
        d.point([(x, m + y), (x + 1, m + y)], fill=g(LIGHT))


def orb_c(d, w, m):
    cx = w - 9
    d.ellipse([cx - 2, m - 3, cx + 3, m + 2], fill=WHITE)
    d.line([(cx - 9, m), (cx - 3, m)], fill=CREAM)


def shard_t(d, w, m):
    d.polygon([(w - 2, m), (w - 11, m - 4), (2, m), (w - 11, m + 4)], fill=g(MID))
    d.polygon([(w - 2, m), (w - 11, m - 4), (w - 20, m - 1)], fill=g(LIGHT))
    d.polygon([(w - 12, m + 1), (2, m), (w - 11, m + 4)], fill=g(DARK))


def shard_c(d, w, m):
    d.line([(w - 15, m), (w - 5, m)], fill=WHITE)
    d.point([(w - 9, m - 1), (w - 8, m - 1)], fill=WHITE)


def ball_t(d, w, m):
    cx = w // 2
    pts = []
    for i in range(16):
        r = 12 if i % 2 == 0 else 7.5
        a = i * math.pi / 8
        pts.append((cx + r * math.cos(a), m + r * math.sin(a)))
    d.polygon(pts, fill=g(MID))
    d.ellipse([cx - 7, m - 7, cx + 7, m + 7], fill=g(LIGHT))


def ball_c(d, w, m):
    cx = w // 2
    d.ellipse([cx - 4, m - 4, cx + 3, m + 3], fill=WHITE)
    d.arc([cx - 9, m - 9, cx + 9, m + 9], 200, 320, fill=CREAM)


def flask_t(d, w, m):
    d.ellipse([3, m - 7, 17, m + 7], fill=g(MID))
    d.ellipse([5, m - 5, 13, m + 2], fill=g(LIGHT))
    d.rectangle([16, m - 3, 22, m + 3], fill=g(DARK))


def flask_c(d, w, m):
    d.rectangle([22, m - 3, 24, m + 3], fill=(170, 130, 90, 255))
    d.line([(6, m - 3), (9, m - 5)], fill=WHITE)


def arc_pts(cx, m, r, a0, a1, n=14):
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / n), m + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]


def crescent(d, w, m, outer, inner_shift, fill):
    cx = w - 3 - outer
    o = arc_pts(cx, m, outer, -1.25, 1.25)
    inner = [(x - inner_shift * math.sin(math.pi * i / (len(o) - 1)), y) for i, (x, y) in enumerate(o)]
    d.polygon(o + inner[::-1], fill=fill)


def cres_t(d, w, m):
    crescent(d, w, m, 24, 13, g(MID))
    crescent(d, w, m, 24, 8, g(LIGHT))
    for y in (-14, 0, 13):
        d.line([(1, m + y), (9, m + y)], fill=g(DARK))


def cres_c(d, w, m):
    crescent(d, w, m, 24, 4, WHITE)


def bullet_t(d, w, m):
    d.polygon([(w - 2, m), (w - 8, m - 3), (1, m), (w - 8, m + 3)], fill=g(MID))
    d.polygon([(w - 2, m), (w - 8, m - 3), (w - 18, m), (w - 8, m + 3)], fill=g(LIGHT))


def bullet_c(d, w, m):
    d.polygon([(w - 3, m), (w - 7, m - 1), (w - 14, m), (w - 7, m + 1)], fill=WHITE)


def shell_t(d, w, m):
    d.ellipse([w - 13, m - 5, w - 2, m + 5], fill=g(MID))  # the coloured nose
    d.ellipse([w - 10, m - 4, w - 5, m], fill=g(LIGHT))
    for x, r in ((9, 4), (4, 3), (0, 2)):  # smoke puffs behind
        d.ellipse([x, m - r, x + 2 * r, m + r], fill=(130, 130, 130, 170))


def shell_c(d, w, m):
    d.rectangle([w - 21, m - 4, w - 12, m + 4], fill=(201, 162, 74, 255))
    d.line([(w - 21, m - 3), (w - 12, m - 3)], fill=(255, 232, 160, 255))
    d.rectangle([w - 21, m - 4, w - 19, m + 4], fill=(138, 106, 42, 255))
    d.line([(w - 21, m + 5), (w - 12, m + 5)], fill=(40, 22, 30, 255))


shot("orb", 34, 19, orb_t, orb_c)
shot("shard", 36, 15, shard_t, shard_c)
shot("ball", 31, 31, ball_t, ball_c)
shot("flask", 30, 21, flask_t, flask_c)
shot("crescent", 32, 53, cres_t, cres_c)
shot("bullet", 36, 13, bullet_t, bullet_c)
shot("shell", 36, 17, shell_t, shell_c)

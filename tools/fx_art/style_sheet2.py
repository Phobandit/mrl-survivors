"""Second mock-up: clean anime effects with shaded smoke, drawn with the same four-tone ramps, upper-left light
and dark ink as the game's gems and props. Weapons come from blender_weapons.py's renders.
Usage: python -I tools/fx_art/style_sheet2.py <weapon_render_dir>"""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = sys.argv[1]
INK = (18, 10, 28, 255)
# ramps: shadow, mid, light, glint (hue-shifted like the gems)
PINK = [(104, 20, 112), (206, 44, 148), (255, 122, 196), (255, 232, 246)]
FIRE = [(150, 52, 70), (232, 124, 60), (255, 196, 86), (255, 248, 214)]
SMOKE = [(44, 36, 64), (70, 62, 96), (104, 96, 132), (146, 140, 172)]
RED = [(86, 18, 66), (164, 30, 82), (232, 72, 104), (255, 226, 222)]
STEEL = [(74, 72, 110), (126, 134, 170), (184, 196, 224), (240, 246, 255)]
BRASS = [(108, 62, 38), (168, 112, 46), (228, 176, 70), (255, 232, 160)]
L = np.array([-0.55, -0.63, 0.55]); L /= np.linalg.norm(L)  # screen y points down
CW, CH = 220, 170


def layer():
    return Image.new("RGBA", (CW, CH))


def outlined(im, col=INK):
    a = im.getchannel("A").point(lambda v: 255 if v > 0 else 0)
    ring = ImageChops.subtract(a.filter(ImageFilter.MaxFilter(3)), a)
    out = layer()
    out.paste(col, mask=ring)
    out.alpha_composite(im)
    return out


def lobes(circles, ramp, alpha=255):
    """A cluster of lit spheres (nearest wins), banded into the ramp: the toon shader, in 2D."""
    yy, xx = np.mgrid[0:CH, 0:CW]
    depth = np.full((CH, CW), -1e9)
    tone = np.zeros((CH, CW), int)
    hit = np.zeros((CH, CW), bool)
    for cx, cy, r, z in circles:
        dx, dy = (xx - cx) / r, (yy - cy) / r
        q = 1 - dx * dx - dy * dy
        nz = np.sqrt(np.clip(q, 0, 1))
        d = z + nz * r
        take = (q > 0) & (d > depth)
        v = (dx * L[0] + dy * L[1] + nz * L[2]) * 0.5 + 0.5
        t = (v > 0.44).astype(int) + (v > 0.66) + (v > 0.9)
        edge = take & (q < 0.2) & hit & (dy + dx < 0.2)   # a dark seam where one lobe overlaps another
        tone[take] = t[take]
        tone[edge] = 0
        depth[take] = d[take]
        hit |= take
    rgba = np.zeros((CH, CW, 4), np.uint8)
    for i, c in enumerate(ramp):
        rgba[hit & (tone == i)] = (*c, alpha)
    return Image.fromarray(rgba)


def cluster(x, y, r, seed, n=8):
    rnd = random.Random(seed)
    out = [(x, y, r * 0.7, 0)]
    for i in range(n):
        a = i * 2 * math.pi / n + rnd.uniform(-.25, .25)
        q = r * rnd.uniform(.36, .52)
        out.append((x + math.cos(a) * r * .62, y + math.sin(a) * r * .55, q, rnd.uniform(-r * .3, r * .3)))
    return out


def poly(d, pts, col):
    d.polygon([(round(x), round(y)) for x, y in pts], fill=col)


def flame(d, x, y, ang, length, width, ramp, prongs=5, spread=1.2):
    """A pointed anime muzzle burst, three nested bands and a white heart."""
    for k, (scale, col) in enumerate(((1.0, ramp[1]), (0.72, ramp[2]), (0.45, ramp[3]))):
        pts = [(x, y - width * scale * .35)]
        for i in range(prongs):
            a = ang - spread / 2 + spread * i / (prongs - 1)
            r = length * scale * (1.0 if i == prongs // 2 else (0.72 if i % 2 else 0.86))
            pts.append((x + math.cos(a) * r, y + math.sin(a) * r))
            if i < prongs - 1:
                b = a + spread / (prongs - 1) / 2
                pts.append((x + math.cos(b) * r * .42, y + math.sin(b) * r * .42))
        pts.append((x, y + width * scale * .35))
        poly(d, pts, col)


def bolt(d, x, y, ang, length, w, ramp):
    c, s = math.cos(ang), math.sin(ang)
    P = lambda u, v: (x + c * u - s * v, y + s * u + c * v)
    poly(d, [P(w * 1.6, 0), P(-w * .4, w), P(-length, 0), P(-w * .4, -w)], ramp[1])
    poly(d, [P(w * 1.2, 0), P(-w * .4, w * .62), P(-length * .62, 0), P(-w * .4, -w * .62)], ramp[2])
    poly(d, [P(w * .7, 0), P(-w * .5, w * .32), P(-length * .24, 0), P(-w * .5, -w * .32)], ramp[3])
    for u, v in ((-length - 5, -1), (-length - 11, 1)):
        d.line([P(u, v), P(u + 3, v)], fill=ramp[1])


def burst(d, x, y, r, ramp, n=4, a0=0.4):
    for scale, col in ((1.0, ramp[1]), (0.68, ramp[2]), (0.36, ramp[3])):
        pts = []
        for i in range(n * 2):
            q = r * scale * (1.0 if i % 2 == 0 else .28)
            a = a0 + i * math.pi / n
            pts.append((x + math.cos(a) * q, y + math.sin(a) * q))
        poly(d, pts, col)


def crescent(d, x, y, r, a0, a1, thick, col, inset=0.0):
    out, inn = [], []
    for i in range(29):
        t = i / 28.0
        a = a0 + (a1 - a0) * t
        w = thick * math.sin(math.pi * min(1.0, t * 1.12 + 0.02)) ** 0.8
        out.append((x + math.cos(a) * (r - inset * w), y + math.sin(a) * (r - inset * w)))
        inn.append((x + math.cos(a) * (r - w), y + math.sin(a) * (r - w)))
    poly(d, out + inn[::-1], col)


def sparks(d, x, y, r0, r1, n, seed, ramp, a0=0.0, a1=6.28, size=2):
    rnd = random.Random(seed)
    for _ in range(n):
        a, r = rnd.uniform(a0, a1), rnd.uniform(r0, r1)
        px, py = x + math.cos(a) * r, y + math.sin(a) * r
        col = rnd.choice(ramp[1:])
        d.line((px, py, px + math.cos(a) * size, py + math.sin(a) * size), fill=col)


def weapon(name):
    a = np.array(Image.open(os.path.join(SRC, name + "_00.png")).convert("RGBA")).astype(np.int64)
    h, w = a.shape[0] // 4, a.shape[1] // 4
    b = a.reshape(h, 4, w, 4, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, 16, 4)
    solid = b[..., 3] > 127
    key = np.where(solid, b[..., 0] * 65536 + b[..., 1] * 256 + b[..., 2], -1)
    votes = np.stack([((key == key[..., i:i + 1]) & solid).sum(-1) * solid[..., i] for i in range(16)], -1)
    best = np.take_along_axis(b, votes.argmax(-1)[..., None, None], 2)[:, :, 0]
    out = np.zeros((h, w, 4), np.uint8)
    cover = solid.sum(-1) >= 6
    out[cover] = best[cover]; out[cover, 3] = 255
    im = Image.fromarray(out)
    im = im.crop(im.getbbox())
    big = Image.new("RGBA", (im.width + 2, im.height + 2)); big.paste(im, (1, 1))
    edge = big.getchannel("A").filter(ImageFilter.MaxFilter(3))  # the same 1 px ink rim as the gems
    res = Image.new("RGBA", big.size, INK); res.putalpha(edge); res.alpha_composite(big)
    return res


def put(fg, im, x, y):
    fg.alpha_composite(im, (int(x - im.width / 2), int(y - im.height / 2)))


# ---------- cells ----------
def pistol_cell(bg):
    fg = layer(); d = ImageDraw.Draw(fg)
    flame(d, 62, 80, 0, 24, 12, PINK)
    for x in (112, 152):
        bolt(d, x, 80, 0, 22, 4, PINK)
    burst(d, 192, 80, 19, PINK)
    sparks(d, 192, 80, 16, 24, 9, 3, PINK)
    bg.alpha_composite(outlined(fg))
    put(bg, weapon("pistol"), 40, 84)


def shotgun_cell(bg):
    fg = layer(); d = ImageDraw.Draw(fg)
    flame(d, 66, 80, 0, 46, 22, FIRE, prongs=7, spread=1.7)
    for a in (-.34, -.17, 0, .17, .34):
        bolt(d, 66 + math.cos(a) * 124, 80 + math.sin(a) * 124, a, 17, 3.5, FIRE)
    bg.alpha_composite(outlined(fg))
    bg.alpha_composite(outlined(lobes(cluster(80, 58, 11, 1, 6) + cluster(84, 104, 9, 2, 6), SMOKE, 215)))
    put(bg, weapon("shotgun"), 38, 82)


def boom_cell(bg):
    y = 90
    f1 = layer(); d = ImageDraw.Draw(f1)
    burst(d, 34, y, 30, FIRE, n=8, a0=.2)
    bg.alpha_composite(outlined(f1))
    bg.alpha_composite(outlined(lobes(cluster(98, y, 34, 21), FIRE)))
    core = layer(); d = ImageDraw.Draw(core)
    burst(d, 94, y - 5, 17, FIRE, n=6, a0=.5)
    bg.alpha_composite(core)
    bg.alpha_composite(outlined(lobes(cluster(174, y - 8, 38, 31, 9), SMOKE)))
    bg.alpha_composite(outlined(lobes(cluster(181, y + 8, 15, 32, 6), FIRE)))
    fx = layer(); d = ImageDraw.Draw(fx)
    sparks(d, 98, y, 40, 52, 14, 5, FIRE, size=4)
    sparks(d, 172, y - 6, 42, 56, 12, 6, FIRE, size=3)
    for x, yy, s in ((140, 46, 3), (206, 66, 2), (132, 122, 2), (196, 126, 3)):
        d.polygon([(x, yy), (x + s, yy + 1), (x + 1, yy + s)], fill=BRASS[1])
    bg.alpha_composite(outlined(fx))


def slash_cell(bg):
    fg = layer(); d = ImageDraw.Draw(fg)
    x, y, a0, a1 = 72, 90, -1.25, 1.15
    crescent(d, x, y, 78, a0, a1, 34, RED[0])
    crescent(d, x, y, 77, a0 + .1, a1, 27, RED[1], 0.04)
    crescent(d, x, y, 76, a0 + .3, a1, 19, RED[2], 0.06)
    crescent(d, x, y, 75, a0 + .75, a1, 10, RED[3], 0.08)
    for r, b0, b1 in ((86, -.9, -.25), (90, .1, .6), (54, -.55, .05)):
        d.arc((x - r, y - r, x + r, y + r), math.degrees(b0), math.degrees(b1), fill=RED[2])
    sparks(d, x, y, 80, 94, 12, 8, RED, a0, a1, 3)
    bg.alpha_composite(outlined(fg))
    axe = weapon("greataxe").rotate(-105, expand=True, resample=Image.NEAREST)
    put(bg, axe, x + math.cos(a1) * 46, y + math.sin(a1) * 46)


def main():
    ground = Image.open(os.path.join(ROOT, "assets/stages/meadow/ground.png")).convert("RGBA")
    def tile(w, h):
        t = Image.new("RGBA", (w, h))
        for x in range(0, w, ground.width):
            for y in range(0, h, ground.height):
                t.paste(ground, (x, y))
        return t
    font = ImageFont.truetype(os.path.join(ROOT, "assets/fonts/VT323-Regular.ttf"), 34)
    cells = [("pistol fire + hit", pistol_cell), ("shotgun blast", shotgun_cell), ("explosion (3 frames)", boom_cell), ("melee slash", slash_cell)]
    gap, head = 6, 40
    width = len(cells) * (CW * 2 + gap) + gap
    bot_h = 100
    sheet = Image.new("RGB", (width, head + CH * 2 + head + bot_h * 2 + gap), (14, 12, 20))
    d = ImageDraw.Draw(sheet)
    for i, (name, fn) in enumerate(cells):
        x = gap + i * (CW * 2 + gap)
        d.text((x + 8, 4), name, font=font, fill=(235, 235, 245))
        bg = tile(CW, CH)
        fn(bg)
        sheet.paste(bg.convert("RGB").resize((CW * 2, CH * 2), Image.NEAREST), (x, head))
    y = head + CH * 2
    d.text((gap + 8, y + 4), "weapons (new 3D models), beside Vixen and the XP gems at the same scale", font=font, fill=(235, 235, 245))
    w1 = width // 2 - gap
    bg = tile(w1, bot_h)
    x = 6
    idle = Image.open(os.path.join(ROOT, "assets/heroes/vixen_voss_c_idle.png")).convert("RGBA")
    for name in ("pistol", "shotgun", "smg", "rifle", "launcher", "riot_shield", "greataxe", "rapier", "grenade"):
        im = weapon(name)
        bg.alpha_composite(im, (x, (bot_h - im.height) // 2))
        x += im.width + 7
    print("weapon row width", x, "of", w1)
    sheet.paste(bg.convert("RGB").resize((w1 * 2, bot_h * 2), Image.NEAREST), (gap, y + head))
    side = tile(CW, 160)
    side.alpha_composite(idle.crop((0, 0, idle.width // 4, idle.height)), (10, 16))
    gem = Image.open(os.path.join(ROOT, "assets/pickups/gem0.png")).convert("RGBA")
    side.alpha_composite(gem.crop((0, 0, gem.width // 8, gem.height)), (130, 80))
    if x < w1 - 130:
        small = side.crop((0, 16, 170, 16 + bot_h + 40))
        bg.paste(small.crop((0, 0, 170, bot_h)), (w1 - 176, 0))
        sheet.paste(bg.convert("RGB").resize((w1 * 2, bot_h * 2), Image.NEAREST), (gap, y + head))
    sheet.save(os.path.join(ROOT, "shots/art_fx_styles2.png"))
    print(sheet.size)


main()

"""Mock-up sheet: three pixel styles for weapon effects and weapons, drawn at game size on the park ground, shown 2x.
Usage: python tools/fx_art/style_sheet.py"""
import math, os, random
from PIL import Image, ImageDraw, ImageChops, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CW, CH = 220, 160
COLS = ["pistol fire + hit", "shotgun blast", "explosion (3 frames)", "melee slash", "weapons"]
NAMES = ["1  Clean anime: flat bands, dark outline", "2  Foxfire glow: soft dithered light, no outline", "3  Grounded: casings, smoke, thin tracers"]
OUT = (26, 14, 36, 255)
WHITE = (255, 252, 244, 255)
PINK, PINK2 = (255, 110, 180, 255), (170, 40, 130, 255)
CREAM, GOLD = (255, 240, 190, 255), (240, 190, 90, 255)
ORANGE_SHELL = (255, 170, 80, 255)
SMOKE = [(150, 140, 168, 255), (112, 102, 134, 255), (80, 72, 104, 255)]
STEEL, STEEL2, STEEL3 = (206, 214, 230, 255), (128, 136, 160, 255), (70, 74, 100, 255)
WOOD = (140, 90, 56, 255)
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def layer():
    return Image.new("RGBA", (CW, CH), (0, 0, 0, 0))


def outlined(im, col=OUT):
    a = im.getchannel("A").point(lambda v: 255 if v > 120 else 0)
    ring = ImageChops.subtract(a.filter(ImageFilter.MaxFilter(3)), a)
    out = layer()
    out.paste(col, mask=ring)
    out.alpha_composite(im)
    return out


def glow(base, x, y, r, col, strength=0.8):
    px = base.load()
    for j in range(max(0, int(y - r)), min(CH, int(y + r) + 1)):
        for i in range(max(0, int(x - r)), min(CW, int(x + r) + 1)):
            k = 1.0 - math.hypot(i - x, j - y) / r
            if k <= 0:
                continue
            v = k * k * strength
            v = (int(v * 6) + (1 if (v * 6) % 1 > (BAYER[j % 4][i % 4] + 0.5) / 16 else 0)) / 6.0  # ordered dither
            if v > 0:
                p = px[i, j]
                px[i, j] = tuple(min(255, int(p[c] + col[c] * v)) for c in range(3)) + (255,)


def star(d, x, y, r1, r2, n, col, a0=0.0):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = a0 + i * math.pi / n
        pts.append((x + math.cos(a) * r, y + math.sin(a) * r))
    d.polygon(pts, fill=col)


def dart(d, x, y, ang, length, w, col):
    c, s = math.cos(ang), math.sin(ang)
    d.polygon([(x + c * w, y + s * w), (x - s * w, y + c * w), (x - c * length, y - s * length), (x + s * w, y - c * w)], fill=col)


def blob(d, x, y, r, col, seed, lumps=9):
    rnd = random.Random(seed)
    d.ellipse((x - r * .72, y - r * .72, x + r * .72, y + r * .72), fill=col)
    for i in range(lumps):
        a = i * 2 * math.pi / lumps + rnd.uniform(-.2, .2)
        q = r * rnd.uniform(.32, .46)
        cx, cy = x + math.cos(a) * r * .66, y + math.sin(a) * r * .66
        d.ellipse((cx - q, cy - q, cx + q, cy + q), fill=col)


def crescent(d, x, y, r, a0, a1, thick, col):
    out, inn = [], []
    for i in range(25):
        t = i / 24.0
        a = a0 + (a1 - a0) * t
        w = thick * math.sin(math.pi * min(1.0, t * 1.15 + 0.02)) ** 0.8
        out.append((x + math.cos(a) * r, y + math.sin(a) * r))
        inn.append((x + math.cos(a) * (r - w), y + math.sin(a) * (r - w)))
    d.polygon(out + inn[::-1], fill=col)


def pistol_gun(d, x, y, body, hi, grip):
    d.rectangle((x, y, x + 17, y + 4), fill=body)
    d.rectangle((x, y, x + 17, y + 1), fill=hi)
    d.polygon([(x + 1, y + 5), (x + 7, y + 5), (x + 5, y + 14), (x - 1, y + 14)], fill=grip)


# ---------- the five cells, per style ----------
def cell_pistol(s, bg):
    fg = layer(); d = ImageDraw.Draw(fg)
    gx, gy = 22, 78
    tx = 186
    if s == 0:
        star(d, gx + 26, gy + 2, 13, 4, 5, PINK)
        star(d, gx + 25, gy + 2, 8, 3, 5, WHITE)
        for x in (84, 126):
            dart(d, x, gy + 2, 0, 22, 4, PINK)
            dart(d, x, gy + 2, 0, 13, 2, WHITE)
        star(d, tx, gy + 2, 17, 4, 4, PINK, .4)
        star(d, tx, gy + 2, 10, 3, 4, WHITE, .4)
        pistol_gun(d, gx, gy, STEEL2, STEEL, PINK2)
        fg = outlined(fg)
    elif s == 1:
        for x, r in ((gx + 24, 20), (84, 14), (126, 14), (tx, 26)):
            glow(bg, x, gy + 2, r, PINK, 0.9)
        for x in (84, 126):
            for k in range(14):
                d.point((x - 6 - k * 2, gy + 2 + round(math.sin(k * .9) * 2)), fill=PINK if k % 3 else WHITE)
            d.ellipse((x - 4, gy - 1, x + 3, gy + 5), fill=PINK)
            d.ellipse((x - 2, gy, x + 1, gy + 3), fill=WHITE)
        d.polygon([(gx + 19, gy - 4), (gx + 36, gy + 2), (gx + 19, gy + 8), (gx + 25, gy + 2)], fill=WHITE)
        rnd = random.Random(4)
        for _ in range(16):
            a, r = rnd.uniform(0, 6.28), rnd.uniform(5, 18)
            x, y = tx + math.cos(a) * r, gy + 2 + math.sin(a) * r
            d.rectangle((x, y, x + 1, y + 1), fill=WHITE if r < 10 else PINK)
        d.ellipse((tx - 5, gy - 3, tx + 5, gy + 7), fill=WHITE)
        pistol_gun(d, gx, gy, STEEL3, STEEL2, PINK2)
    else:
        d.polygon([(gx + 18, gy), (gx + 34, gy + 2), (gx + 18, gy + 5)], fill=CREAM)
        d.polygon([(gx + 19, gy - 4), (gx + 23, gy + 1), (gx + 19, gy + 1)], fill=GOLD)
        d.polygon([(gx + 19, gy + 9), (gx + 23, gy + 4), (gx + 19, gy + 4)], fill=GOLD)
        for x in (90, 138):
            d.line((x - 34, gy + 2, x - 8, gy + 2), fill=(PINK2[0], PINK2[1], PINK2[2], 150))
            d.line((x - 8, gy + 2, x, gy + 2), fill=CREAM, width=2)
        for x, y in ((18, 64), (10, 96)):
            d.rectangle((x, y, x + 3, y + 1), fill=GOLD)
        for x, y, r in ((gx + 30, gy - 8, 4), (gx + 36, gy - 14, 3)):
            d.ellipse((x - r, y - r, x + r, y + r), fill=SMOKE[1][:3] + (140,))
        for a in (-2.4, -1.7, 2.6, 2.0, 3.14):
            d.line((tx + math.cos(a) * 4, gy + 2 + math.sin(a) * 4, tx + math.cos(a) * 14, gy + 2 + math.sin(a) * 14), fill=CREAM)
        d.ellipse((tx - 3, gy - 1, tx + 3, gy + 5), fill=WHITE)
        pistol_gun(d, gx, gy, STEEL3, STEEL2, (80, 56, 48, 255))
        fg = outlined(fg)
    bg.alpha_composite(fg)


def cell_shotgun(s, bg):
    fg = layer(); d = ImageDraw.Draw(fg)
    x0, y0 = 30, 80
    angs = [-.34, -.17, 0, .17, .34]
    if s == 0:
        d.polygon([(x0 + 14, y0), (x0 + 58, y0 - 24), (x0 + 46, y0 - 8), (x0 + 70, y0), (x0 + 46, y0 + 8), (x0 + 58, y0 + 24)], fill=ORANGE_SHELL)
        d.polygon([(x0 + 14, y0), (x0 + 42, y0 - 12), (x0 + 36, y0 - 3), (x0 + 52, y0), (x0 + 36, y0 + 3), (x0 + 42, y0 + 12)], fill=WHITE)
        for a in angs:
            x, y = x0 + math.cos(a) * 130, y0 + math.sin(a) * 130
            dart(d, x, y, a, 20, 4, ORANGE_SHELL); dart(d, x, y, a, 10, 2, WHITE)
        fg = outlined(fg)
    elif s == 1:
        glow(bg, x0 + 30, y0, 46, ORANGE_SHELL, 0.9)
        for a in angs:
            x, y = x0 + math.cos(a) * 130, y0 + math.sin(a) * 130
            glow(bg, x, y, 13, ORANGE_SHELL, 0.9)
            for k in range(2, 16):
                d.point((x - math.cos(a) * k * 2, y - math.sin(a) * k * 2), fill=ORANGE_SHELL)
            d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=CREAM)
        crescent(d, x0, y0, 56, -.7, .7, 13, CREAM)
    else:
        d.polygon([(x0 + 14, y0 - 2), (x0 + 50, y0 - 13), (x0 + 40, y0), (x0 + 50, y0 + 13), (x0 + 14, y0 + 2)], fill=CREAM)
        for x, y, r, c in ((x0 + 46, y0 - 14, 9, 1), (x0 + 58, y0 + 8, 11, 2), (x0 + 36, y0 + 16, 7, 1), (x0 + 66, y0 - 6, 6, 0)):
            blob(d, x, y, r, SMOKE[c][:3] + (190,), int(x))
        rnd = random.Random(7)
        for a in angs + [-.25, .09, .28]:
            r = rnd.uniform(90, 140)
            x, y = x0 + math.cos(a) * r, y0 + math.sin(a) * r
            d.line((x - math.cos(a) * 16, y - math.sin(a) * 16, x - math.cos(a) * 3, y - math.sin(a) * 3), fill=GOLD[:3] + (130,))
            d.rectangle((x - 1, y - 1, x + 1, y + 1), fill=CREAM)
        d.rectangle((x0 - 12, y0 + 22, x0 - 6, y0 + 25), fill=(200, 70, 80, 255))
        d.rectangle((x0 - 6, y0 + 22, x0 - 4, y0 + 25), fill=GOLD)
        fg = outlined(fg)
    d = ImageDraw.Draw(fg)
    d.rectangle((x0 - 18, y0 - 3, x0 + 14, y0), fill=STEEL2)
    d.rectangle((x0 - 18, y0, x0 + 8, y0 + 3), fill=STEEL3)
    d.polygon([(x0 - 18, y0 - 3), (x0 - 18, y0 + 3), (x0 - 28, y0 + 9), (x0 - 29, y0 + 3)], fill=WOOD)
    bg.alpha_composite(fg)


def cell_boom(s, bg):
    fg = layer(); d = ImageDraw.Draw(fg)
    xs, y = [36, 98, 176], 84
    if s == 0:
        star(d, xs[0], y, 26, 11, 8, GOLD); star(d, xs[0], y, 17, 8, 8, WHITE)
        blob(d, xs[1], y, 34, GOLD, 2); blob(d, xs[1], y - 3, 25, CREAM, 3); blob(d, xs[1] - 3, y - 6, 13, WHITE, 4)
        blob(d, xs[2], y - 6, 36, SMOKE[1], 5); blob(d, xs[2] - 2, y - 11, 27, SMOKE[0], 6)
        d.ellipse((xs[2] - 12, y - 14, xs[2] + 14, y + 10), fill=(0, 0, 0, 0))
        for i in range(8):
            a = i * math.pi / 4 + .3
            dart(d, xs[2] + math.cos(a) * 42, y + math.sin(a) * 38, a, 9, 3, GOLD)
        fg = outlined(fg)
    elif s == 1:
        for x, r, k in ((xs[0], 30, 1.0), (xs[1], 52, 0.95), (xs[2], 48, 0.45)):
            glow(bg, x, y, r, GOLD, k)
        d.ellipse((xs[0] - 11, y - 11, xs[0] + 11, y + 11), fill=WHITE)
        for x, r, col, w in ((xs[1], 33, CREAM, 3), (xs[2], 40, GOLD, 1)):
            d.ellipse((x - r, y - r * .8, x + r, y + r * .8), outline=col, width=w)
        d.ellipse((xs[1] - 14, y - 13, xs[1] + 14, y + 13), fill=CREAM)
        rnd = random.Random(9)
        for x, n, sp in ((xs[1], 22, 38), (xs[2], 30, 46)):
            for _ in range(n):
                a, r = rnd.uniform(0, 6.28), rnd.uniform(10, sp)
                px, py = x + math.cos(a) * r, y + math.sin(a) * r * .85
                d.line((px, py, px, py - rnd.randint(1, 4)), fill=rnd.choice([CREAM, GOLD, WHITE]))
    else:
        d.ellipse((xs[0] - 14, y - 12, xs[0] + 14, y + 12), fill=CREAM)
        star(d, xs[0], y, 24, 6, 6, WHITE, .5)
        for x, r, hot in ((xs[1], 30, True), (xs[2], 34, False)):
            d.ellipse((x - r * 1.15, y + r * .25, x + r * 1.15, y + r * .9), outline=SMOKE[2][:3] + (170,), width=2)
            blob(d, x, y - 4, r, SMOKE[2], 11); blob(d, x - 4, y - 10, r * .72, SMOKE[1], 12); blob(d, x - 7, y - 15, r * .4, SMOKE[0], 13)
            if hot:
                blob(d, x + 5, y + 6, r * .5, GOLD, 14); blob(d, x + 4, y + 4, r * .28, CREAM, 15)
            rnd = random.Random(x)
            for _ in range(12):
                a, q = rnd.uniform(3.3, 6.1), rnd.uniform(r, r * 1.5)
                px, py = x + math.cos(a) * q, y + math.sin(a) * q
                d.rectangle((px, py, px + 2, py + 2), fill=rnd.choice([STEEL2, STEEL3, WOOD]))
        fg = outlined(fg)
    bg.alpha_composite(fg)


def cell_slash(s, bg):
    fg = layer(); d = ImageDraw.Draw(fg)
    x, y = 70, 84
    a0, a1 = -1.25, 1.15
    red, red2 = (226, 70, 110, 255), (130, 30, 90, 255)
    if s == 0:
        crescent(d, x, y, 76, a0, a1, 32, red2); crescent(d, x, y, 75, a0 + .12, a1, 23, red); crescent(d, x, y, 74, a0 + .55, a1, 12, WHITE)
        for a, r in ((-.6, 88), (.1, 92), (.7, 86)):
            dart(d, x + math.cos(a) * r, y + math.sin(a) * r, a + 1.57, 14, 2, WHITE)
        fg = outlined(fg)
    elif s == 1:
        for i in range(13):
            a = a0 + (a1 - a0) * i / 12
            glow(bg, x + math.cos(a) * 66, y + math.sin(a) * 66, 8 + 14 * i / 12, red, 0.38)
        crescent(d, x, y, 75, a0, a1, 15, red); crescent(d, x, y, 74, a0 + .5, a1, 7, CREAM)
        rnd = random.Random(21)
        for _ in range(34):
            a, r = rnd.uniform(a0, a1), rnd.uniform(58, 92)
            px, py = x + math.cos(a) * r, y + math.sin(a) * r
            d.line((px, py, px - math.sin(a) * -3, py - math.cos(a) * 3), fill=rnd.choice([red, red, CREAM]))
    else:
        crescent(d, x, y, 74, a0 + .2, a1, 9, STEEL2[:3] + (170,)); crescent(d, x, y, 74, a0 + .9, a1, 5, STEEL)
        for r in (62, 52):
            d.arc((x - r, y - r, x + r, y + r), -30, 50, fill=STEEL2[:3] + (110,))
        for a in (.75, .95, 1.1):
            d.ellipse((x + math.cos(a) * 80 - 3, y + math.sin(a) * 80 - 2, x + math.cos(a) * 80 + 3, y + math.sin(a) * 80 + 2), fill=SMOKE[0][:3] + (150,))
    # the axe at the end of its swing
    ax, ay = x + math.cos(a1) * 30, y + math.sin(a1) * 30
    hx, hy = x + math.cos(a1) * 68, y + math.sin(a1) * 68
    top = layer(); t = ImageDraw.Draw(top)
    t.line((ax, ay, hx, hy), fill=WOOD, width=4)
    nx, ny = -math.sin(a1), math.cos(a1)
    t.polygon([(hx - math.cos(a1) * 9, hy - math.sin(a1) * 9), (hx + nx * 17 - math.cos(a1) * 13, hy + ny * 17 - math.sin(a1) * 13),
               (hx + nx * 19 + math.cos(a1) * 7, hy + ny * 19 + math.sin(a1) * 7), (hx + math.cos(a1) * 3, hy + math.sin(a1) * 3)], fill=STEEL)
    bg.alpha_composite(fg)
    bg.alpha_composite(outlined(top))


def cell_weapons(s, bg):
    fg = layer(); d = ImageDraw.Draw(fg)
    hi, mid, lo = [(STEEL, STEEL2, STEEL3), ((236, 226, 255, 255), (150, 110, 196, 255), (82, 54, 122, 255)), ((170, 176, 188, 255), (104, 108, 122, 255), (60, 62, 76, 255))][s]
    accent = [PINK, (255, 120, 220, 255), (170, 130, 70, 255)][s]
    green = [(120, 170, 80, 255), (130, 230, 170, 255), (96, 112, 68, 255)][s]
    # great-axe
    d.line((26, 74, 62, 26), fill=WOOD, width=4)
    d.polygon([(54, 20), (36, 14), (28, 34), (48, 36)], fill=mid); d.line((36, 14, 28, 34), fill=hi, width=2)
    d.polygon([(62, 28), (78, 36), (72, 54), (56, 40)], fill=lo); d.line((78, 36, 72, 54), fill=hi, width=2)
    d.ellipse((53, 27, 59, 33), fill=accent)
    # rapier
    d.line((106, 62, 142, 18), fill=hi, width=2)
    d.arc((98, 54, 116, 72), 200, 60, fill=accent, width=2)
    d.line((107, 63, 98, 72), fill=WOOD, width=3); d.ellipse((95, 71, 100, 76), fill=accent)
    # riot shield
    sh = [(164, 18), (200, 18), (202, 56), (182, 78), (162, 56)]
    d.polygon(sh, fill=mid); d.line(sh + sh[:1], fill=hi, width=2)
    d.rectangle((171, 28, 193, 34), fill=lo); d.line((182, 40, 182, 66), fill=accent if s == 1 else hi, width=2)
    # pistol, grenade, drone
    pistol_gun(d, 24, 112, mid, hi, accent if s != 2 else (80, 56, 48, 255))
    d.ellipse((90, 106, 118, 134), fill=green)
    for gx in (98, 104, 110):
        d.line((gx, 110, gx, 130), fill=lo)
    d.line((92, 120, 116, 120), fill=lo)
    d.rectangle((99, 99, 108, 106), fill=mid); d.line((108, 101, 119, 112), fill=hi, width=3)
    d.ellipse((89, 95, 99, 105), outline=GOLD, width=2)
    d.ellipse((168, 108, 196, 132), fill=mid); d.ellipse((168, 108, 196, 122), fill=hi)
    d.line((156, 108, 170, 114), fill=lo, width=3); d.line((194, 114, 208, 108), fill=lo, width=3)
    for x in (156, 208):
        d.ellipse((x - 9, 103, x + 9, 108), fill=hi)
    d.ellipse((178, 119, 186, 127), fill=accent)
    if s == 1:
        for x, y in ((55, 30), (140, 20), (182, 52), (38, 115), (104, 118), (182, 123)):
            glow(bg, x, y, 16, accent, 0.55)
    bg.alpha_composite(outlined(fg) if s != 1 else fg)


def main():
    ground = Image.open(os.path.join(ROOT, "assets/stages/meadow/ground.png")).convert("RGBA")
    tile = Image.new("RGBA", (CW, CH))
    for x in range(0, CW, ground.width):
        for y in range(0, CH, ground.height):
            tile.paste(ground, (x, y))
    font = ImageFont.truetype(os.path.join(ROOT, "assets/fonts/VT323-Regular.ttf"), 34)
    cells = [cell_pistol, cell_shotgun, cell_boom, cell_slash, cell_weapons]
    gap, head = 6, 44
    sheet = Image.new("RGB", (len(cells) * (CW * 2 + gap) + gap, 3 * (CH * 2 + head) + head), (14, 12, 20))
    d = ImageDraw.Draw(sheet)
    for c, name in enumerate(COLS):
        d.text((gap + c * (CW * 2 + gap) + 8, 6), name, font=font, fill=(150, 150, 175))
    for s in range(3):
        y = head + s * (CH * 2 + head)
        d.text((gap + 8, y + 6), NAMES[s], font=font, fill=(255, 255, 255))
        for c, fn in enumerate(cells):
            bg = tile.copy()
            fn(s, bg)
            sheet.paste(bg.convert("RGB").resize((CW * 2, CH * 2), Image.NEAREST), (gap + c * (CW * 2 + gap), y + head))
    os.makedirs(os.path.join(ROOT, "shots"), exist_ok=True)
    sheet.save(os.path.join(ROOT, "shots/art_fx_styles.png"))
    print(sheet.size)


main()

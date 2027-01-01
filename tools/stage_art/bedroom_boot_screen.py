"""Boot screen (before the boot log) options, drawn at 640x360 and doubled so they are as chunky as the room.
Pictures only. python -I bedroom_boot_screen.py  writes shots/boot_screens.png and boot_screen_<n>.png"""
import os, runpy
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
base = runpy.run_path(os.path.join(HERE, "bedroom_boot_login.py"), run_name="base")
f, HEAD, ROOT = base["f"], base["HEAD"], base["ROOT"]
INK, ACCENT, BACK, SOFT = base["INK"], base["ACCENT"], base["BACK"], base["SOFT"]
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16


def screen():
    return Image.new("RGB", (640, 360), BACK)


def dither(im, levels):
    a = np.asarray(im, np.float32) / 255
    d = np.tile(BAYER, (a.shape[0] // 4 + 1, a.shape[1] // 4 + 1))[:a.shape[0], :a.shape[1], None]
    return Image.fromarray((np.floor(a * levels + d).clip(0, levels) * 255 / levels).astype(np.uint8))


def glow(im, strength=0.8, radius=5):
    return ImageChops.screen(im, ImageEnhance.Brightness(im.filter(ImageFilter.GaussianBlur(radius))).enhance(strength))


def put(im, art, cx, y):
    im.paste(art, (cx - art.width // 2, y), art)


def head(k=2):
    return HEAD.resize((int(HEAD.width * k), int(HEAD.height * k)), Image.NEAREST)


def low_head():
    """The mascot at half its pixels, fewer colours, dithered: same grain as the room's textures."""
    small = HEAD.resize((HEAD.width * 3 // 4, HEAD.height * 3 // 4), Image.BILINEAR)
    rgb = ImageEnhance.Color(small.convert("RGB")).enhance(0.8)
    out = dither(ImageEnhance.Brightness(rgb).enhance(0.9), 5).convert("RGBA")
    out.putalpha(small.getchannel("A").point(lambda v: 255 if v > 128 else 0))
    return out.resize((out.width * 3, out.height * 3), Image.NEAREST)


def duotone(k, dark, light):
    g = np.asarray(head(k).convert("L"), np.float32)[..., None] / 255
    g = np.clip((g - 0.25) / 0.7, 0, 1)
    rgb = (np.array(dark) * (1 - g) + np.array(light) * g).astype(np.uint8)
    out = Image.fromarray(rgb).convert("RGBA")
    out.putalpha(head(k).getchannel("A"))
    return out


def word(im, cx, y, k, fill=ACCENT, shadow=(120, 30, 82), depth=1):
    m = Image.new("L", (130, 44))
    ImageDraw.Draw(m).text((2, 0), "MRL-OS", font=f(40), fill=255)
    m = m.crop(m.getbbox()).point(lambda v: 255 if v > 110 else 0)
    m = m.resize((m.width * k, m.height * k), Image.NEAREST)
    for i in range(depth * k, 0, -1):
        im.paste(shadow, (cx - m.width // 2 + i, y + i), m)
    im.paste(fill, (cx - m.width // 2, y), m)


def bar(im, y, w=220, col=INK):
    d = ImageDraw.Draw(im)
    x = 320 - w // 2
    d.rectangle((x, y, x + w, y + 12), outline=col)
    for i in range(int((w - 4) / 8 * 0.62)):
        d.rectangle((x + 3 + i * 8, y + 3, x + 8 + i * 8, y + 9), fill=col)


def lines(im, dark=0.72):
    a = np.asarray(im, np.float32)
    a[1::2] *= dark
    return Image.fromarray(a.astype(np.uint8))


def dithered():
    im = screen()
    put(im, low_head(), 320, 34)
    word(im, 320, 214, 3)
    bar(im, 316)
    return lines(glow(im, 0.45, 4), 0.85)


def crt():
    im = screen()
    put(im, head(2), 320, 40)
    word(im, 320, 210, 3)
    bar(im, 314)
    r, g, b = im.split()   # colour fringes of a tired tube
    im = Image.merge("RGB", (ImageChops.offset(r, -2, 0), g, ImageChops.offset(b, 2, 0))).filter(ImageFilter.GaussianBlur(0.6))
    im = lines(glow(im, 0.9, 6), 0.66)
    y, x = np.mgrid[0:360, 0:640]
    v = 1 - 0.55 * np.clip(((x - 320) / 380) ** 2 + ((y - 180) / 230) ** 2, 0, 1)
    return Image.fromarray((np.asarray(im) * v[..., None]).astype(np.uint8))


def phosphor():
    im = screen()
    put(im, duotone(2, (10, 30, 40), INK), 320, 40)
    word(im, 320, 210, 3, INK, (30, 80, 96))
    bar(im, 314)
    return lines(glow(dither(im, 12), 0.6), 0.68)


def emblem():
    """No face: a wordmark cut like a PS1 title, with a perspective floor."""
    im = screen()
    d = ImageDraw.Draw(im)
    for i in range(1, 12):
        y = 232 + int(i * i * 1.1)
        d.line((0, y, 640, y), fill=(30, 66, 92))
    for x in range(-14, 15):
        d.line((320 + x * 22, 232, 320 + x * 130, 360), fill=(30, 66, 92))
    word(im, 320, 72, 5, ACCENT, (86, 24, 70), depth=3)
    d.text((320 - d.textlength("TOY OPERATING SYSTEM", font=f(22)) / 2, 200), "TOY OPERATING SYSTEM", font=f(22), fill=INK)
    bar(im, 326)
    return lines(glow(dither(im, 16), 0.5), 0.85)


def textart():
    """The mascot drawn with text characters, as a terminal would."""
    im = screen()
    d = ImageDraw.Draw(im)
    cols, rows = 60, 30
    small = HEAD.resize((cols, rows), Image.BILINEAR)
    ramp = "@#%*+=-:."
    for j in range(rows):
        for i in range(cols):
            r, g, b, a = small.getpixel((i, j))
            if a > 110:
                lum = (r * 30 + g * 59 + b * 11) // 100
                d.text((140 + i * 6, 14 + j * 7), ramp[min(lum * len(ramp) // 256, len(ramp) - 1)], font=f(14), fill=(min(r + 20, 255), g, b))
    word(im, 320, 236, 3)
    bar(im, 326)
    return lines(glow(im, 0.7, 3), 0.85)


def street():
    wall = Image.open(os.path.join(ROOT, "assets", "ui", "pc", "wallpapers", "towers.png")).convert("RGB").resize((640, 360))
    im = ImageEnhance.Brightness(wall.filter(ImageFilter.GaussianBlur(2))).enhance(0.35)
    put(im, low_head(), 320, 34)
    word(im, 320, 214, 3)
    bar(im, 316)
    return lines(glow(im, 0.4, 4), 0.85)


sheet = Image.new("RGB", (2560, 2160))
label = f(46)
for n, (title, make) in enumerate((("S1. Dithered mascot", dithered), ("S2. Old tube", crt), ("S3. One colour", phosphor),
                                   ("S4. No mascot", emblem), ("S5. Text art", textart), ("S6. Over the street", street))):
    im = make().resize((1280, 720), Image.NEAREST)
    im.save(os.path.join(ROOT, "shots", "boot_screen_%d.png" % (n + 1)))
    d = ImageDraw.Draw(im)
    w = d.textlength(title, font=label)
    d.rectangle((1280 - w - 30, 0, 1280, 54), fill=(0, 0, 0))
    d.text((1280 - w - 15, 5), title, font=label, fill=(255, 255, 255))
    sheet.paste(im, ((n % 2) * 1280, (n // 2) * 720))
d = ImageDraw.Draw(sheet)
d.line((1280, 0, 1280, 2160), fill=(120, 120, 120), width=4)
for y in (720, 1440):
    d.line((0, y, 2560, y), fill=(120, 120, 120), width=4)
sheet.resize((1920, 1620), Image.LANCZOS).save(os.path.join(ROOT, "shots", "boot_screens.png"))

"""Terminal restyle variations T1-T6 on the existing desktop layout (icons, window, Start menu, taskbar).
Pictures only. python -I bedroom_desktop_terminal.py <desktop_screenshot.png>  writes shots/terminal_looks.png, terminal_<n>.png"""
import os, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
SHOT = Image.open(sys.argv[1]).convert("RGB")
PIXEL = os.path.join(ROOT, "assets", "fonts", "VT323-Regular.ttf")
NAMES = ["MRL-Survivors", "Royal Parlor", "Collection", "Parley", "Equipment", "Quests", "Glossary", "Test Lab"]
AT = [(36, 24), (36, 140), (36, 256), (36, 372), (36, 488), (148, 24), (148, 140), (148, 256)]
APP = [(255, 110, 180), (185, 140, 255), (235, 150, 80), (120, 130, 255), (130, 170, 235), (240, 200, 70), (80, 200, 220), (90, 230, 140)]


def glyph(i):
    """The white drawing of an app icon without its coloured square."""
    x, y = AT[i]
    a = np.asarray(SHOT.crop((x + 7, y + 7, x + 57, y + 57)).convert("L"), np.float32)
    d = np.abs(a - np.median(np.concatenate([a[:, 1:4].ravel(), a[:, -4:-1].ravel()])))
    m = np.clip((d / max(np.percentile(d, 98), 1) - 0.18) / 0.72, 0, 1) * 255
    return Image.fromarray(m.astype(np.uint8))


GLYPHS = [glyph(i) for i in range(8)]


def f(size):
    return ImageFont.truetype(PIXEL, size)


def mix(a, b, k):
    return tuple(int(x * (1 - k) + y * k) for x, y in zip(a, b))


def render(ink, accent, back, paper, bright=0.7, colour=False, solid=False, double=False, scan=True, alpha=255):
    im = Image.open(os.path.join(ROOT, "assets", "ui", "pc", "wallpapers", paper + ".png")).convert("RGB")
    tone = ImageEnhance.Brightness(im.convert("L").convert("RGB")).enhance(bright)
    im = Image.blend(tone, ImageChops.multiply(tone, Image.new("RGB", tone.size, ink)), 0.55)
    dim = mix(ink, back, 0.55)

    def panel(box, line=ink, width=2):
        over = Image.new("RGBA", im.size, (0, 0, 0, 0))
        ImageDraw.Draw(over).rectangle(box, fill=back + (alpha,), outline=line + (255,), width=width)
        if double:
            x0, y0, x1, y1 = box
            ImageDraw.Draw(over).rectangle((x0 + 5, y0 + 5, x1 - 5, y1 - 5), outline=line + (255,), width=1)
        im.paste(Image.alpha_composite(im.convert("RGBA"), over).convert("RGB"))
        return ImageDraw.Draw(im)

    def icon(i, x, y, size=64, plain=False):
        c = APP[i] if colour else ink
        d = ImageDraw.Draw(im)
        if not plain:
            d = panel((x, y, x + size, y + size), c if solid or colour else dim, 2)
            if solid:
                d.rectangle((x, y, x + size, y + size), fill=c)
        s = size - 14
        g = GLYPHS[i].resize((s, s), Image.LANCZOS)
        im.paste(Image.new("RGB", (s, s), back if solid and not plain else c), (x + 7, y + 7), g)

    def title(box, text, close=True):
        x0, y0, x1, y1 = box
        d = ImageDraw.Draw(im)
        inset = 8 if double else 2
        if solid:
            d.rectangle((x0 + inset, y0 + inset, x1 - inset, y0 + 40), fill=ink)
        else:
            d.line((x0, y0 + 40, x1, y0 + 40), fill=ink, width=2)
        d.text((x0 + 16, y0 + 8), text, font=f(30), fill=back if solid else ink)
        if close:
            d.text((x1 - 32, y0 + 8), "x", font=f(30), fill=back if solid else accent)

    # desktop icons
    for i, name in enumerate(NAMES):
        x, y = 36 + (i // 5) * 112, 24 + (i % 5) * 116
        icon(i, x, y)
        d = ImageDraw.Draw(im)
        w = d.textlength(name, font=f(22))
        if i == 2:   # the selected app
            d.rectangle((x + 30 - w / 2, y + 70, x + 36 + w / 2, y + 92), fill=accent)
        d.text((x + 33 - w / 2, y + 71), name, font=f(22), fill=back if i == 2 else ink)
    # one open window
    box = (500, 80, 1200, 520)
    panel(box)
    title(box, "> COLLECTION" if not double else " COLLECTION ")
    d = ImageDraw.Draw(im)
    d.text((524, 132), "8 of 26 toys on file", font=f(24), fill=dim if not double else ink)
    for i in range(8):
        x, y = 524 + (i % 4) * 166, 170 + (i // 4) * 158
        d = panel((x, y, x + 150, y + 142), accent if i == 1 else dim, 1)
        icon((i + 2) % 8, x + 45, y + 22, 60, plain=True)
        d = ImageDraw.Draw(im)
        d.text((x + 16, y + 110), "ITEM_%02d" % (i + 1), font=f(22), fill=accent if i == 1 else ink)
    d.text((524, 490), "> _", font=f(24), fill=ink)
    # Start menu
    menu = (8, 400, 300, 662)
    panel(menu)
    title(menu, "USER 2", close=False)
    d = ImageDraw.Draw(im)
    for i, text in enumerate(("Settings", "Change user", "Patch notes", "Get up from desk", "Shut down")):
        y = 450 + i * 40
        if i == 3:
            d.rectangle((16, y, 292, y + 34), fill=accent)
        d.text((30, y + 4), text, font=f(28), fill=back if i == 3 else ink)
    # taskbar
    d.rectangle((0, 668, 1280, 720), fill=back)
    d.line((0, 668, 1280, 668), fill=ink, width=2)
    d.rectangle((8, 674, 112, 714), fill=ink)
    d.text((32, 678), "START", font=f(30), fill=back)
    d.rectangle((128, 674, 300, 714), outline=dim, width=2)
    d.text((144, 680), "Collection", font=f(26), fill=ink)
    d.text((1196, 680), "06:48", font=f(28), fill=ink)
    if scan:
        a = np.asarray(im, np.float32)
        a[::3] *= 0.76
        im = Image.fromarray(a.astype(np.uint8))
    return im


LOOKS = [
    ("T1. Ice, app-coloured icons", dict(ink=(150, 225, 240), accent=(255, 100, 180), back=(6, 11, 18), paper="towers", colour=True)),
    ("T2. Amber", dict(ink=(255, 180, 70), accent=(255, 235, 170), back=(16, 10, 4), paper="train")),
    ("T3. Cold blue and neon pink", dict(ink=(130, 170, 255), accent=(255, 90, 175), back=(8, 9, 26), paper="walker", bright=0.95)),
    ("T4. Solid bars and tiles", dict(ink=(130, 235, 225), accent=(255, 200, 80), back=(5, 12, 15), paper="rooftop", solid=True, scan=False)),
    ("T5. Text-mode blue", dict(ink=(225, 232, 245), accent=(255, 210, 80), back=(16, 30, 92), paper="window", double=True, colour=True, scan=False)),
    ("T6. See-through glass", dict(ink=(170, 235, 235), accent=(255, 120, 190), back=(6, 14, 20), paper="fox", bright=1.0, colour=True, alpha=180, scan=False)),
]
label = f(46)
sheet = Image.new("RGB", (2560, 2160))
for n, (name, kw) in enumerate(LOOKS):
    im = render(**kw)
    im.save(os.path.join(ROOT, "shots", "terminal_%d.png" % (n + 1)))
    d = ImageDraw.Draw(im)
    w = d.textlength(name, font=label)
    d.rectangle((1280 - w - 30, 0, 1280, 54), fill=(0, 0, 0))
    d.text((1280 - w - 15, 5), name, font=label, fill=(255, 255, 255))
    sheet.paste(im, ((n % 2) * 1280, (n // 2) * 720))
sheet.resize((1920, 1620), Image.LANCZOS).save(os.path.join(ROOT, "shots", "terminal_looks.png"))

"""Mock-ups of three desktop restyles to pick from (TODO 153). Pictures only; the theme itself is game code.
python -I bedroom_desktop_looks.py <desktop_screenshot.png>   writes shots/desktop_looks.png and desktop_<n>.png"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
SHOT = Image.open(sys.argv[1]).convert("RGB")
PIXEL = os.path.join(ROOT, "assets", "fonts", "VT323-Regular.ttf")
SANS = os.path.join(ROOT, "assets", "fonts", "NotoSansSC-Medium.otf")
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16
NAMES = ["MRL-Survivors", "Royal Parlor", "Collection", "Parley", "Equipment", "Quests", "Glossary", "Test Lab"]
AT = [(36, 24), (36, 140), (36, 256), (36, 372), (36, 488), (148, 24), (148, 140), (148, 256)]   # icon art in the screenshot
TILES = [SHOT.crop((x, y, x + 64, y + 64)) for x, y in AT]
CORNERS = Image.new("L", (64, 64), 0)   # cut off the old wallpaper showing behind each rounded icon
ImageDraw.Draw(CORNERS).rounded_rectangle((1, 1, 62, 62), 11, fill=255)
TILES = [Image.composite(t, Image.new("RGB", (64, 64), (52, 54, 66)), CORNERS) for t in TILES]


def font(path, size):
    return ImageFont.truetype(path, size)


def wallpaper(name, bright):
    """The room's art as a wallpaper, made blocky and dithered like the room."""
    im = Image.open(os.path.join(HERE, "bedroom_art", name + ".png")).convert("RGB")
    k = max(640 / im.width, 360 / im.height)
    im = im.resize((int(im.width * k) + 1, int(im.height * k) + 1), Image.LANCZOS)
    x, y = (im.width - 640) // 2, (im.height - 360) // 2
    a = np.asarray(ImageEnhance.Brightness(im.crop((x, y, x + 640, y + 360))).enhance(bright), np.float32) / 255
    d = np.tile(BAYER, (90, 160))[..., None]
    return Image.fromarray((np.floor(a * 24 + d).clip(0, 24) * 255 / 24).astype(np.uint8)).resize((1280, 720), Image.NEAREST)


def icons(im, f, ink, treat, plate):
    d = ImageDraw.Draw(im)
    for i, (name, tile) in enumerate(zip(NAMES, TILES)):
        x, y = 36 + (i // 5) * 112, 24 + (i % 5) * 116
        t = treat(tile)
        plate(d, x, y)
        im.paste(t, (x, y))
        w = d.textlength(name, font=f)
        d.text((x + 33 - w / 2, y + 71), name, font=f, fill=(0, 0, 0))
        d.text((x + 32 - w / 2, y + 70), name, font=f, fill=ink)


def salvaged():
    """1: chunky bevelled windows, like a rescued old office machine."""
    im = wallpaper("d_w_wall", 0.8)
    face, lite, dark, ink = (112, 114, 118), (178, 180, 182), (40, 42, 48), (236, 236, 228)
    d = ImageDraw.Draw(im)

    def bevel(box, fill=face, down=False):
        x0, y0, x1, y1 = box
        d.rectangle(box, fill=fill)
        a, b = (dark, lite) if down else (lite, dark)
        d.line((x0, y1, x0, y0, x1, y0), fill=a, width=3)
        d.line((x0, y1, x1, y1, x1, y0), fill=b, width=3)

    f = font(PIXEL, 22)
    icons(im, f, ink, lambda t: ImageEnhance.Color(t).enhance(0.45), lambda dr, x, y: bevel((x - 5, y - 5, x + 68, y + 68)))
    bevel((470, 120, 1050, 500))
    d.rectangle((476, 126, 1044, 158), fill=(30, 52, 96))
    d.text((486, 130), "Collection", font=font(PIXEL, 28), fill=ink)
    bevel((1012, 130, 1040, 154))
    d.text((1020, 128), "x", font=font(PIXEL, 26), fill=dark)
    bevel((482, 166, 1038, 492), (24, 28, 36), down=True)
    for i in range(8):
        x, y = 500 + (i % 4) * 134, 186 + (i // 4) * 152
        bevel((x, y, x + 118, y + 136), (52, 56, 66))
        im.paste(ImageEnhance.Color(TILES[(i + 2) % 8]).enhance(0.45), (x + 27, y + 24))
        d.text((x + 14, y + 104), "Item %02d" % (i + 1), font=f, fill=ink)
    bevel((0, 662, 1280, 720))
    bevel((8, 670, 112, 712))
    d.text((32, 676), "Start", font=font(PIXEL, 30), fill=dark)
    d.text((132, 678), "User 2", font=font(PIXEL, 26), fill=dark)
    bevel((1150, 670, 1272, 712), down=True)
    d.text((1180, 678), "06:48", font=font(PIXEL, 28), fill=ink)
    return im


def terminal():
    """2: black, one cold colour, thin lines."""
    im = wallpaper("d_w_mat", 0.28)
    cyan, dim = (130, 235, 225), (46, 104, 112)
    d = ImageDraw.Draw(im)

    def mono(t):
        g = np.asarray(t.convert("L"), np.float32)[..., None] / 255
        return Image.fromarray((g ** 0.9 * np.array(cyan)).astype(np.uint8))

    f = font(PIXEL, 22)
    icons(im, f, cyan, mono, lambda dr, x, y: dr.rectangle((x - 5, y - 5, x + 68, y + 68), fill=(6, 12, 16), outline=dim))
    d.rectangle((470, 120, 1050, 500), fill=(5, 10, 14), outline=cyan, width=2)
    d.line((470, 158, 1050, 158), fill=cyan, width=2)
    d.text((484, 126), "> COLLECTION", font=font(PIXEL, 30), fill=cyan)
    d.text((1022, 126), "x", font=font(PIXEL, 30), fill=cyan)
    for i in range(8):
        x, y = 500 + (i % 4) * 134, 186 + (i // 4) * 152
        d.rectangle((x, y, x + 118, y + 136), outline=dim, width=1)
        im.paste(mono(TILES[(i + 2) % 8]), (x + 27, y + 24))
        d.text((x + 14, y + 104), "ITEM_%02d" % (i + 1), font=f, fill=cyan)
    d.rectangle((0, 668, 1280, 720), fill=(4, 8, 11))
    d.line((0, 668, 1280, 668), fill=cyan, width=2)
    d.text((20, 678), "[ START ]", font=font(PIXEL, 30), fill=cyan)
    d.text((170, 680), "user_2@bedroom", font=font(PIXEL, 26), fill=dim)
    d.text((1190, 680), "06:48", font=font(PIXEL, 28), fill=cyan)
    a = np.asarray(im, np.float32)
    a[::3] *= 0.72   # scanlines
    return Image.fromarray(a.astype(np.uint8))


def neon():
    """3: today's layout in the room's colours: navy panels, the pink of the neon sign."""
    im = wallpaper("d_w_side", 0.62).convert("RGBA")
    pink, pale, navy = (255, 96, 180), (226, 232, 246), (14, 18, 34)
    over = Image.new("RGBA", im.size, (0, 0, 0, 0))
    o = ImageDraw.Draw(over)
    o.rounded_rectangle((470, 120, 1050, 500), 10, fill=navy + (232,), outline=pink, width=2)
    o.rounded_rectangle((0, 660, 1280, 740), 0, fill=navy + (235,))
    im = Image.alpha_composite(im, over).convert("RGB")
    d = ImageDraw.Draw(im)
    f = font(SANS, 14)
    icons(im, f, pale, lambda t: ImageEnhance.Brightness(t).enhance(0.85), lambda dr, x, y: dr.rounded_rectangle((x - 3, y - 3, x + 66, y + 66), 12, outline=(90, 70, 130), width=2))
    d.text((490, 130), "Collection", font=font(SANS, 20), fill=pale)
    d.text((1020, 128), "×", font=font(SANS, 24), fill=pink)
    d.line((486, 164, 1034, 164), fill=(90, 70, 130), width=1)
    for i in range(8):
        x, y = 500 + (i % 4) * 134, 186 + (i // 4) * 152
        d.rounded_rectangle((x, y, x + 118, y + 136), 8, fill=(30, 34, 60))
        im.paste(TILES[(i + 2) % 8], (x + 27, y + 24))
        d.text((x + 34, y + 106), "Item %02d" % (i + 1), font=f, fill=pale)
    d.line((0, 660, 1280, 660), fill=pink, width=2)
    d.rounded_rectangle((8, 669, 112, 711), 8, outline=pink, width=2)
    d.text((38, 678), "Start", font=font(SANS, 18), fill=pale)
    d.text((132, 680), "User 2", font=font(SANS, 16), fill=(150, 156, 190))
    d.text((1210, 680), "06:48", font=font(SANS, 16), fill=pale)
    return im


sheet = Image.new("RGB", (1280, 2160))
label = font(SANS, 34)
for n, (title, make) in enumerate((("1. Salvaged office PC", salvaged), ("2. Terminal", terminal), ("3. Neon, today's layout", neon))):
    im = make()
    im.save(os.path.join(ROOT, "shots", "desktop_%d.png" % (n + 1)))
    d = ImageDraw.Draw(im)
    d.rectangle((1280 - d.textlength(title, font=label) - 40, 0, 1280, 56), fill=(0, 0, 0))
    d.text((1280 - d.textlength(title, font=label) - 20, 6), title, font=label, fill=(255, 255, 255))
    sheet.paste(im, (0, n * 720))
sheet.save(os.path.join(ROOT, "shots", "desktop_looks.png"))

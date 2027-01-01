"""Six more desktop mock-ups (4-9), with different layouts as well as colours. Pictures only.
python -I bedroom_desktop_looks2.py <desktop_screenshot.png>   writes shots/desktop_looks2.png and desktop_<n>.png"""
import os, random, sys
from PIL import Image, ImageDraw, ImageFont, ImageEnhance, ImageOps

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
SHOT = Image.open(sys.argv[1]).convert("RGB")
FONTS = os.path.join(ROOT, "assets", "fonts")
PIXEL, SANS = os.path.join(FONTS, "VT323-Regular.ttf"), os.path.join(FONTS, "NotoSansSC-Medium.otf")
NAMES = ["MRL-Survivors", "Royal Parlor", "Collection", "Parley", "Equipment", "Quests", "Glossary", "Test Lab"]
AT = [(36, 24), (36, 140), (36, 256), (36, 372), (36, 488), (148, 24), (148, 140), (148, 256)]
MASK = Image.new("L", (64, 64), 0)
ImageDraw.Draw(MASK).rounded_rectangle((1, 1, 62, 62), 11, fill=255)
TILES = [SHOT.crop((x, y, x + 64, y + 64)) for x, y in AT]
R = random.Random(5)


def font(size, path=SANS):
    return ImageFont.truetype(path, size)


def paper(name, bright=1.0, grey=False):
    im = Image.open(os.path.join(ROOT, "assets", "ui", "pc", "wallpapers", name + ".png")).convert("RGB")
    if grey:
        im = ImageOps.grayscale(im).convert("RGB")
    return ImageEnhance.Brightness(im).enhance(bright)


def glass(im, box, fill, outline=None, radius=0, width=2):
    over = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ImageDraw.Draw(over).rounded_rectangle(box, radius, fill=fill, outline=outline, width=width)
    im.paste(Image.alpha_composite(im.convert("RGBA"), over).convert("RGB"))


def put(im, i, x, y, size=64, treat=None):
    t = treat(TILES[i]) if treat else TILES[i]
    im.paste(t.resize((size, size), Image.LANCZOS), (x, y), MASK.resize((size, size), Image.LANCZOS))


def centre(d, x, y, text, f, fill):
    d.text((x - d.textlength(text, font=f) / 2, y), text, font=f, fill=fill)


def surplus():
    """4: riveted military hardware, apps as a list down the left."""
    im = paper("walker", 0.55)
    d = ImageDraw.Draw(im)
    olive, dark, line, ink, warn = (74, 80, 60), (24, 27, 20), (128, 136, 96), (214, 220, 180), (224, 164, 40)

    def plate(box, fill=olive):
        d.rectangle(box, fill=fill, outline=line, width=2)
        x0, y0, x1, y1 = box
        for x, y in ((x0 + 7, y0 + 7), (x1 - 7, y0 + 7), (x0 + 7, y1 - 7), (x1 - 7, y1 - 7)):
            d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=dark, outline=line)

    plate((12, 12, 330, 650))
    d.text((34, 22), "UNIT 7 // PROGRAMS", font=font(28, PIXEL), fill=warn)
    for i, n in enumerate(NAMES):
        y = 66 + i * 70
        plate((24, y, 318, y + 62), dark)
        put(im, i, 40, y + 7, 48)
        d.text((104, y + 16), n.upper(), font=font(28, PIXEL), fill=ink)
    plate((390, 60, 1240, 600), dark)
    d.rectangle((392, 62, 1238, 100), fill=olive)
    for x in range(900, 1190, 24):
        d.polygon(((x, 100), (x + 12, 100), (x + 38, 62), (x + 26, 62)), fill=warn)
    d.text((408, 66), "COLLECTION", font=font(32, PIXEL), fill=ink)
    d.text((1208, 66), "X", font=font(32, PIXEL), fill=ink)
    for i in range(8):
        x, y = 416 + (i % 4) * 204, 124 + (i // 4) * 232
        plate((x, y, x + 188, y + 216))
        put(im, (i + 2) % 8, x + 50, y + 44, 88)
        centre(d, x + 94, y + 166, "SLOT %02d" % (i + 1), font(28, PIXEL), ink)
    plate((12, 662, 1268, 712))
    d.text((34, 672), "POWER", font=font(28, PIXEL), fill=warn)
    d.text((150, 672), "OPERATOR: USER 2", font=font(28, PIXEL), fill=ink)
    d.text((1180, 672), "06:48", font=font(28, PIXEL), fill=ink)
    return im


def console():
    """5: early-2000s console menu, big icons in one row, no windows until you pick."""
    im = paper("towers", 0.35)
    d = ImageDraw.Draw(im)
    blue, pale = (90, 150, 255), (225, 235, 255)
    for i in range(46):
        x, y, r = R.randrange(1280), R.randrange(720), R.choice((1, 2, 2, 4, 7))
        glass(im, (x - r, y - r, x + r, y + r), (150, 190, 255, R.randrange(40, 130)), radius=r)
    glass(im, (0, 250, 1280, 470), (10, 20, 60, 150))
    d = ImageDraw.Draw(im)
    for i in range(8):
        pick = i == 2
        size = 130 if pick else 84
        x = 40 + i * 150 + (0 if i < 2 else (46 if i > 2 else 0))
        y = 360 - size // 2
        if pick:
            for k in range(5, 0, -1):
                glass(im, (x - k * 5, y - k * 5, x + size + k * 5, y + size + k * 5), (90, 150, 255, 26), radius=24 + k * 4)
        put(im, i, x, y, size)
    d = ImageDraw.Draw(im)
    centre(d, 40 + 2 * 150 + 65, 438, "Collection", font(24), pale)
    d.text((48, 40), "User 2", font=font(34), fill=pale)
    d.line((48, 90, 420, 90), fill=blue, width=2)
    d.text((1150, 44), "06:48", font=font(30), fill=pale)
    centre(d, 640, 650, "Enter: open        Esc: get up from the desk", font(20), (150, 175, 220))
    return im


def taped():
    """6: a fan's own desktop: taped-up polaroids, sticky notes, marker labels."""
    im = paper("fox", 0.75)
    d = ImageDraw.Draw(im)
    spots = [(40, 30), (206, 46), (48, 216), (214, 232), (36, 402), (222, 418), (388, 36), (380, 226)]
    for i, (x, y) in enumerate(spots):
        card = Image.new("RGBA", (130, 160), (238, 234, 224, 255))
        c = ImageDraw.Draw(card)
        c.rectangle((9, 9, 121, 117), fill=(38, 40, 58))
        card.paste(TILES[i].resize((88, 88)), (21, 19), MASK.resize((88, 88)))
        centre(c, 65, 124, NAMES[i], font(15), (40, 34, 50))
        c.rectangle((38, 0, 92, 14), fill=(232, 210, 130, 210))
        card = card.rotate(R.uniform(-6, 6), expand=True, resample=Image.BICUBIC)
        im.paste(card, (x, y), card)
    for x, y, col, text in ((1060, 40, (255, 222, 90), "new toys in\nthe Parlor!"), (1110, 190, (255, 130, 190), "feed the\nslime")):
        note = Image.new("RGBA", (150, 130), col + (255,))
        ImageDraw.Draw(note).multiline_text((14, 30), text, font=font(20), fill=(40, 30, 40))
        note = note.rotate(R.uniform(-7, 7), expand=True, resample=Image.BICUBIC)
        im.paste(note, (x, y), note)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 668, 1280, 720), fill=(20, 18, 28))
    d.rounded_rectangle((10, 674, 124, 714), 18, fill=(255, 96, 180))
    d.text((38, 680), "Start", font=font(20), fill=(30, 10, 24))
    d.text((144, 682), "User 2", font=font(18), fill=(200, 196, 220))
    d.text((1206, 682), "06:48", font=font(18), fill=(200, 196, 220))
    return im


def brutal():
    """7: propaganda poster: bone, black and red, huge type, no rounded corners."""
    im = paper("towers", 0.9, grey=True)
    d = ImageDraw.Draw(im)
    bone, red, black = (228, 220, 200), (196, 38, 34), (18, 16, 16)
    d.rectangle((0, 0, 400, 720), fill=black)
    d.rectangle((400, 0, 416, 720), fill=red)
    for i, n in enumerate(NAMES):
        y = 24 + i * 78
        if i == 2:
            d.rectangle((0, y - 6, 400, y + 66), fill=red)
        put(im, i, 24, y, 60, lambda t: ImageOps.colorize(ImageOps.grayscale(t), black, bone))
        d.text((104, y + 8), n.upper(), font=font(30), fill=bone)
    d.rectangle((470, 70, 1230, 590), fill=bone, outline=black, width=6)
    d.rectangle((470, 70, 1230, 150), fill=red)
    d.text((494, 78), "COLLECTION", font=font(48), fill=bone)
    d.text((1186, 76), "×", font=font(52), fill=bone)
    for i in range(8):
        x, y = 494 + (i % 4) * 182, 174 + (i // 4) * 204
        d.rectangle((x, y, x + 166, y + 188), outline=black, width=3)
        put(im, (i + 2) % 8, x + 43, y + 30, 80, lambda t: ImageOps.colorize(ImageOps.grayscale(t), black, bone))
        d.rectangle((x, y + 142, x + 166, y + 188), fill=black)
        centre(d, x + 83, y + 148, "No.%02d" % (i + 1), font(24), bone)
    d.rectangle((416, 652, 1280, 720), fill=black)
    d.text((440, 664), "USER 2", font=font(30), fill=bone)
    d.text((1150, 664), "06:48", font=font(30), fill=red)
    return im


def manga():
    """8: black and white comic panels, apps in a grid that fills the screen."""
    im = Image.new("RGB", (1280, 720), (16, 14, 18))
    art = paper("rooftop", 1.5, grey=True)
    d = ImageDraw.Draw(im)
    boxes = [(14, 14, 520, 400), (532, 14, 810, 196), (822, 14, 1038, 196), (1050, 14, 1266, 196),
             (532, 208, 900, 400), (912, 208, 1266, 400), (14, 412, 420, 650), (432, 412, 820, 650)]
    for i, (x0, y0, x1, y1) in enumerate(boxes):
        w, h = x1 - x0, y1 - y0
        im.paste(ImageOps.fit(art, (w, h), centering=(R.random(), R.random())), (x0, y0))
        for gy in range(y0, y1, 7):   # screentone
            for gx in range(x0 + (gy // 7 % 2) * 3, x1, 7):
                d.point((gx, gy), fill=(0, 0, 0))
        d.rectangle((x0, y0, x1, y1), outline=(245, 243, 236), width=5)
        s = 128 if i == 0 else 88
        put(im, i, x0 + (w - s) // 2, y0 + (h - s) // 2 - 12, s, lambda t: ImageOps.grayscale(t).convert("RGB"))
        f = font(34 if i == 0 else 22)
        tw = d.textlength(NAMES[i], font=f)
        d.rectangle((x0 + 10, y1 - f.size - 24, x0 + tw + 30, y1 - 10), fill=(245, 243, 236))
        d.text((x0 + 20, y1 - f.size - 22), NAMES[i], font=f, fill=(16, 14, 18))
    d.ellipse((860, 430, 1250, 630), fill=(245, 243, 236))
    d.polygon(((920, 600), (880, 664), (975, 620)), fill=(245, 243, 236))
    d.multiline_text((925, 492), "Vixen sent you\na message!", font=font(28), fill=(16, 14, 18), align="center")
    d.text((20, 670), "START", font=font(28), fill=(245, 243, 236))
    d.text((1180, 670), "06:48", font=font(28), fill=(245, 243, 236))
    return im


def dock():
    """9: quiet and modern: the wallpaper does the work, a floating dock, frosted windows."""
    im = paper("window")
    glass(im, (300, 90, 980, 520), (12, 20, 34, 190), (160, 200, 230, 90), 18)
    glass(im, (300, 618, 980, 704), (12, 20, 34, 180), (160, 200, 230, 90), 22)
    d = ImageDraw.Draw(im)
    ink, soft = (226, 238, 250), (150, 180, 205)
    d.text((328, 104), "Collection", font=font(22), fill=ink)
    d.ellipse((942, 112, 958, 128), fill=(230, 100, 110))
    for i in range(8):
        x, y = 336 + (i % 4) * 156, 164 + (i // 4) * 172
        put(im, (i + 2) % 8, x + 24, y, 92)
        centre(d, x + 70, y + 106, "Item %02d" % (i + 1), font(16), soft)
    for i in range(8):
        put(im, i, 326 + i * 80, 632, 58)
    d.ellipse((511, 693, 519, 701), fill=ink)
    d.text((40, 30), "06:48", font=font(64), fill=ink)
    d.text((44, 112), "Friday 1 January  ·  User 2", font=font(18), fill=soft)
    return im


sheet = Image.new("RGB", (2560, 2160))
label = font(34)
for n, (title, make) in enumerate((("4. Military surplus", surplus), ("5. Console menu", console), ("6. Taped-up fan desktop", taped),
                                   ("7. Propaganda poster", brutal), ("8. Manga panels", manga), ("9. Quiet dock", dock))):
    im = make()
    im.save(os.path.join(ROOT, "shots", "desktop_%d.png" % (n + 4)))
    d = ImageDraw.Draw(im)
    tw = d.textlength(title, font=label)
    d.rectangle((1280 - tw - 40, 0, 1280, 56), fill=(0, 0, 0))
    d.text((1280 - tw - 20, 6), title, font=label, fill=(255, 255, 255))
    sheet.paste(im, ((n % 2) * 1280, (n // 2) * 720))
sheet.resize((1920, 1620), Image.LANCZOS).save(os.path.join(ROOT, "shots", "desktop_looks2.png"))

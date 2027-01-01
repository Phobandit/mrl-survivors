"""Load screen and Select User mock-ups in the T1 terminal theme, named MRL-OS. Pictures only.
python -I bedroom_boot_login.py  writes shots/boot_looks.png and login_looks.png"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
PIXEL = os.path.join(ROOT, "assets", "fonts", "VT323-Regular.ttf")
INK, ACCENT, BACK = (160, 232, 245), (255, 100, 180), (6, 11, 18)
SOFT, LINE, BAR = (112, 168, 188), (52, 100, 118), (20, 42, 56)
HEAD = Image.open(os.path.join(ROOT, "assets", "ui", "title_logo.png")).convert("RGBA").crop((0, 0, 87, 73))


def f(size):
    return ImageFont.truetype(PIXEL, size)


def centre(d, x, y, s, size, fill):
    d.text((x - d.textlength(s, font=f(size)) / 2, y), s, font=f(size), fill=fill)


def head(im, cx, y, k):
    h = HEAD.resize((HEAD.width * k, HEAD.height * k), Image.NEAREST)
    im.paste(h, (cx - h.width // 2, y), h)


def wordmark(im, cx, y, k):
    """"MRL-OS" as chunky pixels with a dark pink drop shadow."""
    m = Image.new("L", (120, 40))
    ImageDraw.Draw(m).text((0, 0), "MRL-OS", font=f(40), fill=255)
    m = m.crop(m.getbbox()).point(lambda v: 255 if v > 110 else 0)
    m = m.resize((m.width * k, m.height * k), Image.NEAREST)
    x = cx - m.width // 2
    im.paste((120, 30, 82), (x + k, y + k), m)
    im.paste(ACCENT, (x, y), m)


def blocks(d, x, y, w, n=24, share=0.62):
    d.rectangle((x, y, x + w, y + 30), outline=INK, width=2)
    step = (w - 8) / n
    for i in range(int(n * share)):
        d.rectangle((x + 6 + i * step, y + 6, x + 4 + (i + 1) * step - 2, y + 24), fill=INK)


def window(d, box, title):
    d.rectangle(box, fill=BACK, outline=INK, width=2)
    x0, y0, x1, _ = box
    d.rectangle((x0 + 2, y0 + 2, x1 - 2, y0 + 42), fill=BAR)
    d.line((x0, y0 + 44, x1, y0 + 44), fill=INK, width=2)
    d.text((x0 + 18, y0 + 6), "> " + title, font=f(32), fill=INK)


def button(d, box, s, fill=None, line=INK, ink=INK, size=30):
    d.rectangle(box, fill=fill or BACK, outline=line, width=2)
    centre(d, (box[0] + box[2]) / 2, (box[1] + box[3]) / 2 - size * 0.52, s, size, ink)


def avatar(d, x, y, colour, new):
    rows = ("....####....", "...######...", "...######...", "...######...", "....####....", "............",
            "..########..", ".##########.", "############", "############")
    for j, r in enumerate(rows):
        for i, c in enumerate(r):
            if c == "#":
                d.rectangle((x + i * 6, y + j * 6, x + i * 6 + 5, y + j * 6 + 5), fill=colour)
    if new:
        d.rectangle((x + 60, y + 42, x + 84, y + 66), fill=ACCENT)
        d.rectangle((x + 70, y + 47, x + 74, y + 61), fill=BACK)
        d.rectangle((x + 65, y + 52, x + 79, y + 56), fill=BACK)


def wall(bright):
    im = Image.open(os.path.join(ROOT, "assets", "ui", "pc", "wallpapers", "towers.png")).convert("RGB")
    return ImageEnhance.Brightness(im).enhance(bright)


def scan(im):
    a = np.asarray(im, np.float32)
    a[::3] *= 0.86
    return Image.fromarray(a.astype(np.uint8))


def boot_log():
    im = Image.new("RGB", (1280, 720), BACK)
    d = ImageDraw.Draw(im)
    d.text((70, 56), "MRL-OS  v2.7", font=f(44), fill=ACCENT)
    d.text((70, 104), "(c) MRL", font=f(28), fill=SOFT)
    for i, (s, state) in enumerate((("memory check", "OK"), ("display adapter", "OK"), ("sound device", "OK"),
                                    ("mounting /toybox", "OK"), ("waking the slime", "OK"), ("loading user profiles", ".."))):
        y = 180 + i * 42
        d.text((70, y), "%s %s" % (s, "." * (32 - len(s))), font=f(32), fill=INK)
        d.text((620, y), "[ %s ]" % state, font=f(32), fill=ACCENT if state == ".." else INK)
    head(im, 1040, 210, 4)
    blocks(d, 70, 610, 1140, n=48)
    d.text((70, 568), "Starting MRL-OS", font=f(30), fill=INK)
    return im


def boot_logo():
    im = Image.new("RGB", (1280, 720), BACK)
    head(im, 640, 44, 4)
    wordmark(im, 640, 356, 7)
    d = ImageDraw.Draw(im)
    blocks(d, 420, 550, 440)
    centre(d, 640, 592, "Starting up...", 28, SOFT)
    return im


def boot_window():
    im = wall(0.28)
    d = ImageDraw.Draw(im)
    window(d, (340, 130, 940, 590), "BOOT")
    head(im, 640, 188, 3)
    wordmark(im, 640, 418, 4)
    blocks(d, 420, 516, 440)
    centre(d, 640, 554, "Starting up...", 28, SOFT)
    return im


def cards(d, y0):
    for i, (name, colour) in enumerate((("User 2", (95, 190, 240)), ("New User", (245, 185, 70)), ("New User", (95, 235, 145)))):
        x = 364 + i * 192
        pick = i == 0
        d.rectangle((x, y0, x + 168, y0 + 196), fill=(30, 14, 30) if pick else BACK, outline=ACCENT if pick else LINE, width=3 if pick else 2)
        avatar(d, x + 48, y0 + 36, colour, i > 0)
        centre(d, x + 84, y0 + 142, name, 32, ACCENT if pick else INK)


def corners(d):
    button(d, (20, 662, 210, 704), "Delete User", line=(120, 60, 70), ink=(210, 130, 140), size=28)
    button(d, (1070, 662, 1260, 704), "Shut Down", line=(210, 80, 90), ink=(255, 140, 150), size=28)


def login_plain():
    im = wall(0.6)
    d = ImageDraw.Draw(im)
    centre(d, 641, 172, "> SELECT USER_", 56, (0, 0, 0))
    centre(d, 639, 170, "> SELECT USER_", 56, INK)
    cards(d, 258)
    button(d, (520, 482, 760, 532), "LOG IN", fill=INK, ink=BACK, size=34)
    corners(d)
    return im


def login_window():
    im = wall(0.7)
    d = ImageDraw.Draw(im)
    window(d, (320, 132, 960, 560), "SELECT USER")
    cards(d, 214)
    button(d, (520, 444, 760, 494), "LOG IN", fill=INK, ink=BACK, size=34)
    d.text((344, 516), "3 profiles on this machine", font=f(28), fill=SOFT)
    d.rectangle((0, 652, 1280, 720), fill=BACK)
    d.line((0, 652, 1280, 652), fill=INK, width=2)
    corners(d)
    centre(d, 640, 670, "MRL-OS", 32, SOFT)
    return im


def login_brand():
    im = wall(0.45)
    head(im, 640, 12, 2)
    wordmark(im, 640, 164, 4)
    d = ImageDraw.Draw(im)
    cards(d, 300)
    button(d, (520, 524, 760, 574), "LOG IN", fill=INK, ink=BACK, size=34)
    corners(d)
    return im


def sheet(name, items):
    out = Image.new("RGB", (1280, 2160))
    for i, (title, make) in enumerate(items):
        im = scan(make())
        d = ImageDraw.Draw(im)
        w = d.textlength(title, font=f(40))
        d.rectangle((1280 - w - 28, 0, 1280, 48), fill=(0, 0, 0))
        d.text((1280 - w - 14, 4), title, font=f(40), fill=(255, 255, 255))
        out.paste(im, (0, i * 720))
        ImageDraw.Draw(out).line((0, i * 720, 1280, i * 720), fill=(255, 255, 255), width=3)
    out.save(os.path.join(ROOT, "shots", name))


if __name__ == "__main__":
    sheet("boot_looks.png", (("B1. Boot log", boot_log), ("B2. Logo on black", boot_logo), ("B3. Boot window", boot_window)))
    sheet("login_looks.png", (("L1. Plain", login_plain), ("L2. Window", login_window), ("L3. With logo", login_brand)))

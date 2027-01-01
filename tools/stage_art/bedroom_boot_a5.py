"""Variations on boot screen A5 (text-art logo head beside the name). Pictures only.
python -I bedroom_boot_a5.py  writes shots/boot_a5.png and boot_a5_<n>.png"""
import os, runpy
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
b = runpy.run_path(os.path.join(HERE, "bedroom_boot_ascii.py"), run_name="base")
f, ROOT, INK, SOFT, PINK, HEAD, WORD = (b[k] for k in ("f", "ROOT", "INK", "SOFT", "PINK", "HEAD", "WORD"))
fit, solid, text, stroke, bar, finish, screen = (b[k] for k in ("fit", "solid", "text", "stroke", "bar", "finish", "screen"))
label_text = ImageDraw.Draw


def base_a5():
    im = screen()
    text(im, HEAD, 300, 130, 54, 20)
    solid(im, fit(WORD, 640), 880, 300)
    ImageDraw.Draw(im).text((562, 450), "MRL-OS v2.7  (c) MRL", font=f(28), fill=SOFT)
    bar(im, 610, 1100)
    return im


def fine():
    """Twice as many, smaller characters: the drawing gets smoother."""
    im = screen()
    text(im, HEAD, 320, 104, 82, 15)
    solid(im, fit(WORD, 600), 920, 280)
    bar(im, 610, 1100)
    return im


def fetch():
    """Like a terminal's system-info readout."""
    im = screen()
    text(im, HEAD, 300, 120, 54, 20)
    solid(im, fit(WORD, 520), 880, 132)
    d = ImageDraw.Draw(im)
    d.line((620, 320, 1140, 320), fill=SOFT, width=2)
    for i, (k, v) in enumerate((("user", "guest@bedroom"), ("os", "MRL-OS 2.7"), ("shell", "toysh"), ("toys", "26 on file"), ("uptime", "0 days, 0:00"))):
        d.text((620, 340 + i * 40), k, font=f(32), fill=PINK)
        d.text((800, 340 + i * 40), v, font=f(32), fill=INK)
    for i, col in enumerate(((20, 42, 56), (52, 100, 118), SOFT, INK, PINK, (190, 150, 255), (245, 205, 75), (95, 235, 145))):
        d.rectangle((620 + i * 44, 556, 658 + i * 44, 580), fill=col)
    bar(im, 636, 1100)
    return im


def boxed():
    """A text-mode frame with a divider between head and name."""
    im = screen()
    d = ImageDraw.Draw(im)
    for inset in (0, 8):
        d.rectangle((40 + inset, 60 + inset, 1240 - inset, 660 - inset), outline=SOFT, width=2)
    d.line((560, 100, 560, 500), fill=SOFT, width=2)
    d.line((80, 530, 1200, 530), fill=SOFT, width=2)
    text(im, HEAD, 308, 112, 50, 19)
    solid(im, fit(WORD, 560), 890, 230)
    d = ImageDraw.Draw(im)
    d.text((614, 416), "MRL-OS v2.7  (c) MRL", font=f(28), fill=SOFT)
    d.text((80, 552), "Starting up...", font=f(30), fill=INK)
    bar(im, 598, 1120)
    return im


def two_tone():
    """Hair and outline in pink, the face in the terminal's blue."""
    im = screen()
    face = lambda c, i, j: stroke(c)
    text(im, HEAD, 300, 130, 54, 20, face)
    a = np.asarray(im).copy()
    y, x = np.mgrid[0:720, 0:1280]
    inside = ((x - 285) / 118.0) ** 2 + ((y - 385) / 100.0) ** 2 < 1
    lit = inside & (a[..., 0].astype(int) > 90)
    a[lit] = (a[lit] / np.array(PINK) * np.array(INK)).clip(0, 255)
    im = Image.fromarray(a.astype(np.uint8))
    solid(im, fit(WORD, 640), 880, 300)
    bar(im, 610, 1100)
    return im


def mirrored():
    im = screen()
    solid(im, fit(WORD, 640), 400, 300)
    ImageDraw.Draw(im).text((82, 450), "MRL-OS v2.7  (c) MRL", font=f(28), fill=SOFT)
    text(im, HEAD, 980, 130, 54, 20)
    bar(im, 610, 1100)
    return im


if __name__ == "__main__":
    sheet = Image.new("RGB", (2560, 2160))
    big = f(46)
    for n, (title, make) in enumerate((("A5. As you saw it", base_a5), ("A5-b. Finer characters", fine),
                                       ("A5-c. System readout", fetch), ("A5-d. Framed", boxed),
                                       ("A5-e. Two colours", two_tone), ("A5-f. Swapped", mirrored))):
        im = finish(make())
        im.save(os.path.join(ROOT, "shots", "boot_a5_%d.png" % (n + 1)))
        d = ImageDraw.Draw(im)
        w = d.textlength(title, font=big)
        d.rectangle((1280 - w - 30, 0, 1280, 54), fill=(0, 0, 0))
        d.text((1280 - w - 15, 5), title, font=big, fill=(255, 255, 255))
        sheet.paste(im, ((n % 2) * 1280, (n // 2) * 720))
    d = ImageDraw.Draw(sheet)
    d.line((1280, 0, 1280, 2160), fill=(120, 120, 120), width=4)
    for y in (720, 1440):
        d.line((0, y, 2560, y), fill=(120, 120, 120), width=4)
    sheet.resize((1920, 1620), Image.LANCZOS).save(os.path.join(ROOT, "shots", "boot_a5.png"))


def export():
    """The two pictures A5-c needs in game, pink on clear, at their on-screen size."""
    out = os.path.join(ROOT, "assets", "ui", "pc", "boot")
    os.makedirs(out, exist_ok=True)
    art = screen()
    art.paste((0, 0, 0), (0, 0, 1280, 720))
    text(art, HEAD, 300, 120, 54, 20, fill=(255, 255, 255))
    alpha = art.convert("L")
    box = alpha.getbbox()
    for name, mask in (("head", alpha.crop(box)), ("wordmark", fit(WORD, 520))):
        im = Image.new("RGBA", mask.size, PINK + (0,))
        im.putalpha(mask)
        im.save(os.path.join(out, name + ".png"))
        print(name, mask.size)
    print("head at", box[:2], "wordmark at", (880 - 260, 132))


if __name__ == "__main__":
    export()

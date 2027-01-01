"""Text-art boot screens made from the MRL company logo (assets/ui/mrl_logo.png), with "-OS" lettering added to
the logo's own "MRL". Pictures only. python -I bedroom_boot_ascii.py  writes shots/boot_ascii.png, boot_ascii_<n>.png"""
import os, random, runpy
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
base = runpy.run_path(os.path.join(HERE, "bedroom_boot_login.py"), run_name="base")
f, ROOT, INK, BACK, SOFT = (base[k] for k in ("f", "ROOT", "INK", "BACK", "SOFT"))
PINK = (255, 138, 176)   # the logo's own pink
A = Image.open(os.path.join(ROOT, "assets", "ui", "mrl_logo.png")).convert("RGBA").getchannel("A")
A = A.resize((A.width * 8, A.height * 8), Image.BICUBIC).point(lambda v: 255 if v > 120 else 0)
HEAD = A.crop((0, 0, 145 * 8, 126 * 8))
MRL = A.crop((145 * 8, 68 * 8, 286 * 8, 157 * 8))
MRL = MRL.crop(MRL.getbbox())


def wordmark():
    """MRL from the logo, then -OS in a heavy face at the same height."""
    cap = (118 - 71) * 8   # height of the M, without the R's tail
    face = ImageFont.truetype("C:/Windows/Fonts/ariblk.ttf", 900)
    os_ = Image.new("L", (2600, 1300))
    ImageDraw.Draw(os_).text((100, 0), "OS", font=face, fill=255)
    os_ = os_.crop(os_.getbbox())
    os_ = os_.resize((round(os_.width * cap / os_.height), cap), Image.LANCZOS)
    dash, gap = 190, 70
    out = Image.new("L", (MRL.width + gap * 3 + dash + os_.width, MRL.height))
    out.paste(MRL, (0, 0))
    x = MRL.width + gap
    ImageDraw.Draw(out).rectangle((x, cap // 2 - 45, x + dash, cap // 2 + 45), fill=255)
    out.paste(os_, (x + dash + gap, 0))
    return out


WORD = wordmark()


def fit(m, w):
    return m.resize((w, round(m.height * w / m.width)), Image.LANCZOS)


def solid(im, mask, cx, y, fill=PINK):
    im.paste(fill, (cx - mask.width // 2, y), mask)


def cells(mask, cols, cw, ch):
    """Yields (column, row, pixels) for each character cell the shape touches."""
    rows = round(mask.height * cols * cw / mask.width / ch)
    a = np.asarray(mask.resize((cols * 8, rows * 14), Image.LANCZOS)) > 110
    for j in range(rows):
        for i in range(cols):
            c = a[j * 14:(j + 1) * 14, i * 8:(i + 1) * 8]
            if c.mean() > 0.08:
                yield i, j, c


def stroke(c):
    """The character that best follows the line running through a cell."""
    y, x = np.nonzero(c)
    if c.mean() > 0.62:
        return "#"
    y = y * 1.0 - y.mean()
    x = x * 1.0 - x.mean()
    cov = np.cov(np.vstack([x, -y])) if len(x) > 2 else np.eye(2)
    val, vec = np.linalg.eigh(cov)
    if val[1] < val[0] * 1.8:
        return "+" if c.mean() > 0.3 else ("." if c.mean() < 0.16 else "o")
    ang = np.degrees(np.arctan2(vec[1, 1], vec[0, 1])) % 180
    if ang < 25 or ang > 155:
        return "_" if np.nonzero(c)[0].mean() > 8 else "-"
    return "/" if ang < 65 else ("|" if ang < 115 else "\\")


def text(im, mask, cx, y, cols, size, pick=lambda c, i, j: stroke(c), fill=PINK):
    d = ImageDraw.Draw(im)
    font = f(size)
    cw, ch = d.textlength("M", font=font), size * 0.82
    x0 = cx - cols * cw / 2
    for i, j, c in cells(mask, cols, cw, ch):
        d.text((x0 + i * cw, y + j * ch), pick(c, i, j), font=font, fill=fill)


def bar(im, y, w=440):
    d = ImageDraw.Draw(im)
    x = 640 - w // 2
    d.rectangle((x, y, x + w, y + 24), outline=INK, width=2)
    for i in range(int((w - 8) / 16 * 0.62)):
        d.rectangle((x + 6 + i * 16, y + 6, x + 16 + i * 16, y + 18), fill=INK)


def finish(im):
    soft = ImageEnhance.Brightness(im.filter(ImageFilter.GaussianBlur(5))).enhance(0.75)
    a = np.asarray(ImageChops.screen(im, soft), np.float32)
    a[2::3] *= 0.72
    return Image.fromarray(a.astype(np.uint8))


def screen():
    return Image.new("RGB", (1280, 720), BACK)


def strokes():
    im = screen()
    text(im, HEAD, 640, 24, 56, 21)
    solid(im, fit(WORD, 520), 640, 474)
    bar(im, 668)
    return im


def all_text():
    im = screen()
    text(im, HEAD, 640, 16, 56, 20)
    text(im, WORD, 640, 442, 68, 22, lambda c, i, j: "#" if c.mean() > 0.55 else stroke(c))
    bar(im, 676)
    return im


def letters():
    im = screen()
    spell = lambda c, i, j: "MRL"[(i + j * 2) % 3]
    text(im, HEAD, 640, 20, 70, 16, spell)
    text(im, WORD, 640, 448, 84, 16, spell, INK)
    bar(im, 672)
    return im


def dots():
    im = screen()
    d = ImageDraw.Draw(im)
    m = fit(HEAD, 74)
    for y in range(m.height):
        for x in range(m.width):
            on = m.getpixel((x, y)) > 100
            px, py = 640 - m.width * 3 + x * 6, 24 + y * 6
            d.rectangle((px + 1, py + 1, px + 4, py + 4), fill=PINK if on else (22, 20, 34))
    solid(im, fit(WORD, 520), 640, 456)
    bar(im, 668)
    return im


def lockup():
    """Head and name side by side, the way the company logo sits."""
    im = screen()
    text(im, HEAD, 300, 130, 54, 20)
    solid(im, fit(WORD, 640), 880, 300)
    ImageDraw.Draw(im).text((562, 450), "MRL-OS v2.7  (c) MRL", font=f(28), fill=SOFT)
    bar(im, 610, 1100)
    return im


def code():
    im = screen()
    d = ImageDraw.Draw(im)
    r = random.Random(3)
    for y in range(0, 720, 20):
        d.text((4, y), "".join(r.choice("01      ") for _ in range(160)), font=f(20), fill=(20, 48, 62))
    d.rectangle((300, 20, 980, 700), fill=BACK)
    text(im, HEAD, 640, 24, 56, 21, lambda c, i, j: r.choice("01") if c.mean() < 0.4 else "@")
    solid(im, fit(WORD, 520), 640, 474)
    bar(im, 668)
    return im


if __name__ == "__main__":
    sheet = Image.new("RGB", (2560, 2160))
    label = f(46)
    for n, (title, make) in enumerate((("A1. Line characters", strokes), ("A2. Name in characters too", all_text),
                                       ("A3. Spelled out in MRL", letters), ("A4. Dot matrix", dots),
                                       ("A5. Side by side", lockup), ("A6. Ones and zeros", code))):
        im = finish(make())
        im.save(os.path.join(ROOT, "shots", "boot_ascii_%d.png" % (n + 1)))
        d = ImageDraw.Draw(im)
        w = d.textlength(title, font=label)
        d.rectangle((1280 - w - 30, 0, 1280, 54), fill=(0, 0, 0))
        d.text((1280 - w - 15, 5), title, font=label, fill=(255, 255, 255))
        sheet.paste(im, ((n % 2) * 1280, (n // 2) * 720))
    d = ImageDraw.Draw(sheet)
    d.line((1280, 0, 1280, 2160), fill=(120, 120, 120), width=4)
    for y in (720, 1440):
        d.line((0, y, 2560, y), fill=(120, 120, 120), width=4)
    sheet.resize((1920, 1620), Image.LANCZOS).save(os.path.join(ROOT, "shots", "boot_ascii.png"))

"""B1 boot log versions in the T1 theme; two lines per boot come at random from POOL. Pictures only.
No character art on these screens: the pool is innuendo. python -I bedroom_boot_b1.py  writes shots/boot_b1.png"""
import os, random, runpy
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
base = runpy.run_path(os.path.join(HERE, "bedroom_boot_login.py"), run_name="base")
f, wall, scan, window, blocks, wordmark = (base[k] for k in ("f", "wall", "scan", "window", "blocks", "wordmark"))
INK, ACCENT, BACK, SOFT, LINE, BAR, ROOT = (base[k] for k in ("INK", "ACCENT", "BACK", "SOFT", "LINE", "BAR", "ROOT"))

POOL = [
    ("checking your hardware", "NICE"), ("spinning up your hard drive", "OH MY"), ("floppy drive detected", "NOT FOR LONG"),
    ("inserting user key", "GENTLY"), ("mounting your volumes", "EAGERLY"), ("establishing handshake", "HOLD IT LONGER"),
    ("expanding memory", "IMPRESSIVE"), ("probing open ports", "OOH"), ("syncing with your device", "IN RHYTHM"),
    ("thermal check", "RUNNING HOT"), ("overclocking", "DON'T STOP"), ("granting root access", "BE GENTLE"),
    ("lowering the firewall", "JUST FOR YOU"), ("scanning the back door", "NOT TONIGHT"),
    ("clearing browser history", "YOU'RE WELCOME"), ("uploading affection.dll", "ALL OF IT"),
]
FIXED = [("memory check", "OK"), ("display adapter", "OK"), ("sound device", "OK"), ("mounting /toybox", "OK"),
         ("loading user profiles", "..")]


def lines(seed):
    """The five fixed lines with two pool lines slipped in at random places."""
    r = random.Random(seed)
    out = [(s, t, False) for s, t in FIXED]
    for s, t in r.sample(POOL, 2):
        out.insert(r.randrange(1, len(out)), (s, t, True))
    return out


def log(d, x, y, seed, col, size=32, step=42):
    for i, (s, state, flirt) in enumerate(lines(seed)):
        ink = ACCENT if flirt else INK
        d.text((x, y + i * step), "%s %s" % (s, "." * (31 - len(s))), font=f(size), fill=ink)
        d.text((x + col, y + i * step), "[ %s ]" % state, font=f(size), fill=ACCENT if flirt else INK)


def header(d, x, y):
    d.text((x, y), "MRL-OS  v2.7", font=f(44), fill=ACCENT)
    d.text((x, y + 48), "(c) MRL", font=f(28), fill=SOFT)


def full():
    im = Image.new("RGB", (1280, 720), BACK)
    d = ImageDraw.Draw(im)
    header(d, 70, 56)
    log(d, 70, 176, 3, 560, 36, 50)
    d.text((70, 568), "Starting MRL-OS", font=f(30), fill=INK)
    blocks(d, 70, 610, 1140, n=48)
    return im


def side_logo():
    im = Image.new("RGB", (1280, 720), BACK)
    wordmark(im, 1000, 190, 4)
    d = ImageDraw.Draw(im)
    d.text((70, 56), "MRL-OS  BIOS v2.7", font=f(36), fill=SOFT)
    log(d, 70, 150, 11, 520)
    for i, s in enumerate(("CPU     8 x 4.2 GHz", "RAM     32 GB", "DISK    71% full", "USERS   3")):
        d.text((930, 360 + i * 36), s, font=f(28), fill=SOFT)
    blocks(d, 70, 610, 1140, n=48)
    return im


def windowed():
    im = wall(0.32)
    d = ImageDraw.Draw(im)
    window(d, (220, 80, 1060, 640), "MRL-OS BOOT")
    log(d, 260, 160, 24, 520)
    d.text((260, 520), "Starting MRL-OS", font=f(30), fill=INK)
    blocks(d, 260, 562, 760, n=32)
    return im


def panels():
    im = Image.new("RGB", (1280, 720), BACK)
    d = ImageDraw.Draw(im)
    window(d, (40, 40, 830, 570), "SYSTEM LOG")
    log(d, 70, 120, 7, 545, 30, 58)
    window(d, (854, 40, 1240, 570), "STATUS")
    for i, (name, share) in enumerate((("CPU", 0.55), ("RAM", 0.4), ("DISK", 0.71), ("TEMP", 0.9), ("MOOD", 0.8))):
        y = 112 + i * 88
        d.text((884, y), name, font=f(30), fill=ACCENT if name in ("TEMP", "MOOD") else INK)
        blocks(d, 884, y + 34, 326, n=14, share=share)
    d.text((40, 590), "Starting MRL-OS", font=f(30), fill=INK)
    blocks(d, 40, 632, 1200, n=50)
    return im


out = Image.new("RGB", (2560, 1440))
for i, (title, make) in enumerate((("B1-a. Full screen", full), ("B1-b. Logo and specs", side_logo),
                                   ("B1-c. In a window", windowed), ("B1-d. Log and status", panels))):
    im = scan(make())
    d = ImageDraw.Draw(im)
    w = d.textlength(title, font=f(40))
    d.rectangle((1280 - w - 28, 0, 1280, 48), fill=(0, 0, 0))
    d.text((1280 - w - 14, 4), title, font=f(40), fill=(255, 255, 255))
    out.paste(im, ((i % 2) * 1280, (i // 2) * 720))
d = ImageDraw.Draw(out)
d.line((1280, 0, 1280, 1440), fill=(255, 255, 255), width=4)
d.line((0, 720, 2560, 720), fill=(255, 255, 255), width=4)
out.resize((1920, 1080), Image.LANCZOS).save(os.path.join(ROOT, "shots", "boot_b1.png"))

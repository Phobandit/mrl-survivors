"""T1 terminal desktop, refined: own 16x16 pixel icons, brighter text, wallpaper keeps its colour.
Picture only. python -I bedroom_desktop_t1.py <desktop_screenshot.png>  writes shots/t1_refined.png"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
SHOT = Image.open(sys.argv[1]).convert("RGB")
PIXEL = os.path.join(ROOT, "assets", "fonts", "VT323-Regular.ttf")
NAMES = ["MRL-Survivors", "Royal Parlor", "Collection", "Parley", "Equipment", "Quests", "Glossary", "Test Lab"]
APP = [(255, 110, 180), (190, 150, 255), (245, 160, 85), (135, 150, 255), (140, 190, 245), (245, 205, 75), (85, 210, 230), (95, 235, 145)]
INK, ACCENT, BACK = (160, 232, 245), (255, 100, 180), (6, 11, 18)
SOFT, LINE = (112, 168, 188), (52, 100, 118)

ART = {
    1: """
................
..#....##....#..
..##..####..##..
..############..
..############..
................
.##############.
################
##.##.##.##.##.#
................
.##############.
.##....##.....#.
.##....##.....#.
.##############.
.##############.
................""",
    2: """
################
#..............#
#..##...####...#
#.####..####...#
#..##...####...#
################
#..............#
#...####....##.#
#...####...####
#...####...####
################
#..............#
#..###..##..##.#
#..###.####.##.#
################
.##..........##.""",
    3: """
................
.###########....
#############...
##.........##...
##.##.##.##.##..
##.........##.#.
#############..#
.###########...#
...##..#.......#
...#...#########
.......########.
............##..
............#...
................
................
................""",
    4: """
................
...####..####...
..######.#####..
.######....####.
###.###.##.###.#
##..####..####.#
....#######.....
....###.###.....
....###.###.....
....###.###.....
....###.###.....
....###.###.....
....###.###.....
....#######.....
................
................""",
    5: """
..############..
..#..........#..
..#.######...#..
..#..........#..
..#.#####..#.#..
..#.......##.#..
..#.###.#.#..#..
..#......#...#..
..#..........#..
..#.########.#..
..#..........#..
..#.######...#..
..#..........#..
..############..
................
................""",
    6: """
................
.#####....#####.
#.....#..#.....#
#.###..##..###.#
#......##......#
#.###..##..###.#
#......##......#
#.###..##..###.#
#......##......#
#.###..##..###.#
#......##......#
#.#####..#####.#
.######..######.
................
................
................""",
    7: """
.....######.....
......#..#......
......#..#......
......#..#......
......#..#......
.....#....#.....
.....#....#.....
....#......#....
...#........#...
...##########...
..####.#######..
.########.#####.
.##############.
..############..
................
................""",
}


def f(size):
    return ImageFont.truetype(PIXEL, size)


def glyph(i):
    if i == 0:   # the game's own mascot, taken from its icon
        a = np.asarray(SHOT.crop((43, 31, 93, 81)).convert("L"), np.float32)
        return Image.fromarray((np.clip((a - 70) / 90, 0, 1) * 255).astype(np.uint8)).resize((48, 48), Image.LANCZOS)
    rows = ART[i].strip("\n").split("\n")
    m = np.array([[255 if x < len(r) and r[x] == "#" else 0 for x in range(16)] for r in rows], np.uint8)
    return Image.fromarray(m).resize((48, 48), Image.NEAREST)


def desktop():
    wall = Image.open(os.path.join(ROOT, "assets", "ui", "pc", "wallpapers", "towers.png")).convert("RGB")
    im = ImageEnhance.Brightness(wall).enhance(0.8)
    d = ImageDraw.Draw(im)

    def box(b, line=LINE, fill=BACK, width=2):
        d.rectangle(b, fill=fill, outline=line, width=width)

    def put(i, x, y):
        im.paste(Image.new("RGB", (48, 48), APP[i]), (x, y), glyph(i))

    def text(x, y, s, size=26, fill=INK, shadow=False):
        if shadow:
            d.text((x + 2, y + 2), s, font=f(size), fill=(0, 0, 0))
        d.text((x, y), s, font=f(size), fill=fill)

    for i, name in enumerate(NAMES):
        x, y = 46 + (i // 5) * 124, 20 + (i % 5) * 118
        box((x, y, x + 64, y + 64), APP[i])
        put(i, x + 8, y + 8)
        w = d.textlength(name, font=f(24))
        if i == 2:
            d.rectangle((x + 27 - w / 2, y + 69, x + 37 + w / 2, y + 93), fill=ACCENT)
        text(x + 32 - w / 2, y + 69, name, 24, BACK if i == 2 else INK, shadow=i != 2)
    # window
    box((500, 60, 1220, 540), INK)
    d.rectangle((502, 62, 1218, 102), fill=(20, 42, 56))
    d.line((500, 104, 1220, 104), fill=INK, width=2)
    text(518, 68, "> COLLECTION", 32)
    for k, s in enumerate(("_", "x")):
        box((1138 + k * 40, 68, 1168 + k * 40, 96), LINE)
        text(1147 + k * 40, 65, s, 30, INK if s == "_" else ACCENT)
    text(524, 118, "8 of 26 toys on file", 28, SOFT)
    for i in range(8):
        x, y = 524 + (i % 4) * 170, 160 + (i // 4) * 166
        pick = i == 1
        box((x, y, x + 154, y + 150), ACCENT if pick else LINE, (30, 14, 30) if pick else (10, 20, 30))
        put((i + 2) % 8, x + 53, y + 34)
        s = "ITEM_%02d" % (i + 1)
        text(x + 77 - d.textlength(s, font=f(26)) / 2, y + 114, s, 26, ACCENT if pick else INK)
    text(524, 500, "> _", 28)
    # Start menu
    box((8, 392, 304, 660), INK)
    d.rectangle((10, 394, 302, 432), fill=(20, 42, 56))
    d.line((8, 434, 304, 434), fill=INK, width=2)
    text(28, 398, "USER 2", 32)
    for i, s in enumerate(("Settings", "Change user", "Patch notes", "Get up from desk", "Shut down")):
        y = 444 + i * 42
        if i == 3:
            d.rectangle((16, y, 296, y + 36), fill=ACCENT)
        text(32, y + 3, s, 30, BACK if i == 3 else INK)
    # taskbar
    d.rectangle((0, 668, 1280, 720), fill=BACK)
    d.line((0, 668, 1280, 668), fill=INK, width=2)
    d.rectangle((8, 674, 118, 714), fill=INK)
    text(34, 677, "START", 32, BACK)
    box((132, 674, 320, 714), LINE, (20, 42, 56))
    text(148, 679, "> Collection", 28)
    text(1196, 679, "06:48", 30)
    a = np.asarray(im, np.float32)
    a[::3] *= 0.86   # lighter scanlines, so text stays sharp
    return Image.fromarray(a.astype(np.uint8))


desktop().save(os.path.join(ROOT, "shots", "t1_refined.png"))

# The icons as white-on-clear PNGs, named after pc_apps.gd ids: the game tints them.
OUT = os.path.join(ROOT, "assets", "ui", "pc", "terminal")
os.makedirs(OUT, exist_ok=True)
for i, key in enumerate(("survivors", "parlor", "collection", "parley", "equipment", "quests", "glossary", "test_lab")):
    m = glyph(i) if i == 0 else glyph(i).resize((16, 16), Image.NEAREST)
    icon = Image.new("RGBA", m.size, (255, 255, 255, 0))
    icon.putalpha(m)
    icon.save(os.path.join(OUT, key + ".png"))

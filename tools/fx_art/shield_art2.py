"""Louder riot shields on the notched shape: anime armour language (horns, spikes, faces, huge emblems).
python -I tools/fx_art/shield_art2.py          the numbered sheet, shots/art_shields3.png
python -I tools/fx_art/shield_art2.py <11-16>  install that one as the carried shield and the weapon icon"""
import math, os, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(HERE, "..", "stage_art")); sys.dont_write_bytecode = True
import kit

INK, WHITE = (14, 6, 18, 255), (250, 248, 244, 255)
RED, DRED, LRED = (226, 30, 48, 255), (140, 14, 40, 255), (255, 92, 84, 255)
GOLD, DGOLD = (255, 204, 40, 255), (214, 118, 20, 255)
BLACK, GREY, LGREY = (32, 26, 40, 255), (70, 62, 86, 255), (190, 192, 214, 255)
ORANGE, CYAN = (255, 128, 20, 255), (80, 236, 255, 255)
W, H, M = 34, 52, 9                       # body size and the margin that horns and spikes use
SHAPE = [(0, 0), (.3, 0), (.38, .08), (.62, .08), (.7, 0), (1, 0), (1, .66), (.5, 1), (0, .66)]


def shield(n):
    size = (W + 2 * M, H + 2 * M)
    im = Image.new("RGBA", size)
    P = lambda pts: [(M + round(x * (W - 1)), M + round(y * (H - 1))) for x, y in pts]
    mask = Image.new("L", size)
    ImageDraw.Draw(mask).polygon(P(SHAPE), fill=255)

    def out(pts, col, edge=True):           # a part that may stick out of the shield
        d = ImageDraw.Draw(im)
        d.polygon(P(pts), fill=col)
        if edge:
            d.line(P(pts + pts[:1]), fill=INK, width=1)

    def on(pts, col):                       # paint on the shield's face only
        over = Image.new("RGBA", size)
        ImageDraw.Draw(over).polygon(P(pts), fill=col)
        over.putalpha(ImageChops.multiply(over.getchannel("A"), mask))
        im.alpha_composite(over)

    def face(lit, mid, dark, rim):
        on([(0, 0), (1, 0), (1, 1), (0, 1)], mid)
        on([(0, 0), (.42, 0), (0, .62)], lit)                    # a hard triangular glint
        on([(.72, 0), (1, 0), (1, 1), (.5, 1), (.72, .7)], dark)
        ImageDraw.Draw(im).line(P(SHAPE + SHAPE[:1]), fill=rim, width=2)

    def both(pts, col, edge=True):
        out(pts, col, edge)
        out([(1 - x, y) for x, y in pts], col, edge)

    def visor(col, glare):                  # two slanted eyes that meet in a V
        for flip in (False, True):
            f = (lambda pts: [(1 - x, y) for x, y in pts]) if flip else (lambda pts: pts)
            on(f([(.05, .14), (.48, .27), (.44, .38), (.12, .32)]), INK)
            on(f([(.1, .17), (.44, .27), (.41, .34), (.16, .29)]), col)
            on(f([(.13, .19), (.24, .22), (.17, .27)]), glare)

    if n == 11:     # angry face: horns, V eyes, fangs
        both([(.06, .12), (-.22, -.15), (.3, .02)], GOLD)
        face(LRED, RED, DRED, INK)
        visor(GOLD, WHITE)
        on([(.14, .5), (.86, .5), (.68, .78), (.32, .78)], INK)
        for i in range(4):
            x = .18 + i * .16
            on([(x, .52), (x + .14, .52), (x + .07, .64)], WHITE)
        for i in range(3):
            x = .31 + i * .13
            on([(x, .77), (x + .12, .77), (x + .06, .67)], WHITE)
        on([(.44, .02), (.56, .02), (.5, .24)], GOLD)
    elif n == 12:   # rank star: white field, one huge black star, three little gold ones
        face(WHITE, (226, 226, 238, 255), (168, 170, 196, 255), INK)
        cx, cy = .5, .56
        pts = []
        for i in range(16):
            a = math.tau * i / 16 - math.pi / 2
            r = (.66 if i % 4 == 0 else .34) if i % 2 == 0 else .14
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r * .68))
        on(pts, INK)
        on([(.5, .47), (.6, .56), (.5, .65), (.4, .56)], RED)
        for x in (.18, .5, .82):
            on([(x, .11), (x + .04, .17), (x + .12, .18), (x + .05, .22), (x + .08, .29), (x, .25), (x - .08, .29), (x - .05, .22), (x - .12, .18), (x - .04, .17)], DGOLD)
    elif n == 13:   # black scourge: orange spikes all round, one slit eye
        for y in (.1, .3, .5):
            both([(.04, y), (-.26, y - .02), (.04, y + .14)], ORANGE)
        both([(.08, .02), (.06, -.18), (.28, .02)], ORANGE)
        out([(.38, .9), (.5, 1.17), (.62, .9)], ORANGE)
        face(GREY, BLACK, (20, 14, 26, 255), ORANGE)
        on([(.06, .24), (.94, .16), (.9, .3), (.1, .36)], INK)
        on([(.12, .26), (.88, .2), (.85, .27), (.15, .32)], ORANGE)
        on([(.16, .27), (.42, .25), (.2, .31)], (255, 232, 150, 255))
        on([(.5, .44), (.72, .62), (.5, .86), (.28, .62)], ORANGE)
        on([(.5, .52), (.62, .63), (.5, .76), (.38, .63)], INK)
    elif n == 14:   # flames licking up a black plate, gold V crest
        both([(.14, .04), (-.2, -.12), (.36, .03)], RED)
        face(GREY, BLACK, (20, 14, 26, 255), LGREY)
        for col, lift in ((RED, 0), (ORANGE, .12), (GOLD, .24)):
            on([(0, 1), (0, .4 + lift), (.14, .62 + lift * .6), (.22, .34 + lift), (.38, .66 + lift * .6), (.52, .3 + lift * 1.3),
                (.64, .64 + lift * .6), (.8, .36 + lift), (.86, .62 + lift * .6), (1, .42 + lift), (1, 1)], col)
        visor(CYAN, WHITE)
        on([(.36, .04), (.5, .2), (.64, .04), (.7, .07), (.5, .3), (.3, .07)], GOLD)
    elif n == 15:   # drill boss: a gold drill breaking out of the middle
        both([(.02, .06), (-.24, .2), (.02, .3)], LGREY)
        face(LRED, RED, DRED, INK)
        visor(GOLD, WHITE)
        out([(.22, .5), (.78, .5), (.5, 1.16)], GOLD)
        for i in range(4):
            y = .57 + i * .13
            half = .28 * (1 - (y - .5) / .66)
            ImageDraw.Draw(im).line(P([(.5 - half, y), (.5 + half, y - .07)]), fill=DGOLD, width=3)
        out([(.18, .45), (.82, .45), (.78, .53), (.22, .53)], LGREY)
    else:           # the word itself, huge, as the shows announce things
        both([(.06, .06), (-.2, -.1), (.3, .02)], INK)
        face(LRED, RED, DRED, WHITE)
        font = ImageFont.truetype("C:/Windows/Fonts/msgothic.ttc", 30)
        text = Image.new("L", size)
        d = ImageDraw.Draw(text)
        d.fontmode = "1"
        d.text((M + W / 2, M + H * .47), "\u76fe", font=font, fill=255, anchor="mm")
        edge = Image.new("RGBA", size, INK)
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (2, 2)):
            im.paste(edge, (dx, dy), text)
        im.paste(Image.new("RGBA", size, WHITE), (0, 0), text)
        on([(0, .72), (1, .62), (1, .68), (0, .78)], INK)
    return kit.rim(im)


if len(sys.argv) > 1:
    n = int(sys.argv[1])
    s = shield(n)
    s = s.crop(s.getbbox())
    s.save(os.path.join(ROOT, "assets", "weapons", "shield_c.png"))
    s.save(os.path.join(ROOT, "assets", "weapons", "riot_shield_c.png"))
    print("installed", n, s.size)
else:
    ground = Image.open(os.path.join(ROOT, "assets", "stages", "meadow", "ground.png")).convert("RGBA")
    idle = Image.open(os.path.join(ROOT, "assets", "heroes", "vixen_voss_c_idle8.png")).convert("RGBA")
    her = idle.crop((0, 0, idle.width // 4, idle.height // 8))
    CW, CH, Z = 150, 130, 4
    sheet = Image.new("RGB", (CW * Z * 3, CH * Z * 2))
    for i, n in enumerate(range(11, 17)):
        cell = Image.new("RGBA", (CW, CH))
        for y in range(0, CH, ground.height):
            for x in range(0, CW, ground.width):
                cell.alpha_composite(ground.crop((0, 0, min(ground.width, CW - x), min(ground.height, CH - y))), (x, y))
        cell.alpha_composite(her, (6, 10))
        s = shield(n)
        cell.alpha_composite(s, (90, 10 + 107 - 27 - s.height // 2))
        big = cell.resize((CW * Z, CH * Z), Image.NEAREST)
        ImageDraw.Draw(big).text((16, 10), str(n), fill=WHITE, font=ImageFont.load_default(44))
        sheet.paste(big.convert("RGB"), ((i % 3) * CW * Z, (i // 3) * CH * Z))
    sheet.save(os.path.join(ROOT, "shots", "art_shields3.png"))

"""Riot shield looks, drawn as pixel art at game size (anime cel shading, light from the upper left).
python -I tools/fx_art/shield_art.py            the numbered sheet, shots/art_shields2.png
python -I tools/fx_art/shield_art.py <1-10>      install that one as the carried shield and the weapon icon"""
import os, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(HERE, "..", "stage_art")); sys.dont_write_bytecode = True
import kit

INK, WHITE = (14, 6, 18, 255), (246, 246, 250, 255)


def shield(n, w, h):
    """n 1-4: the first four looks; 5-10: look 3's shape carrying a painted pattern."""
    im = Image.new("RGBA", (w + 4, h + 4))
    P = lambda pts: [(2 + round(x * (w - 1)), 2 + round(y * (h - 1))) for x, y in pts]
    outline = {1: [(.08, 0), (.92, 0), (1, .07), (1, .93), (.9, 1), (.1, 1), (0, .93), (0, .07)],
               2: [(.22, 0), (.78, 0), (1, .1), (1, .94), (.92, 1), (.08, 1), (0, .94), (0, .1)],
               3: [(0, 0), (.3, 0), (.38, .08), (.62, .08), (.7, 0), (1, 0), (1, .68), (.5, 1), (0, .68)],
               4: [(.06, 0), (.94, 0), (1, .06), (.95, .72), (.72, 1), (.28, 1), (.05, .72), (0, .06)]}.get(
        n, [(0, 0), (.3, 0), (.38, .08), (.62, .08), (.7, 0), (1, 0), (1, .68), (.5, 1), (0, .68)])
    mask = Image.new("L", im.size)
    ImageDraw.Draw(mask).polygon(P(outline), fill=255)

    def layer(paint):
        """Draws something and keeps only what falls on the shield."""
        over = Image.new("RGBA", im.size)
        paint(ImageDraw.Draw(over))
        over.putalpha(ImageChops.multiply(over.getchannel("A"), mask))
        im.alpha_composite(over)

    def poly(pts, col):
        layer(lambda d: d.polygon(P(pts), fill=col))

    def box(x0, y0, x1, y1, col):
        poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col)

    def bands(lit, mid, dark):                  # a curved face: lit left third, shaded right edge, hard steps
        box(0, 0, 1, 1, mid); box(0, 0, .3, 1, lit); box(.74, 0, 1, 1, dark)

    def window(x0, y0, x1, y1, glass, glare):
        box(x0 - .05, y0 - .025, x1 + .05, y1 + .025, INK)
        box(x0, y0, x1, y1, glass)
        poly([(x0 + .06, y1), (x0 + .24, y0), (x0 + .38, y0), (x0 + .2, y1)], glare)
        poly([(x0 + .34, y1), (x0 + .52, y0), (x0 + .57, y0), (x0 + .39, y1)], glare)

    def rivets(spots, col):
        for x, y in spots:
            (px, py), = P([(x, y)])
            s = 1 if w < 40 else 2
            layer(lambda d: (d.rectangle([px - s, py - s, px + s, py + s], fill=INK), d.point((px - 1, py - 1), fill=col)))

    if n == 1:      # black tactical: viewport, white band, ribbed lower half
        bands((82, 88, 108, 255), (50, 54, 70, 255), (30, 32, 46, 255))
        window(.18, .1, .82, .3, (110, 190, 226, 255), WHITE)
        box(0, .4, 1, .52, (232, 234, 240, 255)); box(.74, .4, 1, .52, (160, 166, 190, 255))
        for y in (.62, .72, .82):
            box(.16, y, .84, y + .035, INK); box(.16, y + .035, .84, y + .06, (112, 120, 142, 255))
        rivets([(.1, .07), (.9, .07), (.1, .93), (.9, .93)], (190, 196, 214, 255))
    elif n == 2:    # clear polycarbonate in a dark frame
        box(0, 0, 1, 1, (150, 205, 235, 130)); box(.74, 0, 1, 1, (90, 140, 190, 150))
        poly([(.05, .62), (.62, .04), (.8, .04), (.05, .82)], (240, 250, 255, 170))
        poly([(.3, .9), (.95, .24), (.95, .34), (.4, .9)], (240, 250, 255, 150))
        box(.12, .44, .88, .55, (40, 44, 60, 255)); box(.12, .44, .88, .47, (86, 94, 118, 255))
        layer(lambda d: d.line(P(outline + outline[:1]), fill=(44, 48, 66, 255), width=3 if w < 40 else 5))
        rivets([(.2, .495), (.8, .495)], WHITE)
    elif n == 3:    # angular tactical: gun notch, cyan power strip, chevrons
        bands((74, 80, 104, 255), (44, 48, 66, 255), (26, 28, 42, 255))
        poly([(.43, .14), (.57, .14), (.57, .84), (.5, .9), (.43, .84)], INK)
        box(.46, .17, .54, .82, (60, 232, 255, 255)); box(.46, .17, .5, .82, (210, 252, 255, 255))
        for y in (.5, .62):
            poly([(.08, y), (.4, y + .1), (.4, y + .15), (.08, y + .05)], (232, 234, 240, 255))
            poly([(.92, y), (.6, y + .1), (.6, y + .15), (.92, y + .05)], (150, 156, 180, 255))
        window(.12, .17, .34, .29, (110, 190, 226, 255), WHITE)
        window(.66, .17, .88, .29, (70, 140, 186, 255), (190, 230, 250, 255))
        layer(lambda d: d.line(P(outline + outline[:1]), fill=(120, 130, 160, 255), width=2 if w < 40 else 3))
    elif n == 4:    # navy squad shield: rubber rim, viewport, red-and-white slash
        bands((86, 118, 178, 255), (52, 78, 134, 255), (32, 48, 92, 255))
        window(.18, .09, .82, .27, (160, 216, 240, 255), WHITE)
        poly([(0, .66), (1, .34), (1, .5), (0, .82)], WHITE)
        poly([(0, .84), (1, .52), (1, .6), (0, .92)], (238, 40, 66, 255))
        layer(lambda d: d.line(P(outline + outline[:1]), fill=(30, 30, 42, 255), width=3 if w < 40 else 5))
        rivets([(.12, .36), (.88, .36), (.5, .93)], (200, 210, 235, 255))
    else:
        navy = ((86, 118, 178, 255), (52, 78, 134, 255), (32, 48, 92, 255))
        black = ((82, 88, 108, 255), (46, 50, 68, 255), (28, 30, 44, 255))
        red, cyan, gold, pink = (238, 40, 66, 255), (60, 232, 255, 255), (255, 206, 60, 255), (255, 62, 170, 255)
        bands(*(black if n in (6, 8, 9) else navy))
        if n == 5:      # look 4's slash
            poly([(0, .64), (1, .32), (1, .48), (0, .8)], WHITE)
            poly([(0, .82), (1, .5), (1, .58), (0, .9)], red)
        elif n == 6:    # the slash in her magenta on black
            poly([(0, .66), (1, .3), (1, .5), (0, .86)], pink)
            poly([(0, .58), (1, .22), (1, .27), (0, .63)], WHITE)
            poly([(0, .89), (1, .53), (1, .58), (0, .94)], WHITE)
        elif n == 7:    # stacked chevrons
            for y, col in ((.4, WHITE), (.55, red), (.7, WHITE)):
                poly([(0, y), (.5, y + .17), (1, y), (1, y + .09), (.5, y + .26), (0, y + .09)], col)
        elif n == 8:    # hazard stripes across the foot
            box(0, .5, 1, .72, gold)
            for k in range(-1, 5):
                x = k * .26
                poly([(x, .72), (x + .16, .5), (x + .29, .5), (x + .13, .72)], INK)
            box(0, .47, 1, .5, WHITE); box(0, .72, 1, .75, WHITE)
        elif n == 9:    # fox mask emblem
            poly([(.16, .4), (.36, .52), (.64, .52), (.84, .4), (.82, .66), (.5, .86), (.18, .66)], red)
            poly([(.22, .48), (.33, .54), (.24, .6)], WHITE); poly([(.78, .48), (.67, .54), (.76, .6)], WHITE)
            poly([(.24, .66), (.5, .86), (.76, .66), (.6, .68), (.5, .74), (.4, .68)], WHITE)
            poly([(.3, .6), (.45, .64), (.34, .66)], INK); poly([(.7, .6), (.55, .64), (.66, .66)], INK)
        else:           # split field with a lightning bolt
            poly([(.5, .36), (1, .36), (1, 1), (.5, 1)], (200, 34, 60, 255))
            bolt = [(.66, .38), (.22, .66), (.46, .66), (.3, .92), (.8, .58), (.55, .58)]
            layer(lambda d: d.line(P(bolt + bolt[:1]), fill=INK, width=3))
            poly(bolt, gold)
        window(.12, .14, .42, .27, (150, 214, 242, 255), WHITE)
        window(.58, .14, .88, .27, (96, 164, 210, 255), (200, 236, 252, 255))
        layer(lambda d: d.line(P(outline + outline[:1]), fill=(128, 138, 170, 255), width=2 if w < 40 else 3))
    layer(lambda d: d.line(P([(.06, .12), (.06, .5)]), fill=WHITE, width=1 if w < 40 else 2))  # the anime glint on the lit edge
    return kit.rim(im)


if len(sys.argv) > 1:
    n = int(sys.argv[1])
    shield(n, 32, 52).save(os.path.join(ROOT, "assets", "weapons", "shield_c.png"))
    shield(n, 34, 49).save(os.path.join(ROOT, "assets", "weapons", "riot_shield_c.png"))
    print("installed", n)
else:
    ground = Image.open(os.path.join(ROOT, "assets", "stages", "meadow", "ground.png")).convert("RGBA")
    idle = Image.open(os.path.join(ROOT, "assets", "heroes", "vixen_voss_c_idle8.png")).convert("RGBA")
    cw, ch = idle.width // 4, idle.height // 8
    her = idle.crop((0, 0, cw, ch))
    CW, CH, Z = 140, 130, 4
    looks = range(5, 11)
    sheet = Image.new("RGB", (CW * Z * 3, CH * Z * 2))
    for i, n in enumerate(looks):
        cell = Image.new("RGBA", (CW, CH))
        for y in range(0, CH, ground.height):
            for x in range(0, CW, ground.width):
                cell.alpha_composite(ground.crop((0, 0, min(ground.width, CW - x), min(ground.height, CH - y))), (x, y))
        cell.alpha_composite(her, (8, 10))
        s = shield(n, 32, 52)
        cell.alpha_composite(s, (86, 10 + 107 - 27 - s.height // 2))
        big = cell.resize((CW * Z, CH * Z), Image.NEAREST)
        ImageDraw.Draw(big).text((16, 10), str(n), fill=WHITE, font=ImageFont.load_default(44))
        sheet.paste(big.convert("RGB"), ((i % 3) * CW * Z, (i // 3) * CH * Z))
    sheet.save(os.path.join(ROOT, "shots", "art_shields2.png"))

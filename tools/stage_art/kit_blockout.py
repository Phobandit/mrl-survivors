"""Rough shapes (front view, slightly from above) for the park kit, painted over by ComfyUI img2img.
python tools/stage_art/kit_blockout.py <out_dir> [name ...]"""
import os, sys, random
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "enemy_art", "vixen_workflow", "scripts"))
sys.dont_write_bytecode = True
import furry
from PIL import Image, ImageDraw

IN = r"E:/Comfy-Desktop/ComfyUI-Shared/input"
GREY = (118, 120, 128)
INK = (30, 28, 38)

def canvas():
    im = Image.new("RGB", (1024, 1024), GREY)
    return im, ImageDraw.Draw(im)

def box(d, xy, fill, w=6):
    d.rectangle(xy, fill=fill, outline=INK, width=w)

def restroom():
    im, d = canvas()
    d.polygon([(110, 250), (914, 250), (970, 420), (54, 420)], fill=(84, 96, 112), outline=INK)  # roof, seen from above
    for y in range(280, 420, 34):
        d.line([(90, y), (934, y)], fill=(62, 72, 90), width=6)
    box(d, [56, 420, 968, 458], (112, 124, 138))
    box(d, [96, 458, 928, 820], (178, 168, 150))
    for y in range(500, 800, 42):
        for x in range(110 + (y // 42 % 2) * 40, 900, 80):
            d.line([(x, y), (x, y + 30)], fill=(146, 136, 124), width=4)
        d.line([(100, y + 36), (924, y + 36)], fill=(146, 136, 124), width=4)
    for x, sign in ((200, (70, 110, 160)), (660, (160, 80, 90))):
        box(d, [x, 540, x + 164, 820], (78, 92, 104), 8)
        d.ellipse([x + 130, 680, x + 148, 698], fill=(200, 200, 190))
        box(d, [x + 52, 486, x + 112, 532], sign, 4)
    box(d, [440, 530, 584, 620], (62, 70, 90))  # high window
    d.line([(512, 530), (512, 620)], fill=INK, width=6)
    box(d, [96, 800, 928, 830], (108, 104, 104))
    return im

def vending():
    im, d = canvas()
    d.polygon([(340, 190), (684, 190), (708, 236), (316, 236)], fill=(120, 60, 66), outline=INK)
    box(d, [316, 236, 708, 860], (150, 58, 66), 9)
    box(d, [346, 270, 610, 620], (196, 226, 236), 8)
    for i, y in enumerate((300, 408, 516)):
        for j, x in enumerate((366, 428, 490, 552)):
            d.rounded_rectangle([x, y, x + 40, y + 80], 10, fill=[(200, 80, 70), (80, 130, 190), (220, 180, 80), (90, 160, 100)][(i + j) % 4], outline=INK, width=4)
        d.line([(350, y + 90), (606, y + 90)], fill=(90, 100, 116), width=8)
    box(d, [628, 300, 688, 520], (60, 60, 72))
    for y in range(320, 420, 30):
        d.ellipse([646, y, 670, y + 20], fill=(210, 210, 200))
    box(d, [360, 690, 600, 770], (40, 38, 48))
    box(d, [330, 850, 390, 880], INK); box(d, [634, 850, 694, 880], INK)
    return im

def fountain():
    im, d = canvas()
    box(d, [456, 480, 568, 820], (140, 144, 150))
    d.rectangle([466, 490, 496, 810], fill=(170, 174, 180))
    box(d, [410, 800, 614, 850], (112, 114, 122))
    d.ellipse([350, 390, 674, 500], fill=(186, 192, 198), outline=INK, width=8)
    d.ellipse([386, 408, 638, 474], fill=(98, 130, 156), outline=INK, width=5)
    d.pieslice([350, 420, 674, 540], 0, 180, fill=(132, 136, 144), outline=INK, width=6)
    d.line([(600, 420), (600, 350), (560, 350), (540, 380)], fill=(60, 64, 76), width=20)
    return im

def hotdog():
    im, d = canvas()
    d.line([(512, 190), (512, 540)], fill=(70, 70, 82), width=22)
    d.polygon([(190, 330), (512, 160), (834, 330), (770, 370), (512, 340), (254, 370)], fill=(176, 70, 62), outline=INK)
    for x in (300, 512, 724):
        d.polygon([(512, 165), (x - 60, 355), (x + 60, 355)], fill=(206, 190, 160))
    d.polygon([(280, 520), (760, 520), (790, 590), (250, 590)], fill=(176, 180, 188), outline=INK)
    box(d, [250, 590, 790, 780], (150, 60, 58), 9)
    box(d, [300, 625, 740, 745], (204, 180, 124))
    d.rounded_rectangle([380, 655, 660, 715], 30, fill=(170, 80, 56), outline=INK, width=6)
    d.line([(400, 685), (440, 668), (480, 700), (520, 668), (560, 700), (600, 668), (640, 690)], fill=(230, 190, 60), width=10)
    for x in (330, 690):
        d.ellipse([x - 68, 730, x + 68, 866], fill=(36, 34, 44), outline=INK, width=8)
        d.ellipse([x - 26, 772, x + 26, 824], fill=(150, 150, 160))
    d.line([(790, 620), (880, 580)], fill=(90, 90, 100), width=18)
    return im

def bin_():
    im, d = canvas()
    box(d, [386, 400, 638, 800], (62, 108, 84), 9)
    for x in range(416, 620, 40):
        d.line([(x, 420), (x, 785)], fill=(40, 76, 62), width=12)
    d.ellipse([366, 360, 658, 446], fill=(100, 140, 112), outline=INK, width=8)
    d.ellipse([420, 376, 604, 428], fill=(24, 30, 30))
    d.polygon([(470, 392), (510, 340), (548, 396)], fill=(214, 210, 196), outline=INK)
    return im

def table():
    im, d = canvas()
    d.polygon([(250, 420), (774, 420), (810, 540), (214, 540)], fill=(160, 120, 90), outline=INK)
    for y in (450, 480, 510):
        d.line([(236, y), (790, y)], fill=(104, 76, 66), width=7)
    box(d, [214, 540, 810, 576], (116, 84, 70))
    for y in (340, 660):
        d.polygon([(230, y), (794, y), (808, y + 46), (216, y + 46)], fill=(150, 112, 86), outline=INK)
        box(d, [216, y + 46, 808, y + 70], (108, 80, 68))
    for x, s in ((300, -1), (724, 1)):
        d.line([(x, 560), (x + s * 40, 790)], fill=(52, 50, 62), width=34)
        d.line([(x, 560), (x - s * 40, 760)], fill=(52, 50, 62), width=28)
    return im

def sign():
    im, d = canvas()
    for x in (300, 700):
        box(d, [x, 440, x + 30, 850], (60, 62, 74))
    d.polygon([(220, 300), (810, 300), (780, 250), (250, 250)], fill=(70, 100, 84), outline=INK)
    box(d, [220, 300, 810, 660], (112, 82, 68), 10)
    box(d, [256, 336, 774, 624], (206, 204, 180))
    d.line([(290, 560), (420, 470), (520, 520), (640, 400), (740, 440)], fill=(160, 140, 110), width=18)
    d.ellipse([330, 370, 470, 450], fill=(100, 150, 180)); d.ellipse([560, 510, 700, 590], fill=(110, 150, 100))
    d.ellipse([500, 440, 530, 470], fill=(190, 70, 60))
    return im

def bicycle():
    im, d = canvas()
    for cx in (300, 724):
        d.ellipse([cx - 160, 480, cx + 160, 800], outline=(34, 32, 42), width=34)
        d.ellipse([cx - 22, 618, cx + 22, 662], fill=(150, 150, 160))
        for dx, dy in ((0, 140), (120, 70), (120, -70)):
            d.line([(cx - dx, 640 - dy), (cx + dx, 640 + dy)], fill=(140, 140, 152), width=5)
    red = (170, 64, 70)
    d.line([(300, 640), (430, 460), (640, 460), (500, 660), (300, 640)], fill=red, width=26, joint="curve")
    d.line([(430, 460), (500, 660)], fill=red, width=26)
    d.line([(724, 640), (640, 460), (620, 380), (680, 366)], fill=red, width=24, joint="curve")
    d.line([(430, 460), (414, 400)], fill=(60, 60, 70), width=20)
    d.rounded_rectangle([364, 376, 470, 408], 12, fill=(50, 36, 36))
    return im

def swing():
    im, d = canvas()
    bar = (150, 72, 66)
    for x in (170, 854):
        d.line([(x, 290), (x - 80, 850)], fill=bar, width=36)
        d.line([(x, 290), (x + 80, 850)], fill=bar, width=36)
    d.line([(150, 296), (874, 296)], fill=bar, width=44)
    for x, y in ((330, 700), (620, 640)):
        for dx in (0, 110):
            d.line([(x + dx, 310), (x + dx, y)], fill=(160, 164, 176), width=12)
        box(d, [x - 14, y, x + 124, y + 38], (70, 90, 130))
    return im

WHAT = {
    "restroom": (restroom, "small public park restroom building, tiled walls, two closed doors, sloped tin roof, weathered, grime", 0.52),
    "vending": (vending, "japanese drink vending machine, rows of bottles and cans behind lit glass, coin slot, pickup tray, scuffed paint", 0.55),
    "fountain": (fountain, "public park drinking fountain, stone pedestal, shallow metal basin, curved spout", 0.55),
    "hotdog": (hotdog, "abandoned hot dog cart with tattered striped umbrella, steel counter, spoked wheels, torn and dirty, rust", 0.55),
    "bin": (bin_, "public park trash can, slatted green metal, crumpled paper inside", 0.55),
    "table": (table, "wooden park picnic table with two bench seats, wood grain, iron legs", 0.5),
    "sign": (sign, "park information map board, wooden frame, small roof, faded map, torn posters", 0.55),
    "bicycle": (bicycle, "old red city bicycle, thin spoked wheels, saddle, handlebars", 0.45),
    "swing": (swing, "playground swing set, red metal frame, two hanging seats on chains, peeling paint", 0.5),
}
furry.NEG = ("worst quality, low quality, blurry, signature, text, letters, watermark, 1girl, human, person, character, animal, face, eyes, scenery, ground, "
             "floor, 3d, photo, cast shadow, gradient background, neon, isometric, rotated, diagonal, side view, robot, orb, crystal, stone base block")
BASE = ("no humans, anime pixel art, game asset, object focus, one object centered, straight front view slightly from above, soft light from upper left, "
        "clean dark outline, crisp shading, simple flat grey background, ")

if __name__ == "__main__":
    out = sys.argv[1]
    for name in sys.argv[2:] or WHAT:
        make, prompt, denoise = WHAT[name]
        src = "mrl_kit_%s.png" % name
        make().save(os.path.join(IN, src)); make().save(os.path.join(out, name + "_src.png"))
        for j, im in enumerate(furry.run(BASE + prompt, 1200 + list(WHAT).index(name), src=src, denoise=denoise, n=3, lora=0.75, steps=30, cfg=5.0)):
            im.save(os.path.join(out, "%s_%d.png" % (name, j)))
        print(name, flush=True)
    names = list(WHAT)
    sheet = Image.new("RGB", (6 * 300, 5 * 300), GREY); d = ImageDraw.Draw(sheet)
    for i, name in enumerate(names):
        for j in range(3):
            f = os.path.join(out, "%s_%d.png" % (name, j))
            if os.path.exists(f):
                t = Image.open(f); t.thumbnail((300, 300))
                x, y = ((i % 2) * 3 + j) * 300, (i // 2) * 300
                sheet.paste(t, (x, y)); d.text((x + 4, y + 4), "%s %d" % (name, j), fill=(255, 255, 0))
    sheet.save(os.path.join(out, "kit_raw.png"))

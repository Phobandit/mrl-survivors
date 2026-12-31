"""Second park kit batch (fixes and new objects): python tools/stage_art/kit_blockout2.py <out_dir> [name ...]"""
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit_blockout import *

def table():  # long axis running away from the viewer: top in the middle, a bench down each side
    im, d = canvas()
    for x0, x1 in ((196, 316), (708, 828)):
        d.polygon([(x0 + 16, 340), (x1 - 4, 340), (x1, 720), (x0, 720)], fill=(150, 112, 86), outline=INK)
        box(d, [x0, 720, x1, 752], (104, 76, 66))
        d.line([(x0 + 60, 346), (x0 + 60, 716)], fill=(112, 82, 68), width=8)
        box(d, [x0 + 44, 752, x0 + 76, 820], (52, 50, 62))
    d.polygon([(392, 250), (632, 250), (660, 690), (364, 690)], fill=(170, 130, 96), outline=INK)
    for x in (445, 512, 579):
        d.line([(x, 256), (x + (x - 512) * 0.12, 684)], fill=(112, 82, 68), width=8)
    box(d, [364, 690, 660, 730], (116, 84, 70))
    for x in (392, 612):
        box(d, [x, 730, x + 30, 850], (52, 50, 62))
    d.line([(280, 790), (744, 790)], fill=(52, 50, 62), width=24)
    return im

def wreck():
    im, d = canvas()
    d.polygon([(200, 560), (700, 470), (760, 690), (262, 790)], fill=(150, 60, 58), outline=INK)
    d.polygon([(180, 500), (690, 408), (700, 470), (200, 560)], fill=(176, 180, 188), outline=INK)
    d.polygon([(290, 590), (640, 526), (668, 650), (320, 718)], fill=(204, 180, 124), outline=INK)
    d.line([(370, 660), (590, 618)], fill=(170, 80, 56), width=54)
    d.ellipse([270, 700, 420, 850], fill=(36, 34, 44), outline=INK, width=8); d.ellipse([322, 752, 368, 798], fill=(150, 150, 160))
    d.ellipse([730, 750, 930, 860], fill=(36, 34, 44), outline=INK, width=8); d.ellipse([806, 788, 854, 822], fill=(150, 150, 160))
    d.line([(690, 660), (780, 700)], fill=(90, 90, 100), width=22)
    d.line([(560, 440), (760, 210)], fill=(70, 70, 82), width=22)
    d.polygon([(560, 250), (760, 160), (930, 330), (850, 320), (880, 420), (760, 300), (700, 330), (700, 250)], fill=(176, 70, 62), outline=INK)
    d.polygon([(750, 180), (800, 300), (850, 260)], fill=(206, 190, 160))
    return im

def slide():
    im, d = canvas()
    red, steel = (170, 72, 66), (180, 186, 198)
    for x in (250, 420):
        d.line([(x, 330), (x, 840)], fill=red, width=30)
    for y in range(440, 830, 76):
        d.line([(250, y), (420, y)], fill=(110, 116, 130), width=20)
    box(d, [230, 300, 450, 370], (80, 110, 150))
    for x in (235, 445):
        d.line([(x, 300), (x, 200)], fill=red, width=22)
    d.arc([235, 150, 445, 260], 180, 360, fill=red, width=22)
    d.polygon([(450, 320), (540, 330), (850, 780), (920, 790), (920, 840), (780, 840), (450, 380)], fill=steel, outline=INK)
    d.line([(465, 330), (820, 800)], fill=(220, 226, 236), width=22)
    d.line([(540, 332), (855, 776)], fill=(120, 126, 140), width=14)
    d.line([(640, 560), (640, 840)], fill=(100, 104, 116), width=26)
    return im

def sandbox():
    im, d = canvas()
    d.polygon([(230, 380), (794, 380), (860, 720), (164, 720)], fill=(140, 100, 76), outline=INK)
    d.polygon([(270, 420), (754, 420), (804, 670), (220, 670)], fill=(206, 180, 126), outline=INK)
    box(d, [164, 720, 860, 770], (104, 74, 62))
    d.polygon([(330, 560), (390, 500), (450, 560)], fill=(190, 162, 112), outline=INK)
    d.polygon([(600, 540), (680, 540), (664, 620), (616, 620)], fill=(190, 70, 64), outline=INK)
    d.arc([600, 500, 680, 580], 180, 360, fill=(60, 60, 70), width=12)
    d.line([(480, 610), (560, 560)], fill=(70, 110, 170), width=20)
    return im

def seesaw():
    im, d = canvas()
    d.polygon([(470, 700), (554, 700), (600, 800), (424, 800)], fill=(76, 80, 96), outline=INK)
    d.polygon([(130, 760), (880, 560), (894, 608), (144, 808)], fill=(70, 120, 100), outline=INK)
    for x, y in ((180, 740), (826, 568)):
        box(d, [x - 40, y - 24, x + 60, y + 14], (170, 72, 66))
        d.line([(x + 80, y - 20), (x + 80, y - 120)], fill=(60, 62, 76), width=20); d.line([(x + 40, y - 120), (x + 120, y - 120)], fill=(60, 62, 76), width=20)
    return im

def centre_fountain():
    im, d = canvas()
    stone, lit, water = (140, 144, 156), (184, 190, 200), (80, 124, 160)
    d.ellipse([110, 520, 914, 860], fill=stone, outline=INK, width=9)
    d.ellipse([110, 490, 914, 800], fill=lit, outline=INK, width=9)
    d.ellipse([170, 520, 854, 764], fill=water, outline=INK, width=7)
    box(d, [462, 360, 562, 640], stone)
    d.ellipse([330, 330, 694, 450], fill=lit, outline=INK, width=8); d.ellipse([370, 345, 654, 420], fill=water)
    box(d, [486, 230, 538, 370], stone)
    d.ellipse([424, 200, 600, 260], fill=lit, outline=INK, width=8)
    for x in (340, 684):
        d.arc([x - 90, 390, x + 90, 620], 180, 360, fill=(190, 225, 240), width=12)
    return im

def statue():
    im, d = canvas()
    box(d, [360, 600, 664, 840], (136, 140, 150), 8)
    box(d, [330, 560, 694, 610], (176, 180, 190), 8)
    box(d, [330, 830, 694, 872], (110, 114, 126), 8)
    box(d, [440, 670, 584, 750], (120, 104, 70))
    g, gl = (84, 128, 112), (130, 176, 154)
    d.ellipse([456, 170, 570, 290], fill=g, outline=INK, width=7)
    d.polygon([(470, 200), (440, 110), (505, 180)], fill=g, outline=INK); d.polygon([(556, 200), (590, 110), (520, 180)], fill=g, outline=INK)
    d.polygon([(450, 290), (574, 290), (630, 560), (394, 560)], fill=g, outline=INK)
    d.line([(470, 310), (430, 560)], fill=gl, width=18)
    d.line([(560, 320), (660, 210)], fill=g, width=34)
    return im

def gazebo():
    im, d = canvas()
    d.polygon([(512, 120), (900, 400), (124, 400)], fill=(110, 70, 76), outline=INK)
    for x in (260, 384, 512, 640, 764):
        d.line([(512, 130), (x, 398)], fill=(84, 52, 62), width=10)
    box(d, [480, 80, 544, 140], (180, 160, 110))
    box(d, [130, 400, 894, 446], (196, 190, 176))
    for x in (160, 330, 664, 834):
        box(d, [x, 446, x + 36, 790], (206, 200, 188))
    for x0, x1 in ((196, 330), (700, 834)):
        box(d, [x0, 680, x1, 702], (206, 200, 188), 4)
        for x in range(x0 + 14, x1 - 10, 34):
            box(d, [x, 702, x + 14, 782], (184, 178, 166), 3)
    d.polygon([(130, 782), (894, 782), (940, 860), (84, 860)], fill=(150, 112, 86), outline=INK)
    return im

def phonebooth():
    im, d = canvas()
    box(d, [360, 190, 664, 250], (150, 52, 56), 8)
    box(d, [340, 250, 684, 860], (170, 60, 62), 9)
    box(d, [380, 320, 644, 780], (150, 180, 196), 7)
    for y in (420, 520, 620, 700):
        d.line([(380, y), (644, y)], fill=(150, 52, 56), width=14)
    d.line([(512, 320), (512, 780)], fill=(150, 52, 56), width=14)
    box(d, [400, 264, 624, 306], (224, 214, 190), 4)
    box(d, [330, 850, 694, 884], (80, 78, 90))
    return im

def icecream():
    im, d = canvas()
    box(d, [240, 520, 760, 780], (120, 170, 186), 9)
    d.polygon([(250, 470), (750, 470), (760, 520), (240, 520)], fill=(216, 220, 226), outline=INK)
    for x in (330, 500):
        box(d, [x, 480, x + 120, 510], (90, 110, 130), 4)
    box(d, [290, 570, 710, 720], (230, 214, 190))
    d.polygon([(460, 690), (500, 620), (540, 690)], fill=(190, 140, 90), outline=INK); d.ellipse([465, 585, 535, 640], fill=(230, 140, 160), outline=INK, width=5)
    for x in (320, 680):
        d.ellipse([x - 66, 726, x + 66, 858], fill=(36, 34, 44), outline=INK, width=8); d.ellipse([x - 24, 768, x + 24, 816], fill=(150, 150, 160))
    d.line([(760, 560), (870, 500)], fill=(90, 90, 100), width=18)
    d.line([(512, 470), (512, 220)], fill=(70, 70, 82), width=18)
    d.pieslice([300, 180, 724, 420], 180, 360, fill=(206, 130, 150), outline=INK, width=7)
    return im

def dumpster():
    im, d = canvas()
    d.polygon([(190, 420), (834, 420), (870, 500), (154, 500)], fill=(56, 80, 96), outline=INK)
    d.line([(512, 424), (512, 496)], fill=INK, width=10)
    box(d, [170, 500, 854, 800], (68, 104, 112), 9)
    for x in (290, 512, 734):
        d.line([(x, 520), (x, 780)], fill=(48, 76, 86), width=20)
    for x in (230, 794):
        d.ellipse([x - 40, 780, x + 40, 860], fill=(34, 32, 42))
    d.ellipse([620, 370, 730, 450], fill=(40, 38, 50), outline=INK, width=6)
    return im

def fence():
    im, d = canvas()
    for x in range(140, 900, 76):
        d.line([(x, 430), (x, 740)], fill=(44, 42, 56), width=22)
        d.polygon([(x - 20, 436), (x, 380), (x + 20, 436)], fill=(44, 42, 56), outline=INK)
    for y in (490, 690):
        d.line([(120, y), (904, y)], fill=(58, 56, 72), width=30)
    for x in (110, 900):
        box(d, [x - 26, 390, x + 26, 780], (70, 70, 86))
    return im

def flowerbed():
    im, d = canvas()
    r = random.Random(3)
    d.ellipse([150, 470, 874, 800], fill=(134, 138, 150), outline=INK, width=9)
    d.ellipse([200, 490, 824, 750], fill=(62, 46, 44), outline=INK, width=7)
    for _ in range(150):
        x, y = r.gauss(512, 140), r.gauss(600, 55)
        if ((x - 512) / 300) ** 2 + ((y - 615) / 120) ** 2 < 1:
            d.ellipse([x - 22, y - 16, x + 22, y + 20], fill=(58, 100, 72))
            d.ellipse([x - 15, y - 34, x + 15, y - 6], fill=r.choice([(200, 90, 110), (224, 208, 214), (150, 110, 196), (222, 176, 80)]), outline=INK, width=3)
    return im

def stump():
    im, d = canvas()
    d.polygon([(380, 520), (644, 520), (660, 720), (760, 790), (640, 780), (560, 810), (470, 780), (330, 800), (370, 710)], fill=(96, 68, 58), outline=INK)
    for x in range(400, 640, 44):
        d.line([(x, 560), (x + 8, 740)], fill=(64, 44, 44), width=12)
    d.ellipse([380, 460, 644, 580], fill=(186, 150, 108), outline=INK, width=9)
    for r in (100, 68, 36):
        d.ellipse([512 - r, 520 - r * 0.45, 512 + r, 520 + r * 0.45], outline=(134, 102, 76), width=8)
    return im

def rocks():
    im, d = canvas()
    for pts, c, hi in (([(250, 760), (300, 540), (450, 470), (590, 570), (620, 770)], (112, 114, 128), (156, 160, 174)),
                       ([(560, 790), (600, 640), (720, 600), (820, 690), (800, 800)], (96, 98, 114), (140, 144, 160)),
                       ([(190, 810), (220, 720), (320, 700), (370, 800)], (104, 106, 120), (150, 154, 168))):
        d.polygon(pts, fill=c, outline=INK)
        d.polygon([pts[1], pts[2], ((pts[0][0] + pts[3][0]) // 2, (pts[2][1] + pts[0][1]) // 2)], fill=hi)
    return im

WHAT2 = {
    "table": (table, "wooden park picnic table seen lengthwise, plank tabletop with a long bench on each side, wood grain", 0.5),
    "wreck": (wreck, "wrecked abandoned hot dog cart tipped over, missing wheel lying on the ground, broken torn umbrella, rust, dents, grime", 0.55),
    "slide": (slide, "playground slide, ladder with steps, shiny steel chute, red frame, peeling paint", 0.5),
    "sandbox": (sandbox, "playground sandbox with wooden frame, sand, toy bucket and shovel, sand mound", 0.55),
    "seesaw": (seesaw, "playground seesaw, painted plank on a metal pivot, handles, worn paint", 0.5),
    "bigfountain": (centre_fountain, "large round stone park fountain with two tiers, water, carved stone rim, mossy", 0.55),
    "statue": (statue, "weathered bronze statue of a hooded fox-eared guardian on a stone plinth with a plaque, green patina", 0.6),
    "gazebo": (gazebo, "small wooden park gazebo pavilion, pointed shingle roof, white posts and railing", 0.52),
    "phonebooth": (phonebooth, "old red telephone booth, glass panes, one pane cracked, rust", 0.52),
    "icecream": (icecream, "abandoned ice cream cart with a small umbrella, faded pastel paint, grime", 0.55),
    "dumpster": (dumpster, "green steel dumpster with lids, trash bag, dents, rust", 0.55),
    "fence": (fence, "black wrought iron park fence section with spear tips and two posts", 0.45),
    "flowerbed": (flowerbed, "round stone raised flower bed full of flowers", 0.55),
    "stump": (stump, "old tree stump with rings, bark, roots, moss", 0.55),
    "rocks": (rocks, "cluster of mossy garden boulders", 0.55),
}

if __name__ == "__main__":
    out = sys.argv[1]
    names = sys.argv[2:] or list(WHAT2)
    for name in names:
        make, prompt, denoise = WHAT2[name]
        src = "mrl_kit2_%s.png" % name
        make().save(os.path.join(IN, src)); make().save(os.path.join(out, name + "_src.png"))
        for j, im in enumerate(furry.run(BASE + prompt, 2200 + list(WHAT2).index(name), src=src, denoise=denoise, n=3, lora=0.75, steps=30, cfg=5.0)):
            im.save(os.path.join(out, "%s_%d.png" % (name, j)))
        print(name, flush=True)
    keys = list(WHAT2)
    sheet = Image.new("RGB", (6 * 260, ((len(keys) + 1) // 2) * 260), GREY); d = ImageDraw.Draw(sheet)
    for i, name in enumerate(keys):
        for j in range(3):
            f = os.path.join(out, "%s_%d.png" % (name, j))
            if os.path.exists(f):
                t = Image.open(f); t.thumbnail((260, 260))
                x, y = ((i % 2) * 3 + j) * 260, (i // 2) * 260
                sheet.paste(t, (x, y)); d.text((x + 4, y + 4), "%s %d" % (name, j), fill=(255, 255, 0))
    sheet.save(os.path.join(out, "kit2_raw.png"))

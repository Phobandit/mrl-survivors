"""Painted concepts for the park's breakables, the park way (blockout, img2img, detail repaint).
python tools/stage_art/props_paint.py <out_dir> [name ...]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.dont_write_bytecode = True
from kit_blockout import furry, IN, BASE, INK, canvas, box
from kit_detail import textured

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)

def basket():
    im, d = canvas()
    wick, dark = (176, 126, 72), (120, 82, 50)
    d.arc([330, 250, 694, 690], 180, 360, fill=dark, width=46)
    d.polygon([(250, 500), (774, 500), (720, 780), (304, 780)], fill=wick, outline=INK)
    for y in range(550, 780, 55):
        d.line([(270, y), (754, y)], fill=dark, width=14)
    for x in range(320, 740, 70):
        d.line([(x, 505), (x - 8, 775)], fill=dark, width=8)
    d.polygon([(230, 430), (794, 430), (774, 510), (250, 510)], fill=(196, 150, 92), outline=INK)
    d.polygon([(560, 500), (690, 500), (660, 640), (590, 610)], fill=(196, 62, 62), outline=INK)  # cloth
    return im

def cooler():
    im, d = canvas()
    box(d, [250, 470, 774, 760], (64, 116, 172), 9)
    d.polygon([(230, 400), (794, 400), (774, 480), (250, 480)], fill=(226, 228, 232), outline=INK)
    box(d, [300, 330, 724, 400], (190, 196, 206), 8)
    box(d, [470, 455, 554, 540], (226, 228, 232), 6)
    return im

def newsbox():
    im, d = canvas()
    box(d, [360, 260, 664, 660], (176, 58, 54), 9)
    d.polygon([(360, 260), (400, 200), (624, 200), (664, 260)], fill=(206, 84, 76), outline=INK)
    box(d, [400, 310, 624, 500], (170, 200, 214), 8)
    box(d, [430, 360, 594, 480], (232, 230, 218), 5)
    box(d, [470, 560, 554, 590], (40, 36, 46), 4)
    box(d, [480, 660, 544, 800], (70, 66, 80), 8)
    box(d, [400, 800, 624, 840], (70, 66, 80), 8)
    return im

def gumball():
    im, d = canvas()
    d.ellipse([330, 180, 694, 540], fill=(176, 212, 226), outline=INK, width=9)
    for i, (x, y) in enumerate([(420, 440), (490, 470), (560, 440), (610, 390), (450, 380), (520, 400), (400, 390), (540, 340), (470, 320)]):
        d.ellipse([x - 34, y - 34, x + 34, y + 34], fill=[(214, 70, 80), (240, 196, 70), (80, 170, 110), (90, 130, 220)][i % 4], outline=INK, width=4)
    box(d, [440, 150, 584, 200], (180, 48, 56), 7)
    box(d, [380, 520, 644, 660], (184, 50, 58), 9)
    box(d, [480, 560, 544, 610], (200, 200, 208), 5)
    box(d, [478, 660, 546, 800], (150, 150, 162), 8)
    d.ellipse([380, 770, 644, 850], fill=(184, 50, 58), outline=INK, width=9)
    return im

def claw():
    im, d = canvas()
    box(d, [290, 150, 734, 250], (190, 70, 150), 9)
    box(d, [300, 250, 724, 620], (160, 206, 226), 9)
    d.line([(512, 250), (512, 370)], fill=INK, width=10)
    for dx in (-60, 0, 60):
        d.line([(512, 370), (512 + dx, 440)], fill=(120, 124, 140), width=14)
    for i, x in enumerate(range(340, 700, 72)):
        d.ellipse([x, 520, x + 84, 610], fill=[(240, 150, 170), (250, 214, 120), (150, 200, 250), (180, 230, 160)][i % 4], outline=INK, width=5)
    box(d, [290, 620, 734, 860], (190, 70, 150), 9)
    box(d, [340, 660, 480, 720], (60, 50, 74), 6)
    d.ellipse([560, 650, 610, 700], fill=(240, 196, 70), outline=INK, width=5)
    box(d, [540, 740, 690, 820], (40, 34, 50), 6)
    return im

def atm():
    im, d = canvas()
    box(d, [330, 210, 694, 840], (80, 100, 130), 10)
    d.polygon([(310, 210), (360, 150), (664, 150), (714, 210)], fill=(104, 128, 160), outline=INK)
    box(d, [380, 270, 644, 440], (90, 220, 210), 9)
    box(d, [380, 490, 540, 640], (190, 194, 204), 6)
    for y in range(505, 630, 44):
        for x in range(395, 530, 48):
            box(d, [x, y, x + 32, y + 28], (70, 74, 90), 3)
    box(d, [570, 500, 650, 530], (30, 28, 40), 4)
    box(d, [390, 690, 634, 740], (40, 36, 50), 5)
    return im

def planter():
    im, d = canvas()
    d.polygon([(330, 500), (694, 500), (640, 790), (384, 790)], fill=(176, 100, 62), outline=INK)
    box(d, [300, 450, 724, 520], (196, 118, 74), 9)
    for i, (x, y) in enumerate([(380, 400), (450, 340), (520, 390), (590, 330), (650, 410), (500, 300)]):
        d.line([(x, y), (512, 470)], fill=(60, 110, 70), width=18)
        d.ellipse([x - 46, y - 46, x + 46, y + 46], fill=[(214, 80, 110), (236, 196, 80), (160, 120, 200)][i % 3], outline=INK, width=6)
    return im

def backpack():
    im, d = canvas()
    d.arc([430, 250, 594, 400], 180, 360, fill=(40, 50, 60), width=30)
    d.rounded_rectangle([310, 320, 714, 800], 130, fill=(60, 128, 118), outline=INK, width=10)
    d.rounded_rectangle([370, 560, 654, 760], 50, fill=(48, 104, 98), outline=INK, width=8)
    d.line([(380, 500), (644, 500)], fill=INK, width=10)
    for x in (290, 700):
        d.rounded_rectangle([x, 500, x + 40, 740], 20, fill=(48, 104, 98), outline=INK, width=7)
    return im

def birdhouse():
    im, d = canvas()
    box(d, [486, 560, 538, 850], (112, 80, 56), 7)
    box(d, [370, 340, 654, 580], (168, 124, 82), 9)
    d.polygon([(330, 360), (512, 200), (694, 360)], fill=(150, 62, 58), outline=INK)
    d.ellipse([460, 410, 564, 514], fill=(36, 26, 34), outline=INK, width=8)
    box(d, [492, 530, 532, 550], (90, 62, 46), 5)
    return im

def well():
    im, d = canvas()
    for x in (300, 690):
        box(d, [x, 280, x + 36, 640], (112, 80, 56), 7)
    d.polygon([(240, 300), (512, 150), (784, 300)], fill=(150, 62, 58), outline=INK)
    d.ellipse([270, 540, 754, 660], fill=(60, 90, 130), outline=INK, width=9)
    d.polygon([(270, 600), (754, 600), (720, 830), (304, 830)], fill=(128, 126, 140), outline=INK)
    for y in range(660, 830, 56):
        d.line([(290, y), (734, y)], fill=(92, 90, 108), width=9)
    return im

def duffel():
    im, d = canvas()
    d.arc([380, 360, 644, 600], 180, 360, fill=(40, 40, 50), width=30)
    d.rounded_rectangle([220, 500, 804, 760], 110, fill=(70, 76, 100), outline=INK, width=10)
    d.polygon([(380, 505), (644, 505), (600, 560), (420, 560)], fill=(36, 32, 44), outline=INK)
    for x in (420, 480, 540):
        box(d, [x, 440, x + 60, 530], (110, 170, 110), 6)
    for x, y in ((470, 520), (560, 515), (610, 530)):
        d.ellipse([x - 24, y - 24, x + 24, y + 24], fill=(236, 190, 70), outline=INK, width=5)
    return im

def cart():
    im, d = canvas()
    d.polygon([(240, 330), (512, 180), (784, 330)], fill=(196, 70, 76), outline=INK)
    d.line([(512, 330), (512, 500)], fill=(150, 150, 160), width=22)
    box(d, [270, 490, 754, 730], (226, 214, 190), 9)
    for x in range(300, 720, 110):
        box(d, [x, 500, x + 55, 720], (86, 140, 160), 4)
    for x in (340, 680):
        d.ellipse([x - 72, 690, x + 72, 834], fill=(44, 40, 52), outline=INK, width=9)
        d.ellipse([x - 24, 738, x + 24, 786], fill=(180, 184, 196))
    return im

ITEMS = {
    "basket": (basket, "a wicker picnic basket with a handle and a red checkered cloth, park picnic object"),
    "cooler": (cooler, "a blue plastic picnic cooler box with a white lid and handle, park picnic object"),
    "newsbox": (newsbox, "a red coin-operated newspaper vending box on a short post, street furniture, inanimate object"),
    "gumball": (gumball, "a red coin-operated gumball machine with a glass globe full of colorful gumballs, inanimate object"),
    "claw": (claw, "a small outdoor claw crane arcade machine with plush prizes behind glass, pink cabinet, inanimate object"),
    "atm": (atm, "an outdoor cash machine kiosk, ATM with glowing teal screen and keypad, inanimate object"),
    "planter": (planter, "a terracotta flower planter pot full of colorful flowers, park object, inanimate object"),
    "backpack": (backpack, "a lost teal hiking backpack sitting on the ground, inanimate object"),
    "birdhouse": (birdhouse, "a wooden birdhouse with a red roof on a short post, inanimate object"),
    "well": (well, "a small stone wishing well with a little red wooden roof, coins, inanimate object"),
    "duffel": (duffel, "an open duffel bag stuffed with cash bundles and gold coins, inanimate object"),
    "cart": (cart, "a small park snack vendor cart with a red umbrella roof and two wheels, inanimate object"),
}

for name, (draw, prompt) in ITEMS.items():
    if len(sys.argv) > 2 and name not in sys.argv[2:]:
        continue
    src = "mrl_prop_%s.png" % name
    draw().save(os.path.join(IN, src))
    rough = furry.run(BASE + prompt, 6100 + len(name), src=src, denoise=0.6, n=2, lora=0.75, steps=30, cfg=5.0)
    for j, im in enumerate(rough):
        flat = os.path.join(OUT, "%s_flat_%d.png" % (name, j))
        im.save(flat)
        textured(flat, j + len(name)).save(os.path.join(IN, src))
        furry.run(BASE.replace("clean dark outline, crisp shading, ", "crisp clusters, detailed layered shading, rich texture, weathered, muted colors, ") + prompt,
                  3300 + j, src=src, denoise=0.55, n=1, lora=0.75, steps=30, cfg=5.0)[0].save(os.path.join(OUT, "%s_%d.png" % (name, j)))
    print(name, flush=True)

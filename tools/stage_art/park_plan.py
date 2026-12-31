"""Draws the park block plan (a diagram, not game art): python tools/stage_art/park_plan.py"""
import math, random
from PIL import Image, ImageDraw, ImageFont

S = 0.5  # diagram px per game px
W, H = 2400, 1600  # one park block, game px (about 48 x 32 m at 50 px per metre)
im = Image.new("RGB", (int(W * S) + 330, int(H * S)), (20, 24, 30))
d = ImageDraw.Draw(im)
f = ImageFont.truetype("arial.ttf", 17)
fb = ImageFont.truetype("arialbd.ttf", 19)
random.seed(4)

def P(x, y): return (x * S, y * S)
def box(x0, y0, x1, y1): return [x0 * S, y0 * S, x1 * S, y1 * S]
def circ(x, y, r, fill, outline=None): d.ellipse(box(x - r, y - r, x + r, y + r), fill=fill, outline=outline)
def path(pts, w): d.line([P(*p) for p in pts], fill=(150, 138, 118), width=int(w * S), joint="curve")
def label(n, x, y):
    circ(x, y, 34, (255, 235, 120))
    d.text(P(x, y), str(n), font=fb, fill=(0, 0, 0), anchor="mm")

d.rectangle(box(0, 0, W, H), fill=(46, 84, 56))
# primary loop (3 m) and the four links to the neighbouring blocks (same edge points on every block)
loop = [(W / 2 + 820 * math.cos(a / 60 * 6.283), H / 2 + 520 * math.sin(a / 60 * 6.283) * (1 + .08 * math.sin(a / 60 * 12.57))) for a in range(61)]
path(loop, 150)
for a, b in [((0, 800), (390, 800)), ((2010, 800), (W, 800)), ((1200, 0), (1200, 290)), ((1200, 1310), (1200, H))]:
    path([a, b], 150)
path([(400, 700), (800, 560), (1180, 560)], 90)  # secondary spur to the plaza
# pond with its bank, and the fountain plaza
d.ellipse(box(1270, 700, 1870, 1110), fill=(92, 110, 100))
d.ellipse(box(1300, 725, 1840, 1085), fill=(36, 70, 108))
circ(1100, 560, 190, (170, 158, 140)); circ(1100, 560, 70, (70, 120, 160), (220, 220, 220))
# playground (soft surface) and picnic lawn
d.rounded_rectangle(box(600, 860, 960, 1120), radius=30, fill=(150, 90, 70))
for x, y in [(1650, 420), (1780, 500), (1560, 520)]:
    d.rectangle(box(x - 45, y - 28, x + 45, y + 28), fill=(130, 100, 70))
# trees: thick, uneven clumps at the edges and corners, never on the links
for _ in range(210):
    x, y = random.uniform(0, W), random.uniform(0, H)
    edge = ((x - W / 2) / 1040) ** 2 + ((y - H / 2) / 700) ** 2
    if edge > 1.05 and abs(x - 1200) > 150 and abs(y - 800) > 150:
        circ(x, y, random.uniform(45, 75), (24, 52, 38), (16, 36, 28))
# lamps every ~8 m along the loop, benches by the pond and plaza, bins beside benches
for i in range(0, 60, 6):
    x, y = loop[i]
    ox, oy = (x - W / 2) * .12, (y - H / 2) * .12
    circ(x + ox, y + oy, 62, (110, 100, 60)); circ(x + ox, y + oy, 16, (255, 220, 130))
for x, y, w, h in [(1370, 640, 90, 30), (1600, 640, 90, 30), (1940, 880, 30, 90), (900, 430, 90, 30), (1290, 430, 90, 30), (760, 1170, 90, 30)]:
    d.rectangle(box(x, y, x + w, y + h), fill=(196, 140, 80))
    circ(x - 24, y + 15, 16, (120, 130, 135))
d.rectangle(box(40, 1130, 40 + 1280, 1130 + 360) if False else box(60, 60, 60 + 1280, 60 + 720), outline=(0, 230, 255), width=2)
d.text(P(80, 80), "one screen (1280 x 720)", font=f, fill=(0, 230, 255))
for n, x, y in [(1, 1100, 420), (2, 1570, 905), (3, 780, 990), (4, 1670, 340), (5, 1200, 800), (6, 2150, 800), (7, 230, 1400)]:
    label(n, x, y)
tx = int(W * S) + 18
d.text((tx, 18), "PARK BLOCK (plan)", font=fb, fill=(255, 255, 255))
rows = ["1  Fountain plaza (landmark)", "2  Pond, benches facing it", "3  Playground, soft surface", "4  Picnic tables",
        "5  Open lawn: the fighting space", "6  Link to the next block", "7  Tree clumps frame edges", "", "Tan: 3 m loop, 1.8 m spur",
        "Yellow: lamps about 8 m apart", "Brown: benches, grey: bins", "", "Block: 2400 x 1600 game px", "Repeat with a new landmark,",
        "same four link points."]
for i, t in enumerate(rows):
    d.text((tx, 56 + i * 27), t, font=f, fill=(225, 230, 235))
im.save("shots/art_park_block_plan.png")

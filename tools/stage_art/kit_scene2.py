"""Second kit batch: playground + fountain plaza screen and an object sheet (mockups): python tools/stage_art/kit_scene2.py"""
import os
_src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "kit_scene.py")).read()
exec(_src.split("# ---- ground, plaza")[0])
W, H = 1280, 720
INKA = (14, 10, 22, 90)

def moss(im, seed, n):
    r = np.random.default_rng(seed)
    a = np.array(im).astype(float)
    ys, xs = np.nonzero((a[..., 3] > 0) & (a[..., :3].sum(2) > 110))
    for i in r.integers(0, len(xs), n):
        for _ in range(14):
            x, y = int(xs[i] + r.normal(0, 2.2)), int(ys[i] + r.normal(0, 1.4))
            if 0 <= x < im.width and 0 <= y < im.height and a[y, x, 3]:
                a[y, x, :3] = a[y, x, :3] * 0.3 + np.array((52, 92, 66)) * 0.7
    return rgba(a)

def thing(name, height, holes=True, rust=0, colours=32, tint=(1.0, 1.0, 1.0), mossy=0):
    im = cut(name, height, holes=holes, colours=colours, tint=tint)
    if rust:
        im = weather(im, len(name) * 7, rust)
    if mossy:
        im = moss(im, len(name), mossy)
    return outline(im, INKA)

new = {
    "gazebo": thing("gazebo", 196),
    "bigfountain": thing("bigfountain", 172, holes=False),
    "statue": thing("statue", 132, holes=False),
    "slide": kit_hand.slide(),
    "seesaw": kit_hand.seesaw(),
    "sandbox": thing("sandbox", 84, tint=(1.12, 1.0, 0.82)),
    "wreck": thing("wreck", 108, rust=30),
    "icecream": thing("icecream", 126, rust=14),
    "phonebooth": thing("phonebooth", 128, holes=False, rust=14),
    "dumpster": thing("dumpster", 82, rust=22),
    "fence": thing("fence", 66),
    "flowerbed": thing("flowerbed", 62, holes=False),
    "stump": thing("stump", 56, holes=False),
    "rocks": thing("rocks", 60, holes=False),
    "table": kit["table"],
    "swing": kit["swing"],
}

# ---- ground --------------------------------------------------------------------------------------
scene = Image.new("RGBA", (W, H))
g = Image.open("assets/stages/meadow/ground.png").convert("RGBA")
for y in range(0, H, g.height):
    for x in range(0, W, g.width):
        scene.paste(g, (x, y))
yy, xx = np.mgrid[0:H, 0:W]
a = np.array(scene).astype(float)
tones = rng.uniform(-4, 4, 4096)
exec(_src[_src.index("def rounded"):_src.index("walk([(-60")])
walk([(-60, 380), (240, 396), (520, 360), (800, 330)], 46)
walk([(1010, 420), (1100, 560), (1340, 600)], 46)
walk([(820, 460), (780, 600), (700, 780)], 46)
pave(rounded(650, 190, 1070, 470, 130), xx, yy, 30, 48, 68)          # fountain plaza

mat(rounded(40, 430, 560, 700, 60))
scene = rgba(a)
tufts = [Image.open("assets/stages/meadow/%s.png" % n).convert("RGBA") for n in ("plant_0", "plant_2", "plant_5")]
lawn = np.array(scene)[..., :3].astype(int)
for _ in range(240):
    x, y = int(rng.integers(8, W - 30)), int(rng.integers(8, H - 24))
    px = lawn[y + 10, x + 9]
    if px[1] > px[0] + 6 and px[1] > px[2] + 4:
        ta = np.array(tufts[int(rng.integers(0, 3))]).astype(float)
        ta[..., :3] *= 0.7
        scene.alpha_composite(rgba(ta), (x, y))

LAMPS = [(612, 262), (1112, 318), (604, 640)]
for x, y in LAMPS:
    scene = glow(scene, x, y - 4, 190, 115, (255, 196, 110), 0.18)
scene = glow(scene, 860, 330, 230, 130, (140, 190, 255), 0.14)

def place(im, x, y, sw=None, sh=None, a_=115):
    sw = sw or int(im.width * 0.86)
    shadow(scene, x, y - 3, sw, sh or max(10, sw // 5), a_)
    put(scene, im, x, y)

def litter(x, y, n, spread):
    d = ImageDraw.Draw(scene)
    for _ in range(n):
        px, py = int(x + rng.normal(0, spread)), int(y + rng.normal(0, spread * 0.45))
        col = [(188, 186, 176), (168, 70, 66), (202, 168, 112), (196, 130, 150)][int(rng.integers(0, 4))]
        d.polygon([(px, py), (px + 6, py - 2), (px + 8, py + 2), (px + 2, py + 3)], fill=col, outline=(40, 36, 48))

# fence along the back edge
for i in range(3):
    place(new["fence"], 990 + i * (new["fence"].width - 8), 96, a_=80)
place(trees[0], 90, 226, 130)
place(trees[1].transpose(Image.FLIP_LEFT_RIGHT), 1218, 250, 112)
place(new["gazebo"], 330, 262, 220, 34, 130)
place(bushes[0], 180, 250); place(bushes[1], 486, 246)
place(new["rocks"], 540, 150)
place(new["stump"], 184, 100)
place(new["phonebooth"], 700, 168, 76, 16)
place(new["dumpster"], 812, 150)
litter(850, 160, 10, 30)
place(kit["lamp"], *LAMPS[0], 34)
place(new["statue"], 1010, 214, 84, 18)
place(new["flowerbed"], 930, 130)
place(kit["lamp"], *LAMPS[1], 34)
place(new["bigfountain"], 860, 410, 190, 44, 90)
place(kit["bench"], 1180, 420)
place(new["flowerbed"], 1200, 700)
place(new["icecream"], 1110, 500, 110, 22)
litter(1090, 522, 8, 34)
place(new["slide"], 138, 566, 130, 20)
for dx in (-36, 30):
    shadow(scene, 368 + dx, 566, 42, 12, 80)
place(kit["swing"], 368, 580, 160, 16, 70)
place(new["sandbox"], 180, 684, 10, 6, 0)
place(new["seesaw"], 430, 678, 130, 16)
place(new["table"], 1000, 690)
place(new["wreck"], 660, 520, 120, 24)
litter(690, 538, 18, 40)
place(kit["lamp"], *LAMPS[2], 34)
for x, y in LAMPS:
    scene = glow(scene, x, y - 166, 40, 34, (255, 200, 110), 0.34)
ring = Image.new("RGBA", (W, H))
ImageDraw.Draw(ring).ellipse([483, 434, 537, 452], outline=(255, 70, 220, 230), width=2)
shadow(scene, 510, 443, 44, 14, 130)
scene.alpha_composite(ring)
put(scene, Image.open("assets/heroes/vixen_voss_c.png").convert("RGBA"), 510, 446)
scene.convert("RGB").save("shots/art_kit_playground.png")

# ---- sheet --------------------------------------------------------------------------------------
sheet = Image.new("RGBA", (1280, 720), (33, 46, 40, 255))
d = ImageDraw.Draw(sheet)
vix = Image.open("assets/heroes/vixen_voss_c.png").convert("RGBA")
labels = {"bigfountain": "fountain", "wreck": "wrecked hotdog cart", "icecream": "ice cream cart", "phonebooth": "phone booth",
          "table": "picnic table", "flowerbed": "flower bed", "fence": "iron fence"}
x, base = 24, 230
for name, im in [("Vixen (scale)", vix)] + list(new.items()):
    if x + im.width > 1262:
        x, base = 24, base + 220
    put(sheet, im, x + im.width // 2, base)
    d.text((x + im.width // 2, base + 14), labels.get(name, name), fill=(225, 232, 235), anchor="mm")
    x += max(im.width, 70) + 26
sheet.convert("RGB").save("shots/art_kit_sheet2.png")

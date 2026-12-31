import sys, os, math, random
sys.path.insert(0, r"C:/Users/Phoba/Documents/Godot/MRL-Survivors/tools/enemy_art/vixen_workflow/scripts"); sys.dont_write_bytecode = True
import furry
from PIL import Image, ImageDraw
S = os.path.dirname(os.path.abspath(__file__))
IN = r"E:/Comfy-Desktop/ComfyUI-Shared/input"
GREY = (118, 120, 128)

def clump(d, x, y, r, tones, rnd):
    """A leaf clump: ragged disc, shaded below, lit on the upper left, with leaf flecks."""
    for k, (ox, oy, sc) in enumerate(((0, 0, 1.0), (-.10, -.14, .80), (-.22, -.28, .50))):
        cx, cy, rr = x + ox * r, y + oy * r, r * sc
        pts = [(cx + math.cos(a / 28 * 6.283) * rr * (1.12 if a % 2 else .9), cy + math.sin(a / 28 * 6.283) * rr * .82 * (1.12 if a % 2 else .9)) for a in range(28)]
        d.polygon(pts, fill=tones[k])
        for _ in range(int(rr * rr / 90)):
            a, q = rnd.uniform(0, 6.283), rnd.uniform(0, 1) ** .5
            px, py = cx + math.cos(a) * rr * q, cy + math.sin(a) * rr * .8 * q
            c = tones[min(k + rnd.choice((0, 1)), len(tones) - 1)]
            d.polygon([(px - 9, py + 3), (px, py - 7), (px + 9, py + 3), (px, py)], fill=c)

def tree(seed):
    rnd = random.Random(seed)
    im = Image.new("RGB", (1024, 1024), GREY); d = ImageDraw.Draw(im)
    bark, bark_l, bark_d = (92, 66, 56), (132, 98, 78), (50, 36, 40)
    d.polygon([(455, 560), (568, 560), (574, 800), (612, 870), (690, 905), (600, 900), (560, 882), (540, 925), (505, 885), (450, 915), (432, 885), (340, 902), (420, 865), (452, 800)], fill=bark)
    for limb in ([(470, 640), (360, 500), (300, 420)], [(540, 640), (660, 500), (730, 430)], [(510, 600), (500, 430), (520, 300)]):
        d.line(limb, fill=bark, width=38, joint="curve")
    for _ in range(46):
        x, y = rnd.uniform(462, 560), rnd.uniform(580, 840)
        d.line([x, y, x + rnd.uniform(-8, 8), y + rnd.uniform(24, 70)], fill=bark_d if x > 505 else bark_l, width=7)
    tones = [(30, 58, 52), (52, 94, 72), (96, 138, 92)]
    clumps = [(512, 210, 150), (340, 270, 130), (690, 265, 135), (230, 400, 120), (800, 400, 120), (430, 360, 140), (610, 370, 140), (300, 510, 105), (720, 510, 105), (510, 470, 125)]
    for x, y, r in clumps:
        clump(d, x + rnd.randint(-22, 22), y + rnd.randint(-18, 18), r, tones, rnd)
    return im

def bush(seed):
    rnd = random.Random(seed)
    im = Image.new("RGB", (1024, 1024), GREY); d = ImageDraw.Draw(im)
    for x, y, r in ((380, 560, 150), (650, 560, 150), (512, 460, 190), (512, 640, 180), (330, 660, 110), (700, 660, 110)):
        clump(d, x + rnd.randint(-20, 20), y, r, [(28, 54, 50), (50, 90, 70), (92, 134, 90)], rnd)
    return im

furry.NEG = ("worst quality, low quality, blurry, signature, text, watermark, 1girl, human, character, animal, face, eyes, scenery, ground, floor, "
             "3d, photo, cast shadow, gradient background, neon, smooth plastic, flat shading, isometric, robot, orb, crystal")
BASE = "no humans, anime pixel art, game asset, object focus, one object centered, front view slightly from above, soft light from upper left, crisp clusters, simple flat grey background, "
JOBS = {"tree": (tree, "old oak tree, textured bark with grooves, spreading roots, thick branches reaching into the foliage, layered leaf clusters, dense canopy"),
        "bush": (bush, "leafy garden shrub, layered small leaf clusters")}
for name, (make, prompt) in JOBS.items():
    for v in (1, 2):
        src = "mrl_block_%s%d.png" % (name, v)
        make(v).save(os.path.join(IN, src)); make(v).save(os.path.join(S, src))
        for j, im in enumerate(furry.run(BASE + prompt, 400 + v, src=src, denoise=0.55 if v == 1 else 0.66, n=2, lora=0.75, steps=30, cfg=5.0)):
            im.save(S + "/i_%s_%d.png" % (name, (v - 1) * 2 + j))
    print(name, flush=True)
sheet = Image.new("RGB", (4 * 400, 2 * 400))
for i, k in enumerate(JOBS):
    for j in range(4):
        sheet.paste(Image.open(S + "/i_%s_%d.png" % (k, j)).resize((400, 400)), (j * 400, i * 400))
sheet.save(S + "/i_raw.png")

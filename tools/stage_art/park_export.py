"""Writes the Test Lab park: sprites, the paved walk strip and area floors into assets/stages/meadow/park/,
and where everything stands into scripts/run/park_layout.gd.   python -I tools/stage_art/park_export.py"""
import os, sys, math, glob
sys.path.insert(0, "tools/stage_art"); sys.dont_write_bytecode = True
ns = {"__file__": os.path.abspath("tools/stage_art/kit_scene2.py"), "__name__": "__main__"}
exec(open("tools/stage_art/kit_scene2.py").read(), ns)  # builds every object (and refreshes the mockups)
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = "assets/stages/meadow/park/"
os.makedirs(OUT, exist_ok=True)
kit, new, trees, bushes, rgba, put = ns["kit"], ns["new"], ns["trees"], ns["bushes"], ns["rgba"], ns["put"]
rng = np.random.default_rng(12)
SPRITES = {}

def save(name, im):
    im.save(OUT + name + ".png")
    SPRITES[name] = im

# ---- sprites -------------------------------------------------------------------------------------
def frames(pattern, name, fix=None):
    ims = [Image.open(f).convert("RGBA") for f in sorted(glob.glob(pattern))]
    boxes = [i.getbbox() for i in ims]
    box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    for k, im in enumerate(ims):
        im = im.crop(box)
        save("%s_%02d" % (name, k), fix(im) if fix else im)
    return len(ims)

def weathered_vending(tint, seed):
    """The Blender machine, dulled to sit with the park: less colour, the shared grade, rust low down."""
    def fix(im):
        r = np.random.default_rng(seed)
        a = np.array(im).astype(float)
        y = a[..., :3] @ np.array([0.299, 0.587, 0.114])
        body = (a[..., 3] > 0) & (a[..., 0] - a[..., 1] > 30)
        a[..., :3][body] = (a[..., :3] * np.array(tint))[body]
        a[..., :3] = ns["grade"](y[..., None] + (a[..., :3] - y[..., None]) * 0.82) * 0.93
        ys, xs = np.nonzero(body)
        low = np.argsort(r.random(len(ys)) - (ys / im.height) ** 2)[-26:]
        for i in low:
            for _ in range(int(r.integers(5, 18))):
                px, py = int(xs[i] + r.normal(0, 1.5)), int(ys[i] + r.normal(0, 2.0))
                if 0 <= px < im.width and 0 <= py < im.height and body[py, px]:
                    a[py, px, :3] = a[py, px, :3] * 0.4 + np.array((62, 66, 56)) * 0.6
        return rgba(a)
    return fix

frames("tools/stage_art/sources/swing3d/swing_*.png", "swing")
frames("tools/stage_art/sources/kit3d/seesaw_*.png", "seesaw")
v = Image.open("tools/stage_art/sources/kit3d/vending_00.png").convert("RGBA")
save("vending", weathered_vending((1.0, 1.0, 1.0), 3)(v))
save("vending_b", weathered_vending((0.55, 0.9, 1.9), 9)(v))
for n in ("restroom", "fountain", "hotdog", "bin", "table", "sign", "bicycle", "bench", "lamp"):
    save(n, kit[n])
for n in ("gazebo", "bigfountain", "statue", "sandbox", "wreck", "icecream", "phonebooth", "dumpster", "fence", "flowerbed", "stump", "rocks"):
    save(n, new[n])
save("slide", Image.open("tools/stage_art/sources/kit3d/slide_00.png").convert("RGBA"))  # the Blender one
save("tree_a", trees[0]); save("tree_b", trees[1]); save("tree_c", trees[1].transpose(Image.FLIP_LEFT_RIGHT))
save("bush_a", bushes[0]); save("bush_b", bushes[1])

# ---- the main walk: one 2048 px period of the curve, slabs laid along it ---------------------------
PERIOD, HALF, PATH_Y, STRIP_H = 2048, 56, 150, 500
def path_y(x):
    return PATH_Y + 120.0 * math.sin(2 * math.pi * x / 1024.0) + 50.0 * math.sin(2 * math.pi * 3 * x / 2048.0 + 1.3)

def walk_strip():
    top = PATH_Y - STRIP_H // 2
    xs = np.arange(-160, PERIOD + 160, 3.0)
    pts = np.array([(x, path_y(x) - top) for x in xs])
    arc = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pts, axis=0).T))])
    zero = np.interp(0, xs, arc)
    length = np.interp(PERIOD, xs, arc) - zero
    long_ = length / round(length / 44.0)
    yy, xx = np.mgrid[0:STRIP_H, 0:PERIOD]
    best, along, across = np.full(xx.shape, 1e9), np.zeros(xx.shape), np.zeros(xx.shape)
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        lo, hi = int(max(0, x0 - HALF - 90)), int(min(PERIOD, x1 + HALF + 90))
        if hi <= lo:
            continue
        sx, sy = xx[:, lo:hi], yy[:, lo:hi]
        vx, vy = x1 - x0, y1 - y0
        n = math.hypot(vx, vy)
        u = np.clip(((sx - x0) * vx + (sy - y0) * vy) / (n * n), 0, 1)
        r = np.hypot(sx - x0 - u * vx, sy - y0 - u * vy)
        m = r < best[:, lo:hi]
        best[:, lo:hi] = np.where(m, r, best[:, lo:hi])
        along[:, lo:hi] = np.where(m, arc[i] - zero + u * n, along[:, lo:hi])
        across[:, lo:hi] = np.where(m, ((sx - x0) * vy - (sy - y0) * vx) / n, across[:, lo:hi])
    d = best - HALF
    inner, border = d <= -9, (d > -9) & (d <= 0)
    row = np.floor((across + 47) / 31).astype(int)
    sh = along + (row % 2) * long_ / 2
    slab = np.floor(sh / long_).astype(int) % int(round(length / long_))
    kerb = length / round(length / 18.0)
    joint = (((across + 47) % 31) < 1.6) | ((sh % long_) < 1.6) | (np.abs(d + 9) < 1.0) | (border & ((along % kerb) < 1.6))
    tones = rng.uniform(-4, 4, 4096)
    val = np.where(border, 80 + tones[(np.floor(along / kerb).astype(int) % int(round(length / kerb)) * 7) % 4096],
                   68 + tones[(row * 131 + slab * 17) % 4096])
    a = np.zeros((STRIP_H, PERIOD, 4))
    paved = inner | border
    a[paved, :3] = (val[..., None] * np.array([1.00, 0.99, 1.07]))[paved]
    a[paved, 3] = 255
    a[paved & joint, :3] *= 0.76
    a[(d > 0) & (d <= 4)] = (10, 14, 14, 120)
    return rgba(a)

walk_strip().save(OUT + "walk.png")

# ---- area floors and what stands on them -----------------------------------------------------------
BLOCK = (4096, 1400)
AREAS = []

class Area:
    def __init__(self, name, mock_centre, at, size):
        self.name, self.at, self.size = name, at, size
        self.shift = (size[0] // 2 - mock_centre[0], size[1] // 2 - mock_centre[1])  # mockup px -> floor px
        w, h = size
        yy, xx = np.mgrid[0:h, 0:w]
        ns["xx"], ns["yy"], ns["W"], ns["H"] = xx, yy, w, h
        ns["a"] = np.zeros((h, w, 4)); ns["a"][..., :3] = -1.0
        self.props, self.decals, self.lamps, self.glows, self.litter = [], [], [], [], []

    def local(self, x, y):
        return x + self.shift[0], y + self.shift[1]

    def world(self, lx, ly):
        return self.at[0] - self.size[0] // 2 + lx, self.at[1] - self.size[1] // 2 + ly

    def plaza(self, box, r, links=()):
        """A paved area; `links` are (x, half width) of short walks joining its bottom edge to the main walk."""
        x0, y0 = self.local(box[0], box[1]); x1, y1 = self.local(box[2], box[3])
        xx, yy = ns["xx"], ns["yy"]
        dist = ns["rounded"](x0, y0, x1, y1, r)
        left, top = self.at[0] - self.size[0] // 2, self.at[1] - self.size[1] // 2
        walk_mid = np.array([path_y(left + x) - top for x in range(self.size[0])])
        for x, half in links:
            lx, _ = self.local(x, 0)
            end = walk_mid[lx - half:lx + half].max() + 30
            dist = np.minimum(dist, ns["rounded"](lx - half, y1 - 24, lx + half, end, 12))
        ns["pave"](dist, xx, yy, 30, 48, 68)
        if links:  # open the junctions: nothing over the main walk's slabs
            sx = np.arange(-60, self.size[0] + 60, 4)
            sy = np.array([path_y(left + x) - top for x in sx])
            near = np.full(xx.shape, 1e9)
            for px, py in zip(sx, sy):
                lo, hi = max(0, px - 90), min(self.size[0], px + 90)
                if hi > lo:
                    near[:, lo:hi] = np.minimum(near[:, lo:hi], np.hypot(xx[:, lo:hi] - px, yy[:, lo:hi] - py))
            below = (yy > y1 + 4)
            ns["a"][below & ((near <= HALF - 9) | (yy > walk_mid[None, :]))] = (-1.0, 0, 0, 0)

    def mat(self, box):
        x0, y0 = self.local(box[0], box[1]); x1, y1 = self.local(box[2], box[3])
        ns["mat"](ns["rounded"](x0, y0, x1, y1, 60))

    def prop(self, name, x, y, shadow=0, n=1):
        self.props.append((name, *self.world(*self.local(x, y)), n))
        if shadow:
            self.decals.append((self.local(x, y), shadow))

    def lamp(self, x, y):
        self.lamps.append(self.local(x, y))
        self.prop("lamp", x, y, 34)

    def glow(self, x, y, rx, ry, col, k):
        self.glows.append((self.local(x, y), rx, ry, col, k))

    def scatter_litter(self, x, y, n, spread):
        self.litter.append((self.local(x, y), n, spread))

    def finish(self, flat=()):
        a = ns["a"]
        painted = a[..., 0] >= 0
        soil = (a[..., 0] < 0) & (a[..., 0] > -0.99)
        a[painted, 3] = 255
        a[~painted, :] = 0
        a[soil] = (10, 14, 14, 110)
        floor = rgba(a)
        for (lx, ly), sw in self.decals:
            layer = Image.new("RGBA", floor.size)
            sh = max(8, sw // 5)
            ImageDraw.Draw(layer).ellipse([lx - sw / 2, ly - 3 - sh / 2, lx + sw / 2, ly - 3 + sh / 2], fill=(6, 4, 14, 100))
            floor.alpha_composite(layer.filter(ImageFilter.GaussianBlur(1.5)))
        for name, x, y in flat:  # things lying flat go straight into the floor
            im = SPRITES[name]
            lx, ly = self.local(x, y)
            put(floor, im, lx, ly)
        d = ImageDraw.Draw(floor)
        for (lx, ly), n, spread in self.litter:
            for _ in range(n):
                px, py = int(lx + rng.normal(0, spread)), int(ly + rng.normal(0, spread * 0.45))
                col = [(150, 148, 140), (134, 58, 56), (160, 134, 92), (156, 104, 122)][int(rng.integers(0, 4))]
                d.polygon([(px, py), (px + 6, py - 2), (px + 8, py + 2), (px + 2, py + 3)], fill=col, outline=(30, 26, 38))
        yy, xx = np.mgrid[0:self.size[1], 0:self.size[0]]
        spots = [(p, 190, 115, (255, 196, 110), 0.20) for p in self.lamps] + self.glows
        for (cx, cy), rx, ry, col, k in spots:  # soft pools of light, banded
            r = np.hypot((xx - cx) / rx, (yy - cy) / ry)
            al = (np.ceil(np.clip(1 - r, 0, 1) * 4) / 4) * k * 255
            layer = np.zeros((self.size[1], self.size[0], 4)); layer[..., :3] = col; layer[..., 3] = al * 0.75
            floor.alpha_composite(rgba(layer))
        floor.save(OUT + "floor_%s.png" % self.name)
        AREAS.append(self)

# rest area: in front of the start, above the walk
r = Area("rest", (640, 268), (0, -170), (1200, 900))
r.plaza((270, 190, 1010, 345), 46, [(450, 30), (830, 30)])
r.prop("restroom", 560, 252, 330)
r.prop("vending", 800, 262, 66); r.prop("vending_b", 866, 262, 66)
r.prop("bin", 928, 268, 40); r.prop("fountain", 356, 272, 44)
r.prop("sign", 1050, 290, 80); r.prop("bicycle", 318, 336, 92)
r.prop("bench", 196, 300, 124); r.prop("table", 120, 214, 120); r.prop("hotdog", 1150, 226, 130)
r.lamp(236, 236); r.lamp(1046, 190)
r.glow(560, 262, 230, 90, (255, 204, 130), 0.22); r.glow(838, 272, 120, 56, (130, 190, 255), 0.28)
r.scatter_litter(1120, 252, 14, 40); r.scatter_litter(940, 290, 5, 16)
r.finish()

# playground: below the walk
p = Area("play", (300, 565), (-100, 580), (1000, 800))
p.mat((40, 430, 560, 700))
p.prop("swing", 368, 580, 170, 24); p.prop("slide", 138, 566, 130); p.prop("seesaw", 430, 678, 130, 16)
p.decals.append((p.local(180, 682), 150))
p.lamp(600, 640)
p.finish(flat=[("sandbox", 180, 684)])

# fountain plaza, with the gazebo and the statue
f = Area("fountain", (660, 300), (2048, -420), (1300, 1300))
f.plaza((650, 190, 1070, 470), 130, [(860, 40)])
f.prop("bigfountain", 860, 410, 190)
f.prop("statue", 1020, 204, 84); f.prop("flowerbed", 930, 132); f.prop("flowerbed", 670, 470)
f.prop("gazebo", 330, 290, 220); f.prop("rocks", 540, 160, 90); f.prop("stump", 190, 130, 50)
f.prop("phonebooth", 700, 176, 76); f.prop("dumpster", 812, 156, 110)
for i in range(3):
    f.prop("fence", 990 + i * (new["fence"].width - 8), 96)
f.prop("bench", 1180, 420, 124); f.prop("bush_a", 180, 270, 60); f.prop("bush_b", 486, 266, 52)
f.lamp(612, 262); f.lamp(1112, 318)
f.glow(860, 330, 230, 130, (140, 190, 255), 0.16)
f.scatter_litter(850, 170, 9, 30)
f.finish()

# picnic corner with the wrecked cart, below the walk
c = Area("picnic", (860, 600), (2048, 620), (1100, 800))
c.plaza((660, 520, 1060, 660), 40)
c.prop("wreck", 740, 580, 120); c.prop("icecream", 990, 566, 110); c.prop("table", 1100, 700, 120); c.prop("table", 620, 690, 120)
c.lamp(860, 540)
c.scatter_litter(760, 604, 18, 40); c.scatter_litter(970, 590, 8, 34)
c.finish()

# ---- layout for the game --------------------------------------------------------------------------
def v2(p):
    return "Vector2(%d, %d)" % (round(p[0]), round(p[1]))

lines = ["extends RefCounted", "## Generated by tools/stage_art/park_export.py: the Test Lab park. Positions are feet (bottom centre).", "",
         "const BLOCK := Vector2(%d, %d)  # the areas repeat this often" % BLOCK,
         "const WALK_PERIOD := %d" % PERIOD, "const WALK_HEIGHT := %d" % STRIP_H, "const PATH_Y := %.1f" % PATH_Y,
         "const PATH_HALF := %.1f" % HALF, "", "# name, floor centre, floor size, props [sprite, feet, animation frames]", "const AREAS := ["]
for a in AREAS:
    lines.append('\t{"name": "%s", "at": %s, "size": %s, "props": [' % (a.name, v2(a.at), v2(a.size)))
    for name, x, y, n in a.props:
        lines.append('\t\t["%s", %s, %d],' % (name, v2((x, y)), n))
    lines.append("\t]},")
lines.append("]")
open("scripts/run/park_layout.gd", "w", newline="\n").write("\n".join(lines) + "\n")
print(len(SPRITES), "sprites;", [(a.name, len(a.props)) for a in AREAS])

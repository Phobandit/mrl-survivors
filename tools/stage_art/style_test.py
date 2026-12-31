"""One-screen style test (a mockup, not installed in the game): python tools/stage_art/style_test.py
Every asset is built at its on-screen size (1 art px = 1 game px). Writes shots/art_style_test*.png."""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import park

W, H = 1280, 720
park.P = "tools/stage_art/sources/style_"
rng = np.random.default_rng(7)
LUM = np.array([0.2126, 0.7152, 0.0722])

def rgba(a):
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")

def night(im, colours=24):
    """Moonlight grade and a small palette, shared by every scenery prop."""
    a = np.array(im).astype(float)
    alpha = a[..., 3].copy()
    a[..., :3] *= np.array([0.86, 0.95, 1.10])
    out = rgba(a).convert("RGB").quantize(colours, Image.MEDIANCUT, dither=Image.NONE).convert("RGBA")
    out.putalpha(Image.fromarray(alpha.astype(np.uint8)))
    return out

def outline(im, col=(14, 10, 22, 255)):
    alpha = im.getchannel("A")
    out = Image.new("RGBA", (im.width + 2, im.height + 2))
    edge = Image.new("RGBA", im.size, col)
    edge.putalpha(alpha.point(lambda v: col[3] if v > 127 else 0))
    for d in ((0, 1), (2, 1), (1, 0), (1, 2)):
        out.alpha_composite(edge, d)
    out.alpha_composite(im, (1, 1))
    return out

def shadow(scene, x, y, w, h, a=110):
    s = Image.new("RGBA", (w, h))
    ImageDraw.Draw(s).ellipse([0, 0, w - 1, h - 1], fill=(4, 4, 14, a))
    scene.alpha_composite(s, (int(x - w / 2), int(y - h / 2)))

def put(scene, im, x, y):  # x = centre, y = feet
    scene.alpha_composite(im, (int(x - im.width / 2), int(y - im.height)))

def glow(scene, x, y, rx, ry, col, strength):
    yy, xx = np.mgrid[0:H, 0:W]
    k = np.clip(1 - np.hypot((xx - x) / rx, (yy - y) / ry), 0, 1)
    k = np.floor(k * 6) / 6  # banded, like pixel art
    a = np.array(scene).astype(float)
    a[..., :3] += k[..., None] * np.array(col) * strength
    return rgba(a)

# ---- ground, path, pond (drawn at 1:1) ----------------------------------------------------------
scene = Image.new("RGBA", (W, H))
g = Image.open("assets/stages/meadow/ground.png").convert("RGBA")
for y in range(0, H, g.height):
    for x in range(0, W, g.width):
        scene.paste(g, (x, y))

yy, xx = np.mgrid[0:H, 0:W]
noise = np.array(Image.fromarray((rng.random((H // 3 + 1, W // 3 + 1)) * 255).astype(np.uint8)).resize((W + 3, H + 3), Image.BICUBIC))[:H, :W] / 255.0
# the loop path: a wide gentle arc from the left edge, along the top of the pond, out to the upper right
ctrl = [(-60, 640), (250, 540), (420, 250), (900, 170), (1340, 260)]
pts = []
for i in range(len(ctrl) - 1):
    p0, p1, p2, p3 = ctrl[max(i - 1, 0)], ctrl[i], ctrl[i + 1], ctrl[min(i + 2, len(ctrl) - 1)]
    for t in np.linspace(0, 1, 90):
        pts.append(tuple(0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t * t
                                + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t ** 3) for k in (0, 1)))
dist = np.full((H, W), 1e9)
for px, py in pts[::2]:
    dist = np.minimum(dist, np.hypot(xx - px, yy - py))
def near_path(x, y):
    return min(math.hypot(x - px, y - py) for px, py in pts[::4])

# slabs laid along the curve: s = distance along the path, t = distance across it
pa = np.array(pts)
arc = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pa, axis=0).T))])
best = np.full((H, W), 1e9)
along = np.zeros((H, W))
across = np.zeros((H, W))
for i in range(len(pa) - 1):
    (x0, y0), (x1, y1) = pa[i], pa[i + 1]
    vx, vy = x1 - x0, y1 - y0
    n = math.hypot(vx, vy)
    if n < 1e-6:
        continue
    u = np.clip(((xx - x0) * vx + (yy - y0) * vy) / (n * n), 0, 1)
    r = np.hypot(xx - x0 - u * vx, yy - y0 - u * vy)
    m = r < best
    best = np.where(m, r, best)
    along = np.where(m, arc[i] + u * n, along)
    across = np.where(m, ((xx - x0) * vy - (yy - y0) * vx) / n, across)
WIDE, ROW, LONG = 70, 30, 44
border = (best > WIDE - 9) & (best <= WIDE)
inner = best <= WIDE - 9
row = np.floor((across + 61) / ROW).astype(int)
slab = np.floor((along + (row % 2) * LONG / 2) / LONG).astype(int)
joint = (((across + 61) % ROW) < 1.6) | (((along + (row % 2) * LONG / 2) % LONG) < 1.6) | (np.abs(best - (WIDE - 9)) < 1.0)
kerb_id = np.floor(along / 18).astype(int)
joint |= border & ((along % 18) < 1.6)
tones = rng.uniform(-4, 4, 4096)
val = np.where(border, 80 + tones[(kerb_id * 7) % 4096], 68 + tones[(row * 131 + slab * 17) % 4096])
a = np.array(scene).astype(float)
paved = inner | border
a[paved, :3] = (val[..., None] * np.array([1.00, 0.99, 1.07]))[paved]
a[paved & joint, :3] *= 0.76
a[(best > WIDE) & (best <= WIDE + 4), :3] *= 0.6          # soil line where the grass meets the stone
a[paved & (rng.random((H, W)) > 0.996), :3] *= 0.84
scene = rgba(a)

grain = rng.random((H // 2, W // 2)).repeat(2, 0).repeat(2, 1)
# pond, lower right: clean water inside a ring of cut coping stones (no noise on the edge)
pr = np.hypot((xx - 960) / 250.0, (yy - 540) / 135.0)
ang = np.arctan2((yy - 540) / 135.0, (xx - 960) / 250.0)
bank = (pr < 1.085) & (pr >= 1.0)
water = pr < 1.0
block = np.floor((ang + math.pi) / (2 * math.pi) * 58).astype(int)
a[bank, :3] = ((np.array([1.00, 0.99, 1.07]) * (84 + tones[(block * 13) % 4096])[..., None]))[bank]
a[bank & (((ang + math.pi) / (2 * math.pi) * 58) % 1.0 < 0.09), :3] *= 0.68
a[bank & (pr < 1.025), :3] *= 0.6                       # the stones' inner face, down to the water
a[(pr >= 1.085) & (pr < 1.11), :3] *= 0.6
depth = np.clip((1.0 - pr) * 2.2, 0, 1)
a[water, :3] = (np.array([34, 62, 92]) * (1 - depth[..., None]) + np.array([18, 30, 58]) * depth[..., None])[water]
a[water & (pr > 0.975), :3] = (78, 118, 150)         # light shore line
scene = rgba(a)
d = ImageDraw.Draw(scene)
for i in range(46):  # ripples and the moon's reflection
    x, y = int(rng.integers(760, 1180)), int(rng.integers(450, 640))
    if water[y, x] and water[y, min(x + 18, W - 1)] and pr[y, x] < 0.85:
        d.line([x, y, x + int(rng.integers(5, 17)), y], fill=(74, 116, 154, 255))
for i, w in enumerate((30, 22, 34, 18, 24, 10)):
    d.line([880 - w // 2 + (i % 2) * 4, 512 + i * 6, 880 + w // 2, 512 + i * 6], fill=(184, 208, 228, 255))
for name, n in (("plant_0", 26), ("plant_2", 18), ("plant_5", 14)):  # tufts on the lawn and bank
    t = Image.open("assets/stages/meadow/%s.png" % name).convert("RGBA")
    for _ in range(n):
        x, y = int(rng.integers(20, W - 40)), int(rng.integers(20, H - 40))
        if dist[y, x] > 92 and pr[y, x] > 1.14:
            scene.alpha_composite(t, (x, y))

tufts = [Image.open("assets/stages/meadow/%s.png" % n).convert("RGBA") for n in ("plant_0", "plant_2", "plant_5")]
tufts = [Image.blend(Image.new("RGBA", t.size), t, 1.0) for t in tufts]
for _ in range(1500):
    x, y = int(rng.integers(8, W - 30)), int(rng.integers(8, H - 24))
    if 70 < dist[y + 10, x + 9] < 86 and pr[y, x] > 1.14 and rng.random() < 0.55:
        t = tufts[int(rng.integers(0, 3))]
        small = t.resize((t.width * 3 // 4, t.height * 3 // 4), Image.NEAREST)
        ta = np.array(small).astype(float)
        ta[..., :3] *= 0.62
        scene.alpha_composite(rgba(ta), (x, y))

# ---- lamp light on the ground --------------------------------------------------------------------
LAMPS = [(268, 352), (1012, 334)]  # on the grass beside the path, never on it
for x, y in LAMPS:
    scene = glow(scene, x + 6, y - 4, 190, 115, (255, 196, 110), 0.20)

# ---- props --------------------------------------------------------------------------------------
def prop(name, height, colours=24, tint=(1.0, 1.0, 1.0)):
    raw = np.array(park.prop(name, height)).astype(float)
    raw[..., :3] *= np.array(tint)
    im = night(rgba(raw), colours)
    im.putalpha(im.getchannel("A").point(lambda v: 255 if v > 127 else 0))
    return im

lamp = prop("lamp", 186)
la = np.array(lamp).astype(float)
glass = (la[..., :3] @ LUM > 105) & (la[..., 3] > 0) & (np.arange(la.shape[0])[:, None] < 48)
la[glass, :3] = np.array([255, 208, 122]) * ((la[..., :3] @ LUM)[glass] / 210.0).clip(0.75, 1.1)[:, None]
lamp = rgba(la)
GREEN = (0.82, 0.96, 0.80)
trees = [prop("tree_a", 232, 32, GREEN), prop("tree_b", 204, 32, GREEN)]
bushes = [prop("bush", 54, 14, GREEN), prop("bush_b", 46, 14, GREEN)]
bench = prop("bench", 62, 32)

def plant(im, x, y, sw, soft=170):
    shadow(scene, x + 8, y - 3, sw, max(10, sw // 3))
    put(scene, outline(im, (10, 10, 22, soft)), x, y)

# back to front by feet position
plant(trees[0], 104, 250, 130)
plant(trees[1], 262, 178, 112)
plant(trees[1].transpose(Image.FLIP_LEFT_RIGHT), 1196, 196, 112)
plant(bushes[0], 374, 160, 66)
plant(bushes[1], 46, 306, 56)
plant(bushes[1], 1104, 140, 56)
plant(lamp, *LAMPS[0], 34)
shadow(scene, 916, 327, 130, 24)
put(scene, outline(bench, (14, 10, 22, 200)), 912, 334)
plant(lamp, *LAMPS[1], 34)
for x, y in LAMPS:  # halo around the lantern
    scene = glow(scene, x, y - 166, 40, 34, (255, 200, 110), 0.34)

# ---- pickup, shot, monster, hero ----------------------------------------------------------------
def gem():
    im = Image.new("RGBA", (13, 17))
    d = ImageDraw.Draw(im)
    d.polygon([(6, 0), (12, 6), (6, 16), (0, 6)], fill=(56, 196, 214, 255))
    d.polygon([(6, 0), (0, 6), (6, 6)], fill=(178, 246, 255, 255))
    d.polygon([(6, 0), (12, 6), (6, 6)], fill=(110, 224, 236, 255))
    d.polygon([(6, 6), (12, 6), (6, 16)], fill=(30, 132, 168, 255))
    d.point((4, 4), fill=(255, 255, 255, 255))
    return outline(im)

for x, y in ((560, 462), (600, 505), (770, 385)):
    scene = glow(scene, x, y - 9, 22, 18, (70, 220, 235), 0.35)
    shadow(scene, x, y, 14, 6)
    put(scene, gem(), x, y - 2)

def monster(name, box):
    im = Image.open("assets/enemies/%s.png" % name).convert("RGBA")
    k = min(box[0] / im.width, box[1] / im.height)
    small = im.convert("RGBa").resize((round(im.width * k), round(im.height * k)), Image.BOX).convert("RGBA")
    alpha = small.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    rgb = small.convert("RGB").quantize(16, Image.MEDIANCUT, dither=Image.NONE).convert("RGBA")
    rgb.putalpha(alpha)
    return outline(rgb)

slime = monster("slime", (48, 40))
for x, y, flip in ((792, 420, False), (850, 388, False), (744, 476, False)):
    shadow(scene, x, y - 2, 46, 14)
    put(scene, slime.transpose(Image.FLIP_LEFT_RIGHT) if flip else slime, x, y)

HX, HY = 640, 430
ring = Image.new("RGBA", (W, H))
ImageDraw.Draw(ring).ellipse([HX - 27, HY - 11, HX + 27, HY + 7], outline=(255, 70, 220, 230), width=2)
shadow(scene, HX, HY - 2, 44, 14, 130)
scene.alpha_composite(ring)
hero = Image.open("assets/heroes/vixen_voss_c.png").convert("RGBA")
put(scene, hero, HX, HY + 1)

# the shot: muzzle flash at the pistol, one bright-core bullet with a short trail
MX, MY = 672, 368
scene = glow(scene, MX + 4, MY, 34, 26, (255, 214, 150), 0.45)
d = ImageDraw.Draw(scene)
d.polygon([(MX, MY), (MX + 5, MY - 3), (MX + 14, MY), (MX + 5, MY + 3)], fill=(255, 236, 190, 255))
d.line([MX + 2, MY - 6, MX + 7, MY - 2], fill=(255, 196, 120, 255))
d.line([MX + 2, MY + 6, MX + 7, MY + 2], fill=(255, 196, 120, 255))
for i, al in enumerate((60, 110, 170, 230)):
    t = Image.new("RGBA", (10, 2), (255, 220, 170, al))
    x, y = 706 + i * 10, int(373 + i * 3.4)
    scene.alpha_composite(t, (x, y))
d.ellipse([744, 383, 753, 390], fill=(255, 196, 120, 255), outline=(120, 60, 40, 255))
d.rectangle([747, 385, 750, 387], fill=(255, 255, 255, 255))

scene.convert("RGB").save("shots/art_style_test.png")
scene.crop((430, 250, 910, 520)).resize((1440, 810), Image.NEAREST).convert("RGB").save("shots/art_style_test_zoom.png")
scene.convert("L").save("shots/art_style_test_grey.png")

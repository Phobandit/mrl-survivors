"""Rest-area screen for the park kit (a mockup, not installed in the game): python tools/stage_art/kit_scene.py
Writes shots/art_kit_restarea.png and shots/art_kit_sheet.png."""
import math, os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "style_test.py")).read().split("# ---- ground")[0])

def grade(c):
    """Shared by all kit objects: softer saturation, deep plum shadows and a little green bounce, like the trees."""
    y = (c @ np.array([0.299, 0.587, 0.114]))[..., None]
    c = y + (c - y) * 0.84
    dark = np.clip(1 - y / 110.0, 0, 1)
    c = c * (1 - 0.45 * dark) + np.array([34, 16, 34]) * 0.45 * dark
    return (c * np.array([0.97, 1.01, 0.95])).clip(0, 255)

def cut(name, height, holes=False, colours=28, tint=(1.0, 1.0, 1.0)):
    """Like park.prop, but `holes` keeps the background visible through wheels and frames."""
    if holes:
        im = Image.open(park.P + name + ".png").convert("RGB")
        bg = np.array(im.getpixel((6, 6))).astype(int)
        solid = np.abs(np.array(im).astype(int) - bg).sum(2) > 30
        out = im.convert("RGBA")
        out.putalpha(Image.fromarray((solid * 255).astype(np.uint8)))
        out = out.crop(out.getbbox())
        out = out.convert("RGBa").resize((round(out.width * height / out.height), height), Image.BOX).convert("RGBA")
        out.putalpha(out.getchannel("A").point(lambda v: 255 if v > 96 else 0))
    else:
        out = park.prop(name, height)
    a = np.array(out).astype(float)
    a[..., :3] *= np.array(tint)
    a[..., :3] = grade(a[..., :3])
    out = night(rgba(a), colours + 8)
    out.putalpha(out.getchannel("A").point(lambda v: 255 if v > 127 else 0))
    return out

def weather(im, seed, rust=26, tone=(104, 66, 48)):
    rust = 0
    """Rust blooms, grime low down and a few scratches, only on the object's own pixels."""
    r = np.random.default_rng(seed)
    a = np.array(im).astype(float)
    op = a[..., 3] > 0
    ys, xs = np.nonzero(op)
    for i in r.integers(0, len(xs), rust):
        for _ in range(int(r.integers(6, 30))):
            x, y = int(xs[i] + r.normal(0, 2.0)), int(ys[i] + r.normal(0, 3.0))
            if 0 <= x < im.width and 0 <= y < im.height and op[y, x]:
                a[y, x, :3] = a[y, x, :3] * 0.35 + np.array(tone) * 0.65
    low = np.clip((np.arange(im.height) / im.height - 0.72) / 0.28, 0, 1)[:, None]
    a[..., :3] *= 1 - 0.28 * low[..., None]
    return rgba(a)

import sys
sys.path.insert(0, "tools/stage_art")
import kit_hand

def restroom():
    im = weather(cut("restroom", 196, colours=32), 11, 40, (86, 92, 70))
    d = ImageDraw.Draw(im)
    w, h = im.size
    for x, col in ((int(w * 0.235), (90, 150, 215)), (int(w * 0.765), (215, 110, 150))):  # who goes where: little figures
        y = int(h * 0.40)
        d.rectangle([x - 9, y - 2, x + 9, y + 18], fill=(36, 34, 46))
        d.ellipse([x - 3, y, x + 2, y + 5], fill=col)
        if col[0] < 150:
            d.rectangle([x - 4, y + 6, x + 3, y + 11], fill=col); d.line([x - 3, y + 12, x - 3, y + 16], fill=col); d.line([x + 2, y + 12, x + 2, y + 16], fill=col)
        else:
            d.polygon([(x - 1, y + 6), (x + 5, y + 13), (x - 6, y + 13)], fill=col); d.line([x - 2, y + 14, x - 2, y + 16], fill=col); d.line([x + 1, y + 14, x + 1, y + 16], fill=col)
    r = np.random.default_rng(4)
    for _ in range(0):  # ivy climbing the right corner
        x, y = int(w * 0.93 + r.normal(0, 7)), int(h - abs(r.normal(0, h * 0.26)) - 6)
        if 2 <= x < w - 3 and 2 <= y < h - 2 and im.getpixel((x, y))[3]:
            d.line([x - 2, y, x, y - 2], fill=(58, 96, 74)); d.line([x, y - 2, x + 2, y], fill=(40, 70, 60))
    im = kit_hand.restroom_doors(kit_hand.restroom_windows(im))
    return outline(im, (14, 10, 22, 95))

def hotdog():
    im = cut("hotdog", 138, colours=32)
    w, h = im.size
    top, body = im.crop((0, 0, w, int(h * 0.36))), im.crop((0, int(h * 0.36), w, h))
    d = ImageDraw.Draw(top)
    for x in (0.16, 0.57, 0.80):  # tears in the canopy
        d.polygon([(w * x, top.height), (w * x + 9, top.height), (w * x + 3, top.height * 0.55)], fill=(0, 0, 0, 0))
    top = weather(top, 5, 8).rotate(-13, resample=Image.NEAREST, expand=True)
    out = Image.new("RGBA", (w + 36, h + 8))
    pole = ImageDraw.Draw(out)
    pole.line([(w // 2 + 12, h * 0.60), (w // 2 + 24, h * 0.24)], fill=(52, 50, 62, 255), width=5)
    out.alpha_composite(weather(body, 7, 34), (12, int(h * 0.36) + 8))
    out.alpha_composite(top, (26, 2))
    return outline(out, (14, 10, 22, 95))

kit = {
    "restroom": restroom(),
    "vending": outline(cut("vending", 104), (14, 10, 22, 95)),
    "vending_b": outline(weather(cut("vending_b", 104, tint=(0.55, 0.85, 1.5)), 9, 14), (14, 10, 22, 95)),
    "fountain": outline(cut("fountain", 62), (14, 10, 22, 95)),
    "hotdog": hotdog(),
    "bin": outline(weather(cut("bin", 54), 3, 8), (14, 10, 22, 95)),
    "table": outline(cut("table", 92, holes=True, tint=(1.14, 0.96, 0.80)), (14, 10, 22, 95)),
    "sign": outline(weather(cut("sign", 96), 13, 10), (14, 10, 22, 95)),
    "bicycle": kit_hand.bicycle(),
    "swing": kit_hand.swing(),
    "bench": outline(cut("bench", 62, colours=32, tint=(1.12, 0.97, 0.82)), (14, 10, 22, 80)),
    "lamp": cut("lamp", 186),
}
GREEN = (0.82, 0.96, 0.80)
trees = [cut("tree_a", 232, colours=32, tint=GREEN), cut("tree_b", 204, colours=32, tint=GREEN)]
bushes = [cut("bush", 54, colours=14, tint=GREEN), cut("bush_b", 46, colours=14, tint=GREEN)]
la = np.array(kit["lamp"]).astype(float)
glass = (la[..., :3] @ LUM > 105) & (la[..., 3] > 0) & (np.arange(la.shape[0])[:, None] < 48)
la[glass, :3] = np.array([255, 208, 122])
kit["lamp"] = rgba(la)

# ---- ground, plaza and paths --------------------------------------------------------------------
scene = Image.new("RGBA", (W, H))
g = Image.open("assets/stages/meadow/ground.png").convert("RGBA")
for y in range(0, H, g.height):
    for x in range(0, W, g.width):
        scene.paste(g, (x, y))
yy, xx = np.mgrid[0:H, 0:W]
a = np.array(scene).astype(float)
tones = rng.uniform(-4, 4, 4096)

def rounded(x0, y0, x1, y1, r):
    dx = np.maximum(np.maximum(x0 + r - xx, xx - (x1 - r)), 0)
    dy = np.maximum(np.maximum(y0 + r - yy, yy - (y1 - r)), 0)
    return np.hypot(dx, dy) - r  # < 0 inside

def pave(dist, along, across, row_h, long_, base=68):
    """Slabs inside dist <= 0 (bond along `along`), a kerb of cut stones round the edge and a soil line."""
    inner, border = dist <= -9, (dist > -9) & (dist <= 0)
    row = np.floor(across / row_h).astype(int)
    sh = along + (row % 2) * long_ / 2
    slab = np.floor(sh / long_).astype(int)
    joint = ((across % row_h) < 1.6) | ((sh % long_) < 1.6) | (np.abs(dist + 9) < 1.0) | (border & (((xx + yy) % 18) < 1.6))
    val = np.where(border, 80, base + tones[(row * 131 + slab * 17) % 4096])
    paved = inner | border
    a[paved, :3] = (val[..., None] * np.array([1.00, 0.99, 1.07]))[paved]
    a[paved & joint, :3] *= 0.76
    a[(dist > 0) & (dist <= 4), :3] *= 0.6

def mat(dist):
    """Worn rubber tiles with a stone rim (no speckle)."""
    inside = dist <= -7
    a[(dist <= 0) & ~inside, :3] = (100, 97, 106)
    a[(dist > 0) & (dist <= 4), :3] *= 0.6
    tile = rng.uniform(-5, 5, 4096)
    ix, iy = xx // 40, yy // 30
    a[inside, :3] = (np.array([80, 58, 62]) + tile[(iy * 97 + ix) % 4096][..., None])[inside]
    a[inside & (((xx % 40) < 2) | ((yy % 30) < 2)), :3] *= 0.78
    a[inside & (((xx % 40) == 2) | ((yy % 30) == 2)), :3] *= 1.10

def curve(ctrl):
    pts = []
    for i in range(len(ctrl) - 1):
        p0, p1, p2, p3 = ctrl[max(i - 1, 0)], ctrl[i], ctrl[i + 1], ctrl[min(i + 2, len(ctrl) - 1)]
        for t in np.linspace(0, 1, 60):
            pts.append(tuple(0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t * t
                                    + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t ** 3) for k in (0, 1)))
    return np.array(pts)

def walk(ctrl, half):
    pa = curve(ctrl)
    arc = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pa, axis=0).T))])
    best, along, across = np.full((H, W), 1e9), np.zeros((H, W)), np.zeros((H, W))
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
    pave(best - half, along, across + 61, 30, 44)

walk([(-60, 560), (220, 512), (480, 420), (600, 300)], 50)
walk([(660, 320), (840, 440), (1060, 620), (1340, 660)], 50)
pave(rounded(270, 190, 1010, 345, 46), xx, yy, 30, 48, 62)           # the plaza in front of the restroom
mat(rounded(70, 604, 400, 716, 30))                                 # soft play surface
scene = rgba(a)
tufts = [Image.open("assets/stages/meadow/%s.png" % n).convert("RGBA") for n in ("plant_0", "plant_2", "plant_5")]
lawn = np.array(scene)[..., :3].astype(int)
for _ in range(190):
    x, y = int(rng.integers(8, W - 30)), int(rng.integers(8, H - 24))
    px = lawn[y + 10, x + 9]
    if px[1] > px[0] + 6 and px[1] > px[2] + 4:  # on grass only
        ta = np.array(tufts[int(rng.integers(0, 3))]).astype(float)
        ta[..., :3] *= 0.7
        scene.alpha_composite(rgba(ta), (x, y))

sg = ImageDraw.Draw(kit["sign"])
w_, h_ = kit["sign"].size
sg.line([(w_ * .2, h_ * .46), (w_ * .36, h_ * .3), (w_ * .5, h_ * .38), (w_ * .66, h_ * .2), (w_ * .8, h_ * .27)], fill=(148, 104, 82), width=2)
sg.rectangle([w_ * .48, h_ * .35, w_ * .48 + 4, h_ * .35 + 4], fill=(200, 70, 62))

LAMPS = [(236, 318), (1056, 300), (905, 660)]
for x, y in LAMPS:
    scene = glow(scene, x, y - 4, 190, 115, (255, 196, 110), 0.18)
scene = glow(scene, 560, 262, 230, 90, (255, 204, 130), 0.20)     # restroom wall lamp
for wx in (537, 583, 660):
    scene = glow(scene, wx, 252, 34, 22, (255, 190, 110), 0.20)
scene = glow(scene, 838, 272, 120, 56, (130, 190, 255), 0.30)     # vending light spilling forward

def place(im, x, y, sw, sh=None, a_=115):
    shadow(scene, x, y - 3, sw, sh or max(10, sw // 4), a_)
    put(scene, im, x, y)

# back to front by feet position
place(trees[0], 96, 236, 130)
place(trees[1], 214, 150, 112)
place(trees[1].transpose(Image.FLIP_LEFT_RIGHT), 1180, 170, 112)
place(bushes[0], 290, 190, 62); place(bushes[1], 1046, 176, 54); place(bushes[0], 1240, 330, 62)
place(kit["restroom"], 560, 250, 330, 30, 130)
place(kit["vending"], 800, 262, 66)
place(kit["vending_b"], 866, 262, 66)
place(kit["bin"], 928, 268, 40)
place(kit["fountain"], 356, 272, 44)
place(kit["sign"], 970, 392, 80, 14)
place(kit["lamp"], *LAMPS[1], 34)
place(kit["lamp"], *LAMPS[0], 34)
place(kit["bicycle"], 318, 340, 92, 14)
place(kit["bench"], 420, 556, 124, 22)
place(kit["table"], 150, 434, 126, 24)
place(kit["hotdog"], 1100, 520, 140, 28)

def litter(x, y, n, spread):
    d = ImageDraw.Draw(scene)
    for _ in range(n):
        px, py = int(x + rng.normal(0, spread)), int(y + rng.normal(0, spread * 0.45))
        k = int(rng.integers(0, 3))
        if k == 0:
            d.polygon([(px, py), (px + 7, py - 3), (px + 10, py + 2), (px + 3, py + 4)], fill=(188, 186, 176), outline=(40, 36, 48))
        elif k == 1:
            d.rectangle([px, py, px + 8, py + 4], fill=(168, 70, 66), outline=(40, 36, 48)); d.point((px + 1, py + 1), fill=(230, 200, 190))
        else:
            d.line([px, py, px + 6, py - 2], fill=(202, 168, 112), width=3)

litter(1080, 546, 16, 46); litter(940, 284, 5, 16)
for dx in (-36, 30):
    shadow(scene, 232 + dx, 690, 42, 12, 80)
place(kit["swing"], 232, 702, 170, 16, 70)
for x_, y_, r_ in ((560, 130, 30), (537, 168, 26), (583, 168, 26)):
    scene = glow(scene, x_, y_, r_, r_ - 6, (255, 196, 116), 0.16)
place(trees[0].transpose(Image.FLIP_LEFT_RIGHT), 1222, 724, 130)
place(bushes[1], 620, 690, 54); place(bushes[0], 660, 712, 62)
place(kit["lamp"], *LAMPS[2], 34)
for x, y in LAMPS:
    scene = glow(scene, x, y - 166, 40, 34, (255, 200, 110), 0.34)

def monster(name, box):
    im = Image.open("assets/enemies/%s.png" % name).convert("RGBA")
    k = min(box[0] / im.width, box[1] / im.height)
    small = im.convert("RGBa").resize((round(im.width * k), round(im.height * k)), Image.BOX).convert("RGBA")
    alpha = small.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    rgb = small.convert("RGB").quantize(16, Image.MEDIANCUT, dither=Image.NONE).convert("RGBA")
    rgb.putalpha(alpha)
    return outline(rgb)

slime = monster("slime", (48, 40))
for x, y in ((742, 512), (810, 476), (796, 556)):
    place(slime, x, y, 46, 14)
ring = Image.new("RGBA", (W, H))
ImageDraw.Draw(ring).ellipse([601, 459, 655, 477], outline=(255, 70, 220, 230), width=2)
shadow(scene, 628, 468, 44, 14, 130)
scene.alpha_composite(ring)
put(scene, Image.open("assets/heroes/vixen_voss_c.png").convert("RGBA"), 628, 471)
scene.convert("RGB").save("shots/art_kit_restarea.png")

# ---- the kit on its own, with Vixen for scale ----------------------------------------------------
sheet = Image.new("RGBA", (1280, 560), (33, 46, 40, 255))
d = ImageDraw.Draw(sheet)
items = [("restroom", kit["restroom"]), ("vending x2", kit["vending"]), ("", kit["vending_b"]), ("water fountain", kit["fountain"]),
         ("hotdog cart", kit["hotdog"]), ("Vixen (scale)", Image.open("assets/heroes/vixen_voss_c.png").convert("RGBA")),
         ("swing set", kit["swing"]), ("picnic table", kit["table"]), ("map board", kit["sign"]), ("bicycle", kit["bicycle"]), ("trash can", kit["bin"])]
x, base = 30, 250
for label, im in items:
    if x + im.width > 1250:
        x, base = 60, 500
    put(sheet, im, x + im.width // 2, base)
    d.text((x + im.width // 2, base + 14), label, fill=(225, 232, 235), anchor="mm")
    x += im.width + (10 if label == "vending x2" else 44)
sheet.convert("RGB").save("shots/art_kit_sheet.png")

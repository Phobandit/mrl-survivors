"""Idle loop from ONE Comfy drawing (frame 1): breathing shifts the upper body a pixel, the tail swings from its base,
so nothing redraws itself between frames. python -I tools/char3d/idle_steady.py <frame_dir>"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1]
exec(open(os.path.join(HERE, "idle_gif.py"), encoding="utf-8").read().split("plain = [")[0])   # keyed()
from PIL import ImageFilter

# the model drew a skin window in her briefs: paint them solid knit
key = Image.open(os.path.join(src, "c1_50.png")).convert("RGB")
d = ImageDraw.Draw(key)
crop = lambda pts: [(380 + x / 4, 640 + y / 4) for x, y in pts]
white = key.getpixel(crop([(300, 290)])[0])
shade = tuple(int(c * 0.86) for c in white)
d.polygon(crop([(280, 255), (680, 255), (665, 430), (590, 505), (545, 570), (430, 570), (385, 505), (295, 430)]), fill=white)
d.line(crop([(295, 430), (385, 505), (430, 570), (545, 570), (590, 505), (665, 430)]), fill=shade, width=4)
for x in (380, 440, 500, 560):
    d.line(crop([(x + 4, 300), (x + 4, 520)]), fill=shade, width=2)
key.save(os.path.join(src, "key.png"))

full = keyed(os.path.join(src, "key.png"))
masks = {n: Image.open(os.path.join(src, "m_%s.png" % n)).convert("RGBA").getchannel("A") for n in ("tail", "body")}
box = full.getchannel("A").getbbox()
k = 128 / (box[3] - box[1])
size = (round((box[2] - box[0]) * k), 128)
small = lambda im: im.crop(box).resize(size, Image.BOX)
s = full.crop(box).convert("RGBa").resize(size, Image.BOX).convert("RGBA")
s.putalpha(s.getchannel("A").point(lambda v: 255 if v > 127 else 0))
q = s.convert("RGB").quantize(colors=40, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGBA")
q.putalpha(s.getchannel("A"))

tail3d, body3d = (small(masks[n]).point(lambda v: 255 if v > 127 else 0) for n in ("tail", "body"))
tb = tail3d.getbbox()
body3d = body3d.filter(ImageFilter.MaxFilter(3))
W0, H0 = size
tail, body = Image.new("RGBA", size), q.copy()
base = body3d.load()
xs = []
for y in range(max(0, tb[1] - 6), min(H0, tb[3] + 6)):
    for x in range(0, tb[2]):
        if q.getpixel((x, y))[3] and not base[x, y]:
            tail.putpixel((x, y), q.getpixel((x, y)))
            body.putpixel((x, y), (0, 0, 0, 0))
            xs.append(x)
tip, root = min(xs), max(xs)
waist = round((690 - box[1]) * k)                              # breathing happens above her belly button

ground = Image.open(os.path.join(HERE, "..", "..", "assets", "stages", "meadow", "ground.png")).convert("RGBA")
frames, sprites = [], []
for breath, sway in ((0, 0), (0, 1), (1, 0), (1, -1), (0, 0), (0, 1), (1, 0), (1, -1))[:4]:
    im = Image.new("RGBA", (W0, H0 + 8))
    for x in range(tip, root + 1):                             # column shear: still at the root, 3 px at the tip
        col = tail.crop((x, 0, x + 1, H0))
        im.alpha_composite(col, (x, 4 - round(3 * sway * (root - x) / (root - tip))))
    im.alpha_composite(body.crop((0, waist, W0, H0)), (0, waist + 4))
    im.alpha_composite(body.crop((0, 0, W0, waist)), (0, 4 + breath))
    im = kit.rim(im)
    sprites.append(im)
    cell = ground.crop((0, 0, 130, 146))
    cell.alpha_composite(im, ((130 - im.width) // 2, 146 - 2 - im.height))
    frames.append(cell.convert("RGB").resize((650, 730), Image.NEAREST))
frames[0].save("shots/art_vixen_idle_steady.gif", save_all=True, append_images=frames[1:], duration=240, loop=0)
sheet = Image.new("RGB", (2600, 730))
for i, f in enumerate(frames):
    sheet.paste(f, (i * 650, 0))
sheet.save(os.path.join(src, "steady.png"))
for i, im in enumerate(sprites):
    im.save(os.path.join(src, "idle_%d.png" % i))

# the game strip: all frames cropped alike, feet on the bottom row
boxes = [im.getbbox() for im in sprites]
cut = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
fw, fh = cut[2] - cut[0], cut[3] - cut[1]
strip = Image.new("RGBA", (fw * len(sprites), fh))
for i, im in enumerate(sprites):
    strip.paste(im.crop(cut), (i * fw, 0))
strip.save(os.path.join(HERE, "..", "..", "assets", "heroes", "vixen_voss_c_idle.png"))
print("strip", strip.size, "frame", (fw, fh))

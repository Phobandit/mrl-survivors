"""Side-by-side idle loop: the 3D render shrunk straight, and the Comfy redraw of it, both 128 px tall with one
crop and one palette across frames. python -I tools/char3d/idle_gif.py <frame_dir>"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
for p in (HERE, os.path.join(HERE, "..", "stage_art"), os.path.join(HERE, "..", "enemy_art", "vixen_workflow", "scripts")):
    sys.path.insert(0, p)
sys.dont_write_bytecode = True
from PIL import Image, ImageChops, ImageDraw
from cutout import _pieces
import kit

src = sys.argv[1]


def keyed(path):
    """Comfy's flat grey background (and real gaps) made transparent, keeping the whole canvas."""
    im = Image.open(path).convert("RGB")
    bg = Image.new("RGB", im.size, im.getpixel((5, 5)))
    r, g, b = ImageChops.difference(im, bg).split()
    near = ImageChops.add(ImageChops.add(r, g), b).point(lambda v: 255 if v < 34 else 0).load()
    alpha = Image.new("L", im.size, 255)
    a = alpha.load()
    w, h = im.size
    for comp in _pieces(w, h, lambda x, y: near[x, y] > 0):
        if len(comp) > 250 or any(x in (0, w - 1) or y in (0, h - 1) for x, y in comp):
            for p in comp:
                a[p] = 0
    best = max(_pieces(w, h, lambda x, y: a[x, y] > 0), key=len)
    mask = Image.new("L", im.size, 0)
    m = mask.load()
    for p in best:
        m[p] = 255
    out = im.convert("RGBA")
    out.putalpha(mask)
    return out


def shrink(frames):
    boxes = [f.getchannel("A").point(lambda v: 255 if v > 127 else 0).getbbox() for f in frames]
    box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    k = 128 / (box[3] - box[1])
    size = (round((box[2] - box[0]) * k), 128)
    out = []
    for f in frames:
        s = f.crop(box).convert("RGBa").resize(size, Image.BOX).convert("RGBA")
        s.putalpha(s.getchannel("A").point(lambda v: 255 if v > 127 else 0))
        out.append(s)
    strip = Image.new("RGB", (size[0] * len(out), 128))
    for i, s in enumerate(out):
        strip.paste(s.convert("RGB"), (i * size[0], 0))
    pal = strip.quantize(colors=40, method=Image.MEDIANCUT, dither=Image.NONE)
    for i, s in enumerate(out):
        q = s.convert("RGB").quantize(palette=pal, dither=Image.NONE).convert("RGBA")
        q.putalpha(s.getchannel("A"))
        out[i] = q
    return out


plain = [kit.rim(f) for f in shrink([Image.open(os.path.join(src, "f%d.png" % t)).convert("RGBA") for t in range(4)])]
comfy = [kit.rim(f) for f in shrink([keyed(os.path.join(src, "c%d_50.png" % t)) for t in range(4)])]
for t, f in enumerate(comfy):
    f.save(os.path.join(src, "s%d.png" % t))
ground = Image.open(os.path.join(HERE, "..", "..", "assets", "stages", "meadow", "ground.png")).convert("RGBA")
W, H, K = 130, 140, 4
frames = []
for t in range(4):
    sheet = Image.new("RGB", (W * K * 2, H * K + 28), (20, 18, 26))
    for i, (label, im) in enumerate((("1  straight 3D render", plain[t]), ("2  Comfy redraw", comfy[t]))):
        cell = ground.crop((0, 0, W, H))
        cell.alpha_composite(im, ((W - im.width) // 2, H - 6 - im.height))
        sheet.paste(cell.convert("RGB").resize((W * K, H * K), Image.NEAREST), (i * W * K, 28))
        ImageDraw.Draw(sheet).text((i * W * K + 10, 8), label, fill=(240, 242, 248))
    frames.append(sheet)
frames[0].save("shots/art_vixen_idle.gif", save_all=True, append_images=frames[1:], duration=220, loop=0)
all4 = Image.new("RGB", (frames[0].width * 2, frames[0].height * 2))
for t, f in enumerate(frames):
    all4.paste(f, ((t % 2) * f.width, (t // 2) * f.height))
all4.save(os.path.join(src, "frames.png"))

"""Park model renders -> 1:1 sprites, then current art and Blender art side by side.
python -I tools/stage_art/blender_kit_pixel.py <render_dir>"""
import sys, os, glob, contextlib, io, runpy
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, "tools/stage_art"); sys.dont_write_bytecode = True

def pixel(path, ss=4):
    a = np.array(Image.open(path).convert("RGBA")).astype(np.int64)
    h, w = a.shape[0] // ss, a.shape[1] // ss
    blocks = a.reshape(h, ss, w, ss, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, ss * ss, 4)
    solid = blocks[..., 3] > 127
    key = np.where(solid, blocks[..., 0] * 65536 + blocks[..., 1] * 256 + blocks[..., 2], -1)
    votes = np.zeros(key.shape, np.int16)
    for i in range(ss * ss):
        votes[..., i] = ((key == key[..., i:i + 1]) & solid).sum(-1) * solid[..., i]
    best = np.take_along_axis(blocks, votes.argmax(-1)[..., None, None], 2)[:, :, 0]
    cover = solid.sum(-1) >= 6
    out = np.zeros((h, w, 4), np.uint8)
    out[cover] = best[cover]
    out[cover, 3] = 255
    out[..., :3] = (out[..., :3] * np.array([0.82, 0.83, 0.90])).astype(np.uint8)
    return Image.fromarray(out)

src = sys.argv[1]
os.makedirs("tools/stage_art/sources/kit3d", exist_ok=True)
new = {}
for name in ("restroom", "vending", "bicycle", "slide", "seesaw"):
    frames = [pixel(f) for f in sorted(glob.glob(os.path.join(src, name + "_*.png")))]
    frames = [f for f in frames]
    box = None
    for f in frames:
        b = f.getbbox()
        box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    frames = [f.crop(box) for f in frames]
    for i, f in enumerate(frames):
        f.save("tools/stage_art/sources/kit3d/%s_%02d.png" % (name, i))
    new[name] = frames

with contextlib.redirect_stdout(io.StringIO()):
    g = runpy.run_path("tools/stage_art/kit_scene2.py", run_name="__main__")
old = {"restroom": g["kit"]["restroom"], "vending": g["kit"]["vending"], "bicycle": g["kit"]["bicycle"],
       "slide": g["new"]["slide"], "seesaw": g["new"]["seesaw"]}
vix = Image.open("assets/heroes/vixen_voss_c.png").convert("RGBA")

def row(name, f):
    o = old[name]
    h = max(o.height, new[name][0].height, vix.height) + 40
    im = Image.new("RGBA", (800, h), (58, 58, 68, 255))
    d = ImageDraw.Draw(im)
    for x, spr, label in ((200, o, name + ": current"), (540, new[name][f % len(new[name])], name + ": Blender")):
        d.ellipse([x - spr.width // 2, h - 22, x + spr.width // 2, h - 8], fill=(36, 34, 44, 255))
        im.alpha_composite(spr, (x - spr.width // 2, h - 14 - spr.height))
        d.text((x - 190 if x < 400 else x - 150, 4), label, fill=(235, 238, 244))
    im.alpha_composite(vix, (740 - 20, h - 14 - vix.height))
    return im

def sheet(f):
    rows = [row(n, f) for n in new]
    s = Image.new("RGBA", (800, sum(r.height for r in rows) + 4 * len(rows)), (20, 18, 26, 255))
    y = 0
    for r in rows:
        s.paste(r, (0, y)); y += r.height + 4
    return s.convert("RGB").resize((1600, s.height * 2), Image.NEAREST)

sheet(0).save("shots/art_kit3d_compare.png")
anim = [sheet(f) for f in range(8)]
crop = (0, anim[0].height - (row("seesaw", 0).height + 4) * 2, 1600, anim[0].height)
anim = [a.crop(crop) for a in anim]
anim[0].save("shots/art_kit3d_seesaw.gif", save_all=True, append_images=anim[1:], duration=130, loop=0)

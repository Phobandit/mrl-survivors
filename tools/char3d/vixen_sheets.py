"""walk_comfy.py's frames -> the two Test Lab sheets at one body height: assets/heroes/vixen_voss_c_walk.png (8 frames
per facing) and vixen_voss_c_idle8.png (4 breathing frames per facing). One row per facing, in DIRS order.
python -I tools/char3d/vixen_sheets.py <walk_render_dir> <idle_render_dir>"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
walk_dir, idle_dir = sys.argv[1], sys.argv[2]
exec(open(os.path.join(HERE, "idle_gif.py"), encoding="utf-8").read().split("plain = [")[0])   # keyed(), kit

DIRS = ("s", "se", "e", "ne", "n", "nw", "w", "sw")
BODY = 100                                                     # px from her soles to her ear tips, facing the camera
HEROES = os.path.join(HERE, "..", "..", "assets", "heroes")


def cells(src, frames):
    """Every comfy frame at game size, cropped alike with her turning axis in the middle, and the ground row."""
    full = [keyed(os.path.join(src, "c_%s_%d.png" % (d, t))) for d in DIRS for t in range(frames)]
    boxes = [f.getchannel("A").point(lambda v: 255 if v > 127 else 0).getbbox() for f in full]
    k = BODY / (boxes[0][3] - boxes[0][1])
    half = max(max(416 - b[0], b[2] - 416) for b in boxes) + round(2 / k)
    box = (416 - half, min(b[1] for b in boxes) - round(3 / k), 416 + half, max(b[3] for b in boxes) + round(2 / k))
    size = (round((box[2] - box[0]) * k), round((box[3] - box[1]) * k))
    small = []
    for f in full:
        s = f.crop(box).convert("RGBa").resize(size, Image.BOX).convert("RGBA")
        s.putalpha(s.getchannel("A").point(lambda v: 255 if v > 127 else 0))
        small.append(s)
    return small, round((boxes[0][3] - box[1]) * k)


walk, walk_feet = cells(walk_dir, 8)
idle, idle_feet = cells(idle_dir, 1)
every = Image.new("RGB", (sum(s.width for s in walk + idle), max(walk[0].height, idle[0].height)))
x = 0
for s in walk + idle:
    every.paste(s.convert("RGB"), (x, 0))
    x += s.width
pal = every.quantize(colors=40, method=Image.MEDIANCUT, dither=Image.NONE)  # one palette, so stopping changes no colour


def finish(s):
    q = s.convert("RGB").quantize(palette=pal, dither=Image.NONE).convert("RGBA")
    q.putalpha(s.getchannel("A"))
    return q


def sheet(name, rows):
    w, h = rows[0][0].size
    out = Image.new("RGBA", (w * len(rows[0]), h * 8))
    for y, row in enumerate(rows):
        for x, im in enumerate(row):
            out.paste(kit.rim(im), (x * w, y * h))
    out.save(os.path.join(HEROES, name))
    print(name, "cell", (w, h))


sheet("vixen_voss_c_walk.png", [[finish(s) for s in walk[r * 8:r * 8 + 8]] for r in range(8)])
rows = []
for s in idle:
    s = finish(s)
    waist = idle_feet - round(BODY * 0.43)
    down = s.copy()                                            # breathing out: everything above her waist sinks 1 px
    upper = s.crop((0, 0, s.width, waist))
    down.paste((0, 0, 0, 0), (0, 0, s.width, waist))
    down.alpha_composite(upper, (0, 1))
    rows.append([s, s, down, down])
sheet("vixen_voss_c_idle8.png", rows)
print("walk feet", walk_feet, "idle feet", idle_feet)

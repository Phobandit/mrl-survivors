"""walk_comfy.py's frames (and the 3D renders under them) -> game-size sprites with one scale, anchor and palette,
a strip sheet per set, a compass loop and a contact sheet. python -I tools/char3d/walk_sprites.py <render_dir>"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1]
exec(open(os.path.join(HERE, "idle_gif.py"), encoding="utf-8").read().split("plain = [")[0])   # keyed()

DIRS = ("s", "se", "e", "ne", "n", "nw", "w", "sw")
AT = {"nw": (0, 0), "n": (1, 0), "ne": (2, 0), "w": (0, 1), "e": (2, 1), "sw": (0, 2), "s": (1, 2), "se": (2, 2)}


def build(prefix, load, tag):
    full = [load(os.path.join(src, "%s%s_%d.png" % (prefix, d, t))) for d in DIRS for t in range(8)]
    boxes = [f.getchannel("A").point(lambda v: 255 if v > 127 else 0).getbbox() for f in full]
    half = max(max(416 - b[0], b[2] - 416) for b in boxes)    # keep her axis in the middle of every cell
    box = (416 - half, min(b[1] for b in boxes), 416 + half, max(b[3] for b in boxes))
    k = 128 / (boxes[0][3] - boxes[0][1])                      # south, standing height = 128 px
    size = (round((box[2] - box[0]) * k), round((box[3] - box[1]) * k))
    small = []
    for f in full:
        s = f.crop(box).convert("RGBa").resize(size, Image.BOX).convert("RGBA")
        s.putalpha(s.getchannel("A").point(lambda v: 255 if v > 127 else 0))
        small.append(s)
    every = Image.new("RGB", (size[0] * 8, size[1] * 8))
    for i, s in enumerate(small):
        every.paste(s.convert("RGB"), ((i % 8) * size[0], (i // 8) * size[1]))
    pal = every.quantize(colors=40, method=Image.MEDIANCUT, dither=Image.NONE)
    for i, s in enumerate(small):
        q = s.convert("RGB").quantize(palette=pal, dither=Image.NONE).convert("RGBA")
        q.putalpha(s.getchannel("A"))
        small[i] = kit.rim(q)
    w, h = small[0].size
    strip = Image.new("RGBA", (w * 8, h * 8))                  # one facing per row, in DIRS order
    for i, s in enumerate(small):
        strip.paste(s, ((i % 8) * w, (i // 8) * h))
    strip.save(os.path.join(src, "walk_%s.png" % tag))
    ground = Image.open(os.path.join(HERE, "..", "..", "assets", "stages", "meadow", "ground.png")).convert("RGBA")
    cw, ch, z = max(w, 130), h + 6, 3
    tile = Image.new("RGBA", (cw, ch))
    for y in range(0, ch, ground.height):
        for x in range(0, cw, ground.width):
            tile.alpha_composite(ground, (x, y))
    frames = []
    for t in range(8):
        g = Image.new("RGB", (cw * 3 * z, ch * 3 * z), (24, 36, 30))
        for n, (cx, cy) in AT.items():
            c = tile.copy()
            c.alpha_composite(small[DIRS.index(n) * 8 + t], ((cw - w) // 2, 3))
            g.paste(c.convert("RGB").resize((cw * z, ch * z), Image.NEAREST), (cx * cw * z, cy * ch * z))
        ImageDraw.Draw(g).text((cw * z + 12, ch * z + 12), tag, fill=(240, 242, 248))
        frames.append(g)
    frames[0].save("shots/art_vixen_walk8_%s.gif" % tag, save_all=True, append_images=frames[1:], duration=110, loop=0)
    sheet = Image.new("RGB", (cw * 8, ch * 8))
    for i, s in enumerate(small):
        c = tile.copy()
        c.alpha_composite(s, ((cw - w) // 2, 3))
        sheet.paste(c.convert("RGB"), ((i % 8) * cw, (i // 8) * ch))
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(os.path.join(src, "sheet_%s.png" % tag))
    print(tag, "cell", (w, h))


build("c_", keyed, "comfy")
build("", lambda p: Image.open(p).convert("RGBA"), "plain")

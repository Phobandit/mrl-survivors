"""Item renders -> assets/pickups/*.png (spin strips) and assets/shrine/*.png.  python -I tools/stage_art/items_export.py <render_dir>"""
import sys, os, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = sys.argv[1]
INK = (18, 10, 28, 255)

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
    return Image.fromarray(out)

def load(name):
    return [pixel(f) for f in sorted(glob.glob(os.path.join(SRC, name + "_[0-9][0-9].png")))]

def union(ims):
    b = [i.getbbox() for i in ims]
    return (min(x[0] for x in b), min(x[1] for x in b), max(x[2] for x in b), max(x[3] for x in b))

def rim(im, pad=1):
    big = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2))
    big.paste(im, (pad, pad))
    edge = big.getchannel("A").filter(ImageFilter.MaxFilter(3))
    out = Image.new("RGBA", big.size, INK)
    out.putalpha(edge)
    out.alpha_composite(big)
    return out

os.makedirs("assets/pickups", exist_ok=True); os.makedirs("assets/shrine", exist_ok=True)
GLOW = {"gem0": (80, 190, 255), "gem1": (80, 240, 140), "gem2": (255, 90, 110), "crystal": (255, 120, 225)}
for name, col in GLOW.items():
    frames = load(name)
    box = union(frames)
    frames = [rim(f.crop(box)) for f in frames]
    w, h = frames[0].width + 10, frames[0].height + 10
    strip = Image.new("RGBA", (w * len(frames), h))
    for k, f in enumerate(frames):
        cell = Image.new("RGBA", (w, h))
        yy, xx = np.mgrid[0:h, 0:w]
        r = np.hypot((xx - (w - 1) / 2) / (w / 2), (yy - (h - 1) / 2) / (h / 2))
        glow = np.zeros((h, w, 4), np.uint8)
        glow[..., :3] = col
        glow[..., 3] = (np.ceil(np.clip(1 - r, 0, 1) * 3) / 3 * 150).astype(np.uint8)
        cell.alpha_composite(Image.fromarray(glow))
        cell.alpha_composite(f, (5, 5))
        ImageDraw.Draw(cell).point((5 + f.width // 2 - 1, 5 + f.height // 4), fill=(255, 255, 255, 255))
        strip.paste(cell, (w * k, 0))
    strip.save("assets/pickups/%s.png" % name)
    print(name, (w, h), len(frames))

import kit
r = load("shrine")[0]
r = Image.merge("RGBA", [c.point(lambda v: min(255, int(v * 1.18))) for c in r.split()[:3]] + [r.getchannel("A")])
stone = kit.paint(r, "a mossy carved stone pillar altar on round stone steps, cracked grey stone, inanimate object", 0.3)
box = stone.getbbox()
box = (box[0] - 1, box[1] - 1, box[2] + 1, box[3] + 1)
stone = rim(stone.crop(box), 0)
stone.save("assets/shrine/stone.png")
# the rune, drawn on the pillar pixel by pixel; the game tints it with the power-up's colour
rune = Image.new("RGBA", stone.size)
d = ImageDraw.Draw(rune)
cx = stone.width // 2
cy = round(stone.height * 0.42)
for seg in ([(0, -8), (0, 8)], [(-3, -5), (3, 1)], [(3, -5), (-3, 1)]):
    d.line([(cx + x, cy + y) for x, y in seg], fill=(255, 255, 255, 255))
rune.save("assets/shrine/rune.png")
orbs = load("orb")
obox = union(orbs)
orbs = [rim(f.crop(obox)) for f in orbs]
strip = Image.new("RGBA", (orbs[0].width * len(orbs), orbs[0].height))
for k, f in enumerate(orbs):
    strip.paste(f, (orbs[0].width * k, 0))
strip.save("assets/shrine/orb.png")
print("shrine", stone.size, "orb", orbs[0].size)

# power-up signs, white, 13x13
ICONS = {"berserk": ["##.........##", "###.......###", ".###.....###.", "..###...###..", "...###.###...", "....#####....", ".....###.....", "....#####....", "...###.###...", ".#.##...##.#.", ".###.....###.", "..##.....##..", ".##.#...#.##."],
         "overclock": [".....###.....", "...##...##...", "..#...#...#..", ".#....#....#.", ".#....#....#.", "#.....#.....#", "#.....####..#", "#...........#", ".#.........#.", ".#.........#.", "..#.......#..", "...##...##...", ".....###....."],
         "swift": [".............", "##....##.....", ".##....##....", "..##....##...", "...##....##..", "....##....##.", ".....##....##", "....##....##.", "...##....##..", "..##....##...", ".##....##....", "##....##.....", "............."],
         "shield": [".###########.", "#############", "#############", "#############", "#############", "#############", ".###########.", ".###########.", "..#########..", "...#######...", "....#####....", ".....###.....", "......#......"],
         "insight": [".............", ".####...####.", "######.######", "#...##.##...#", "######.######", "#...##.##...#", "######.######", "#...##.##...#", "######.######", "######.######", ".#####.#####.", "......#......", "............."],
         "magnet": ["...#######...", ".###########.", "#############", "####.....####", "###.......###", "###.......###", "###.......###", "###.......###", "###.......###", "rrr.......rrr", "rrr.......rrr", "rrr.......rrr", "............."]}
for name, rows in ICONS.items():
    im = Image.new("RGBA", (13, 13))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != ".":
                im.putpixel((x, y), (255, 255, 255, 255) if c == "#" else (255, 92, 80, 255))
    rim(im).save("assets/shrine/icon_%s.png" % name)

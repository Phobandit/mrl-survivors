"""sprite2d.py renders -> pixel sprites (common colour per block, despeckled, ink rim, eyes set by hand)
and a comparison sheet. python -I tools/char3d/sprite2d_pixel.py <render_dir>"""
import sys, os, json
sys.path.insert(0, "tools/char3d"); sys.path.insert(0, "tools/stage_art"); sys.dont_write_bytecode = True
import numpy as np
from PIL import Image, ImageDraw
import kit
from gamesprite import despeckle

INK, IRIS, SHINE = (38, 10, 42, 255), (158, 112, 224, 255), (255, 255, 255, 255)
EYES = {92: ["KKK", "WVK"], 128: ["KKKK", "WVVK", ".VD."]}
src = sys.argv[1]


def pixel(path, ss=4):
    a = np.array(Image.open(path).convert("RGBA")).astype(np.int64)
    h, w = a.shape[0] // ss, a.shape[1] // ss
    blocks = a.reshape(h, ss, w, ss, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, ss * ss, 4)
    solid = blocks[..., 3] > 127
    key = np.where(solid, (blocks[..., 0] // 12) * 4096 + (blocks[..., 1] // 12) * 64 + blocks[..., 2] // 12, -1)
    votes = ((key[..., :, None] == key[..., None, :]) & solid[..., None, :]).sum(-1) * solid
    best = np.take_along_axis(blocks, votes.argmax(-1)[..., None, None], 2)[:, :, 0]
    cover = solid.sum(-1) >= 6
    out = np.zeros((h, w, 4), np.uint8)
    out[cover] = best[cover]
    out[cover, 3] = 255
    return Image.fromarray(out)


PAL = {"K": INK, "V": IRIS, "D": (86, 82, 108, 255), "W": SHINE, "S": (190, 188, 210, 255), "H": (240, 240, 252, 255),
       "M": (112, 34, 62, 255), "P": (232, 120, 140, 255),
       "F": (250, 240, 246, 255), "G": (222, 196, 220, 255), "N": (54, 16, 46, 255)}
# pale fur muzzle, black nose, a fox's wide smile
MUZZLE = ["...FFFFF...",
          "..FFNNNFF..",
          "..FFFNFFF..",
          ".FFFFNFFFF.",
          ".MFFFMFFFM.",
          "..MMMFMMM..",
          "..GFFFFFG..",
          "...GFFFG...",
          "....GGG...."]


def stamp(im, rows, x, y, on_body=True):
    for j, row in enumerate(rows):
        for i, c in enumerate(row):
            px, py = x - len(row) // 2 + i, y + j
            if c != "." and 0 <= px < im.width and 0 <= py < im.height and (not on_body or im.getpixel((px, py))[3]):
                im.putpixel((px, py), PAL[c])


def touch_up(im, pts, tall):
    """Eyes and smile set by hand, muzzle and thigh straps."""
    rows = EYES[tall]
    for name in ("eye_r", "eye_l"):
        x, y = pts[name]
        stamp(im, [r[::-1] if name == "eye_l" else r for r in rows], int(x), int(y) - len(rows) // 2)
    d = ImageDraw.Draw(im)
    for line in pts["straps"]:                              # one straight, taut run with its buckle
        (x0, y0), (x1, y1) = [(round(x), round(y)) for x, y in (line[-1], line[0])]
        k = 7 / max(1, y1 - y0)                              # up to the leg of her briefs
        x0, y0 = round(x0 - (x1 - x0) * k), y0 - 7
        d.line([(x0, y0), (x1, y1)], fill=INK, width=4)
        d.line([(x0, y0), (x1, y1)], fill=PAL["F"], width=2)
        bx, by = x0, y0 + 1
        d.rectangle([bx - 2, by - 2, bx + 2, by + 2], fill=INK)
        d.rectangle([bx - 1, by - 1, bx + 1, by + 1], outline=PAL["S"])
    x, y = pts["mouth"]
    stamp(im, MUZZLE, round(x), round(y) - 5)
    return im


sprites = []
for name, label in (("front", "1  facing front"), ("turned", "2  head turned")):
    im = despeckle(pixel(os.path.join(src, name + ".png")))
    im = kit.rim(touch_up(im, json.load(open(os.path.join(src, name + ".json"))), 128))
    im = im.crop(im.getbbox())
    im.save(os.path.join(src, name + "_sprite.png"))
    sprites.append((label, im))

now = Image.open("assets/heroes/vixen_voss_c.png").convert("RGBA")
sprites.insert(0, ("in the game now", now))
sprites.insert(1, ("last version", Image.open(os.path.join(src, "..", "v3_second.png")).convert("RGBA")))
ground = Image.open("assets/stages/meadow/ground.png").convert("RGBA")
W, H, K = 130, 152, 5
sheet = Image.new("RGB", (len(sprites) * W * K, H * K + 30), (20, 18, 26))
for i, (label, im) in enumerate(sprites):
    cell = ground.crop((0, 0, W, H))
    cell.alpha_composite(im, ((W - im.width) // 2, H - 8 - im.height))
    sheet.paste(cell.convert("RGB").resize((W * K, H * K), Image.NEAREST), (i * W * K, 30))
    ImageDraw.Draw(sheet).text((i * W * K + 10, 8), label, fill=(240, 242, 248))
sheet.save("shots/art_vixen_2d.png")

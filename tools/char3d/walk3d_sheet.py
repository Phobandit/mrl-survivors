"""walk3d.py renders -> a looping compass grid and a contact sheet. python -I tools/char3d/walk3d_sheet.py <render_dir>"""
import sys, os
from PIL import Image, ImageDraw
src = sys.argv[1]
W, H = 320, 400
BG = (108, 110, 122)
AT = {"nw": (0, 0), "n": (1, 0), "ne": (2, 0), "w": (0, 1), "e": (2, 1), "sw": (0, 2), "s": (1, 2), "se": (2, 2)}


def cell(name, t):
    c = Image.new("RGBA", (W, H), BG + (255,))
    c.alpha_composite(Image.open(os.path.join(src, "%s_%d.png" % (name, t))).convert("RGBA"))
    ImageDraw.Draw(c).text((8, 8), name.upper(), fill=(255, 255, 255, 255))
    return c.convert("RGB")


frames = []
for t in range(8):
    g = Image.new("RGB", (W * 3, H * 3), (84, 86, 96))
    for name, (x, y) in AT.items():
        g.paste(cell(name, t), (x * W, y * H))
    frames.append(g)
frames[0].save("shots/art_vixen_walk3d.gif", save_all=True, append_images=frames[1:], duration=110, loop=0)
sheet = Image.new("RGB", (W * 8, H * 8))
for r, name in enumerate(("s", "se", "e", "ne", "n", "nw", "w", "sw")):
    for t in range(8):
        sheet.paste(cell(name, t), (t * W, r * H))
sheet.resize((W * 5, H * 5)).save(os.path.join(src, "sheet.png"))

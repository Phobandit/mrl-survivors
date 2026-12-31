"""Hand paint on the chosen painting (heavy, seed 8803): the two straps with buckles, which the models
cannot draw, and the stray mark on her briefs. Coordinates fit that one picture only.
python tools/char3d/straps.py <full3.png> <out.png>"""
import sys
from PIL import Image, ImageDraw

src, out = sys.argv[1:3]
im = Image.open(src).convert("RGB")
small = im.resize((im.width // 4, im.height // 4), Image.NEAREST)   # draw on the painting's own pixel grid
d = ImageDraw.Draw(small)
INK, KNIT, SHADE = (40, 16, 52), (238, 234, 228), (176, 164, 196)

def q(p):
    return (p[0] / 4, p[1] / 4)

def clone(box, knit_from):
    d.polygon([q(p) for p in box], fill=small.getpixel(tuple(int(v) for v in q(knit_from))))

clone([(494, 668), (540, 668), (536, 694), (498, 694)], (480, 672))   # the mark on the briefs

for upper, lower in (([(480, 594), (470, 626), (464, 648)], [(466, 700), (452, 748), (440, 830), (438, 908)]),
                     ([(552, 594), (562, 626), (570, 648)], [(566, 700), (584, 748), (594, 830), (594, 904)])):
    for path in (upper, lower):
        d.line([q(p) for p in path], fill=INK, width=5, joint="curve")
        d.line([q(p) for p in path], fill=KNIT, width=3, joint="curve")
    x, y = q(lower[1])
    d.rectangle([x - 4, y - 2, x + 4, y + 5], fill=INK)                # buckle
    d.rectangle([x - 2, y, x + 2, y + 3], fill=SHADE)
    d.line([x - 1, y + 1, x + 1, y + 1], fill=INK)
    x, y = q(lower[-1])
    d.polygon([(x - 4, y + 2), (x + 4, y + 2), (x, y - 5)], fill=KNIT, outline=INK)   # pointed tab on the warmer
small.resize(im.size, Image.NEAREST).save(out)

"""Painted concepts for XP gems, crystal and shrine, the same way as the park objects (blockout,
img2img, detail repaint). python tools/stage_art/items_paint.py <out_dir>"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.dont_write_bytecode = True
from kit_blockout import furry, IN, BASE, INK, canvas, box
from kit_detail import textured
from PIL import Image, ImageDraw

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)

def gem(cols, hw, hh):
    def draw():
        im, d = canvas()
        cx, cy = 512, 512
        T, B, L, R = (cx, cy - hh), (cx, cy + hh), (cx - hw, cy - hh // 5), (cx + hw, cy - hh // 5)
        ML, MR = (cx - hw // 3, cy - hh // 8), (cx + hw // 2, cy - hh // 10)
        for pts, c in (((T, L, ML), cols[2]), ((T, ML, MR), cols[3]), ((T, MR, R), cols[1]),
                       ((L, B, ML), cols[1]), ((ML, B, MR), cols[2]), ((MR, B, R), cols[0])):
            d.polygon(pts, fill=c, outline=INK, width=7)
        return im
    return draw

def shrine():
    im, d = canvas()
    stone, lit, dark = (118, 112, 140), (152, 146, 176), (82, 78, 108)
    for y, w, h in ((800, 250, 80), (730, 190, 70)):  # two round steps
        d.rectangle([512 - w, y, 512 + w, y + h], fill=dark, outline=INK, width=8)
        d.ellipse([512 - w, y - 34, 512 + w, y + 34], fill=lit, outline=INK, width=8)
    d.polygon([(440, 730), (462, 400), (562, 400), (584, 730)], fill=stone, outline=INK, width=8)
    d.polygon([(410, 400), (380, 340), (644, 340), (614, 400)], fill=lit, outline=INK, width=8)
    d.ellipse([400, 306, 624, 366], fill=dark, outline=INK, width=8)  # a shallow bowl on top, under the orb
    for a, b in (((512, 470), (512, 660)), ((480, 520), (544, 580)), ((544, 520), (480, 580))):
        d.line([a, b], fill=(236, 232, 246), width=18)
    return im

ITEMS = {
    "gem0": (gem([(26, 70, 140), (46, 130, 210), (100, 196, 250), (220, 246, 255)], 170, 300), "a single small blue cut crystal shard, gemstone, faceted, glassy highlights, game item", 4),
    "gem1": (gem([(20, 100, 76), (40, 170, 110), (100, 232, 150), (222, 255, 230)], 200, 320), "a single green cut emerald crystal, gemstone, faceted, glassy highlights, game item", 4),
    "gem2": (gem([(120, 26, 60), (200, 48, 78), (250, 110, 118), (255, 226, 222)], 230, 340), "a single large red cut ruby crystal, gemstone, faceted, glassy highlights, game item", 4),
    "crystal": (gem([(120, 36, 120), (200, 70, 176), (250, 138, 220), (255, 230, 248)], 250, 350), "a single large pink magenta cut crystal, gemstone, faceted, glassy highlights, treasure", 4),
    "shrine": (shrine, "an old carved rune stone pillar altar with a shallow stone bowl on top, two round stone steps, inanimate object, architecture, cracked weathered grey stone, moss", 4),
}

for name, (draw, prompt, n) in ITEMS.items():
    if len(sys.argv) > 2 and name not in sys.argv[2:]:
        continue
    src = "mrl_item_%s.png" % name
    draw().save(os.path.join(IN, src))
    rough = furry.run(BASE + prompt, 5100 + len(name), src=src, denoise=0.6, n=n, lora=0.75, steps=30, cfg=5.0)
    for j, im in enumerate(rough):
        flat = os.path.join(OUT, "%s_flat_%d.png" % (name, j))
        im.save(flat)
        textured(flat, j + len(name)).save(os.path.join(IN, src))
        detail = furry.run(BASE.replace("clean dark outline, crisp shading, ", "crisp clusters, detailed layered shading, rich texture, muted colors, ") + prompt,
                           3300 + j, src=src, denoise=0.45 if name != "shrine" else 0.55, n=1, lora=0.75, steps=30, cfg=5.0)
        detail[0].save(os.path.join(OUT, "%s_%d.png" % (name, j)))
    print(name, flush=True)

import os, sys
S = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, S)
exec(open(S + "/style_blockout.py").read().split("furry.NEG")[0])
from PIL import Image, ImageDraw
def bench():
    im = Image.new("RGB", (1024, 1024), GREY); d = ImageDraw.Draw(im)
    iron, iron_l = (38, 36, 48), (92, 94, 118)
    lit, mid, dark = (164, 122, 94), (122, 86, 72), (76, 52, 54)
    for x in (178, 814):
        d.rectangle([x, 300, x + 32, 640], fill=iron); d.ellipse([x - 6, 278, x + 38, 318], fill=iron); d.line([x + 7, 320, x + 7, 630], fill=iron_l, width=8)
    for y in (322, 410):
        d.rounded_rectangle([150, y, 874, y + 70], 14, fill=mid); d.rectangle([160, y + 4, 864, y + 16], fill=lit); d.rectangle([160, y + 56, 864, y + 68], fill=dark)
    for i, y in enumerate((520, 560, 600)):
        d.polygon([(150 - i * 8, y), (874 + i * 8, y), (880 + i * 8, y + 32), (144 - i * 8, y + 32)], fill=lit); d.line([144 - i * 8, y + 34, 880 + i * 8, y + 34], fill=dark, width=7)
    d.rectangle([128, 640, 896, 674], fill=mid); d.rectangle([128, 662, 896, 674], fill=dark)
    for x, s in ((150, -1), (874, 1)):
        d.arc([x - 62, 470, x + 62, 610], 180, 360, fill=iron, width=30)
        d.line([x + s * 45, 520, x + s * 45, 700], fill=iron, width=32)
        d.line([x + s * 45, 690, x + s * 80, 790], fill=iron, width=32); d.line([x - s * 20, 660, x - s * 10, 770], fill=iron, width=28)
        d.ellipse([x + s * 80 - 24, 772, x + s * 80 + 24, 802], fill=iron)
    return im
def lamp():
    im = Image.open(S + "/lamp_0.png").convert("RGB").resize((832, 1216))
    return im
furry.NEG = ("worst quality, low quality, blurry, signature, text, watermark, 1girl, human, character, animal, face, eyes, scenery, ground, floor, "
             "3d, photo, cast shadow, gradient background, neon, isometric, rotated, diagonal, side view, robot, orb, crystal, stone base block")
BASE = "no humans, anime pixel art, game asset, object focus, one object centered, straight front view slightly from above, symmetrical, soft light from upper left, clean dark outline, crisp shading, simple flat grey background, "
for name, make, prompt, dn in (("bench", bench, "park bench, wooden plank backrest and seat with wood grain, ornate black cast iron armrests and curled legs", 0.5),
                               ("lamp", lamp, "ornate black cast iron victorian park street lamp post, decorative base and collar rings, warm glowing glass lantern", 0.6)):
    src = "mrl_block_%s.png" % name
    make().save(os.path.join(IN, src))
    for j, im in enumerate(furry.run(BASE + prompt, 900, src=src, denoise=dn, n=4, lora=0.75, steps=30, cfg=5.0)):
        im.save(S + "/i_%s_%d.png" % (name, j))
    make().save(S + "/i_%s_src.png" % name)
sheet = Image.new("RGB", (4 * 400, 2 * 400), GREY)
for i, k in enumerate(("bench", "lamp")):
    for j in range(4):
        t = Image.open(S + "/i_%s_%d.png" % (k, j)); t.thumbnail((400, 400)); sheet.paste(t, (j * 400, i * 400))
sheet.save(S + "/i_raw2.png")

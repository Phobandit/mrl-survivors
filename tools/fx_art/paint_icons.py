"""blender_icons.py renders -> ComfyUI repaint (ComfyUI Desktop must be open) -> night grade -> game sprites.
python -I tools/fx_art/paint_icons.py <dir> paint     repaint into <dir>/<name>_paint.png
python -I tools/fx_art/paint_icons.py <dir>           install into assets/weapons and write shots/art_icons.png"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(HERE, "..", "stage_art")); sys.dont_write_bytecode = True
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import kit

SRC = sys.argv[1]
# name -> (game width, what to tell the model). Deployables keep their old width so they sit as before.
ITEMS = {
    "pistol": (48, "police pistol with rail and lamp, magenta grip, hazard tape"),
    "shotgun": (72, "tactical breaching shotgun, wooden stock, red shells"),
    "smg": (66, "suppressed submachine gun with drum magazine, olive drab"),
    "rifle": (74, "military assault rifle with red scope, navy blue stock"),
    "launcher": (68, "heavy olive rocket launcher, hazard tape, red warhead"),
    "grenade": (36, "olive military hand grenade, hazard tape, brass pin ring"),
    "drone": (38, "small police quadcopter drone, red camera eye"),
    "turret_base": (28, "olive tripod turret mount, hazard tape"),
    "turret_head": (32, "olive twin barrel sentry gun head, red sensor"),
    "mine": (26, "olive military land mine, hazard tape, red light"),
}
STYLE = ("no humans, masterpiece, best quality, official art, professional game item illustration, anime mecha design, "
         "one object, object focus, side view, battered gunmetal, crisp cel shading, sharp specular highlights, "
         "grim dark, heavy wear, clean thick lineart, simple flat grey background, ")


def paint():
    from kit_blockout import furry, IN
    for name, (_, prompt) in ITEMS.items():
        if os.path.exists(os.path.join(SRC, name + "_paint.png")):
            continue
        im = Image.open(os.path.join(SRC, name + "_00.png")).convert("RGBA")
        im = im.crop(im.getchannel("A").getbbox())
        k = min(900 / im.width, 900 / im.height)
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        card = Image.new("RGB", (1024, 1024), (118, 120, 128))
        at = ((1024 - im.width) // 2, (1024 - im.height) // 2)
        card.paste(im, at, im)
        src = "mrl_icon_%s.png" % name
        card.save(os.path.join(IN, src))
        res = furry.run(STYLE + prompt, 7713, src=src, denoise=0.36, n=1, lora=0.3, steps=32, cfg=5.5, w=1024, h=1024)[0]
        res = res.convert("RGB").resize((1024, 1024)).crop((at[0], at[1], at[0] + im.width, at[1] + im.height)).convert("RGBA")
        res.putalpha(im.getchannel("A"))
        a = np.array(res).astype(float)
        grey = a[..., :3] @ np.array([0.2126, 0.7152, 0.0722])
        a[..., :3] = (grey[..., None] + (a[..., :3] - grey[..., None]) * 0.92) * np.array([0.94, 0.98, 1.05])
        Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(SRC, name + "_paint.png"))
        print(name, flush=True)


def sprite(name):
    im = Image.open(os.path.join(SRC, name + "_paint.png")).convert("RGBA")
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 127 else 0).getbbox())
    width = ITEMS[name][0] - 2
    size = (width, max(1, round(im.height * width / im.width)))
    s = im.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
    a = s.getchannel("A").point(lambda v: 255 if v > 127 else 0)
    s = s.convert("RGB").quantize(40, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGBA")
    s.putalpha(a)
    return kit.rim(s)


def install():
    out = Image.new("RGB", (1500, 5 * 190 + 40), (52, 56, 68))
    d = ImageDraw.Draw(out)
    font = ImageFont.load_default(22)
    d.text((140, 10), "before            after", fill=(255, 255, 255), font=font)
    d.text((890, 10), "before            after", fill=(255, 255, 255), font=font)
    for i, name in enumerate(ITEMS):
        path = os.path.join(ROOT, "assets", "weapons", name + "_c.png")
        keep = os.path.join(SRC, name + "_old.png")
        if not os.path.exists(keep):
            Image.open(path).save(keep)
        new = sprite(name)
        new.save(path)
        x, y = (i % 2) * 750, (i // 2) * 190 + 40
        d.text((x + 8, y + 80), name, fill=(255, 255, 255), font=font)
        for j, im in enumerate((Image.open(keep).convert("RGBA"), new)):
            k = 4 if max(im.size) < 40 else min(4, 290 // im.width, 180 // im.height)
            im = im.resize((im.width * k, im.height * k), Image.NEAREST)
            out.paste(im, (x + 130 + j * 310, y + (190 - im.height) // 2), im)
        print(name, new.size)
    out.save(os.path.join(ROOT, "shots", "art_icons.png"))


if len(sys.argv) > 2 and sys.argv[2] == "paint":
    paint()
else:
    install()

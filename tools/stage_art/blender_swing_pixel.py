"""Frames from blender_swing.py -> 1:1 sprites (most common colour per 4x4 block, ink rim), a comparison and a GIF.
python -I tools/stage_art/blender_swing_pixel.py <frame_dir>"""
import sys, glob, os
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, "tools/stage_art"); sys.dont_write_bytecode = True
import kit_hand

def pixel(path, ss=4):
    a = np.array(Image.open(path).convert("RGBA")).astype(np.int64)
    h, w = a.shape[0] // ss, a.shape[1] // ss
    blocks = a.reshape(h, ss, w, ss, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, ss * ss, 4)
    solid = blocks[..., 3] > 127
    key = np.where(solid, blocks[..., 0] * 65536 + blocks[..., 1] * 256 + blocks[..., 2], -1)
    votes = ((key[..., :, None] == key[..., None, :]) & solid[..., None, :]).sum(-1) * solid
    best = np.take_along_axis(blocks, votes.argmax(-1)[..., None, None], 2)[:, :, 0]
    cover = solid.sum(-1) >= 6
    out = np.zeros((h, w, 4), np.uint8)
    out[cover] = best[cover]
    out[cover, 3] = 255
    out[..., :3] = (out[..., :3] * np.array([0.82, 0.83, 0.90])).astype(np.uint8)  # same moonlight dim as the hand-drawn kit
    return Image.fromarray(out)

frames = [pixel(f) for f in sorted(glob.glob(os.path.join(sys.argv[1], "frame_*.png")))]
os.makedirs("tools/stage_art/sources/swing3d", exist_ok=True)
for i, f in enumerate(frames):
    f.save("tools/stage_art/sources/swing3d/swing_%02d.png" % i)

def mat_patch(w, h):
    im = Image.new("RGBA", (w, h), (80, 58, 62, 255))
    d = ImageDraw.Draw(im)
    for x in range(0, w, 40):
        d.line([(x, 0), (x, h)], fill=(62, 45, 48, 255), width=2)
    for y in range(0, h, 30):
        d.line([(0, y), (w, y)], fill=(62, 45, 48, 255), width=2)
    return im

def stage(sprite, label, vixen):
    s = mat_patch(330, 200)
    sh = Image.new("RGBA", s.size)
    ImageDraw.Draw(sh).ellipse([50, 158, 240, 184], fill=(8, 6, 16, 90))
    s.alpha_composite(sh)
    s.alpha_composite(sprite, (140 - sprite.width // 2, 184 - sprite.getbbox()[3]))
    s.alpha_composite(vixen, (262, 184 - vixen.height))
    ImageDraw.Draw(s).text((8, 6), label, fill=(235, 238, 244))
    return s

vixen = Image.open("assets/heroes/vixen_voss_c.png").convert("RGBA")
hand = kit_hand.swing()

def pair(f):
    c = Image.new("RGBA", (664, 200), (20, 18, 26, 255))
    c.paste(stage(hand, "hand-drawn", vixen), (0, 0))
    c.paste(stage(f, "Blender", vixen), (334, 0))
    return c.convert("RGB").resize((1328, 400), Image.NEAREST)

pair(frames[0]).save("shots/art_swing_blender.png")
anim = [pair(f) for f in frames]
anim[0].save("shots/art_swing_blender.gif", save_all=True, append_images=anim[1:], duration=110, loop=0)

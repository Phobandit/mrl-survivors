"""Repaint pass that gives the flat kit objects the trees' layered shading and texture.
python tools/stage_art/kit_detail.py <out_dir> <denoise> name [...]
Takes the current pick (sources/flat/style_<name>.png), adds volume light and material grain, and paints over it."""
import os, sys, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from kit_blockout import furry, IN, WHAT, BASE
from kit_blockout2 import WHAT2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = os.path.join(HERE, "sources")
FLAT = os.path.join(SRC, "flat")
ALL = dict(WHAT)
ALL.update(WHAT2)
ALL["vending_b"] = ALL["vending"]
ALL["bench"] = (None, "wooden park bench with backrest, iron armrests and legs, wood grain", 0.5)

def textured(path, seed):
    im = np.array(Image.open(path).convert("RGB").resize((1024, 1024))).astype(float)
    bg = im[8, 8]
    mask = Image.fromarray(((np.abs(im - bg).sum(2) > 30) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    m = np.array(mask) > 0
    ys, xs = np.nonzero(m)
    u = (np.arange(1024)[None, :] - xs.min()) / max(1, np.ptp(xs))
    v = (np.arange(1024)[:, None] - ys.min()) / max(1, np.ptp(ys))
    light = 1.22 - 0.30 * u - 0.24 * v                                   # lit from the upper left
    r = np.random.default_rng(seed)
    def noise(cell, amp):
        n = Image.fromarray((r.random((1024 // cell + 1, 1024 // cell + 1)) * 255).astype(np.uint8))
        return (np.array(n.resize((n.width * cell, n.height * cell), Image.BICUBIC))[:1024, :1024] / 255.0 - 0.5) * amp
    grain = 1 + noise(40, 0.30) + noise(12, 0.22)
    out = im.copy()
    out[m] = (im * (light * grain)[..., None])[m]
    return Image.fromarray(out.clip(0, 255).astype(np.uint8))

if __name__ == "__main__":
    out, denoise, names = sys.argv[1], float(sys.argv[2]), sys.argv[3:]
    for name in names:
        prompt = ALL[name][1]
        src = "mrl_detail_%s.png" % name
        textured(os.path.join(FLAT, "style_%s.png" % name), len(name)).save(os.path.join(IN, src))
        res = furry.run(BASE.replace("clean dark outline, crisp shading, ", "crisp clusters, detailed layered shading, rich texture, weathered, moss, muted colors, ") + prompt,
                        3300 + len(name), src=src, denoise=denoise, n=3, lora=0.75, steps=30, cfg=5.0)
        for j, im in enumerate(res):
            im.save(os.path.join(out, "%s_%d_%d.png" % (name, int(denoise * 100), j)))
        print(name, flush=True)

"""Recolour a finished enemy sprite into a variant (ember/frost/magma...). Keeps the bright red eyes.
Usage (from tools/enemy_art): python recolour.py   -> writes assets/enemies/<variant>.png and a preview sheet."""
import sys, colorsys
import numpy as np
from PIL import Image
ROOT = "C:/Users/Phoba/Documents/Godot/MRL-Survivors/assets/enemies/"
RIM = (255, 61, 242); EYE = (255, 40, 70)

def recolour(base, out, hue, keep=0.25, sat=1.0, val=1.0, tint=0.0, tint_val=1.0, lo_sat=0.18):
    """hue: target hue 0..1. keep: how much of the original hue variation survives. sat/val: multipliers.
    tint: saturation given to grey/white pixels (so white hair takes the colour). tint_val multiplies their brightness."""
    im = Image.open(ROOT + base + ".png").convert("RGBA"); a = np.array(im)
    rgb = a[..., :3].astype(float) / 255; res = rgb.copy()
    protect = (a[..., :3] == RIM).all(2) | (a[..., :3] == EYE).all(2) | (a[..., 3] == 0)
    flat = [(y, x) for y in range(a.shape[0]) for x in range(a.shape[1]) if not protect[y, x]]
    hs = []
    for y, x in flat:
        h, s, v = colorsys.rgb_to_hsv(*rgb[y, x])
        if s > 0.25 and v > 0.25: hs.append(h)
    ang = np.array(hs) * 2 * np.pi
    mean = (np.arctan2(np.sin(ang).mean(), np.cos(ang).mean()) / (2 * np.pi)) % 1.0 if len(hs) else hue
    for y, x in flat:
        h, s, v = colorsys.rgb_to_hsv(*rgb[y, x])
        if s < lo_sat:
            if tint > 0: h, s, v = hue, max(s, tint), min(1.0, v * tint_val)
            else: v = min(1.0, v * val)
        else:
            dh = ((h - mean + 0.5) % 1.0) - 0.5
            h = (hue + dh * keep) % 1.0; s = min(1.0, s * sat); v = min(1.0, v * val)
        res[y, x] = colorsys.hsv_to_rgb(h, s, v)
    a[..., :3] = np.where(protect[..., None], a[..., :3], (np.clip(res, 0, 1) * 255).astype(np.uint8))
    Image.fromarray(a, "RGBA").save(ROOT + out + ".png")

VARIANTS = {  # id: (base, kwargs)
    "ember_slime":  ("slime",    dict(hue=0.025, keep=0.15, sat=1.6, val=1.12)),
    "frost_slime":  ("slime",    dict(hue=0.55, keep=0.15, sat=0.55, val=1.2)),
    "imp":          ("bat",      dict(hue=0.06, keep=0.2, sat=1.6, val=1.25)),
    "snow_wisp":    ("bat",      dict(hue=0.55, keep=0.2, sat=0.35, val=1.6, tint=0.2, tint_val=1.8)),
    "ash_knight":   ("skeleton", dict(hue=0.06, keep=0.3, sat=0.5, val=0.65, tint=0.12, tint_val=0.6)),
    "rime_archer":  ("skeleton", dict(hue=0.57, keep=0.3, sat=1.0, val=1.0, tint=0.28, tint_val=1.0)),
    "magma_brute":  ("brute",    dict(hue=0.07, keep=0.25, sat=1.1, val=1.35)),
    "yeti":         ("brute",    dict(hue=0.56, keep=0.15, sat=0.22, val=1.75, tint=0.1, tint_val=1.0)),
    "flame_wraith": ("wraith",   dict(hue=0.07, keep=0.2, sat=1.5, val=1.3, tint=0.4, tint_val=1.1)),
    "ice_wraith":   ("wraith",   dict(hue=0.52, keep=0.2, sat=0.55, val=1.25, tint=0.15)),
}
if __name__ == "__main__":
    for vid, (base, kw) in VARIANTS.items(): recolour(base, vid, **kw)
    order = [("slime", "ember_slime", "frost_slime"), ("bat", "imp", "snow_wisp"), ("skeleton", "ash_knight", "rime_archer"), ("brute", "magma_brute", "yeti"), ("wraith", "flame_wraith", "ice_wraith")]
    sheet = Image.new("RGBA", (3 * 440, 5 * 420), (18, 22, 34, 255))
    for r, row in enumerate(order):
        for c, n in enumerate(row):
            im = Image.open(ROOT + n + ".png"); s = 3 if n in ("brute", "magma_brute", "yeti") else 4
            b = im.resize((im.width * s, im.height * s), Image.NEAREST); sheet.alpha_composite(b, (c * 440 + 10, r * 420 + 410 - b.height))
    sheet.save("C:/Users/Phoba/AppData/Local/Temp/claude/s/336917238569/scratchpad/gen/variants_preview.png")

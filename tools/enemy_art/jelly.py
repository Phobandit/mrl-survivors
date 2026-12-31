"""Recolour peach/pink skin pixels to jelly (used for the slime girl, whose generated face kept a human skin tone)."""
import numpy as np
from PIL import Image


def jelly(im, hue=0.46):
    a = np.array(im.convert("RGB")).astype(float) / 255
    mx = a.max(2); mn = a.min(2); d = mx - mn + 1e-9
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6
    s = d / (mx + 1e-9); v = mx
    skin = (h < 0.12) & (s > 0.06) & (s < 0.55) & (v > 0.5) & (r >= g) & (g >= b - 0.02)
    blush = (h > 0.9) & (s > 0.1) & (s < 0.5) & (v > 0.6)
    m = skin | blush
    h2 = np.where(m, hue, h); s2 = np.where(m, np.clip(s * 1.5 + 0.18, 0, 0.7), s)
    i = (h2 * 6).astype(int) % 6; f = h2 * 6 - np.floor(h2 * 6)
    p = v * (1 - s2); q = v * (1 - f * s2); t = v * (1 - (1 - f) * s2)
    out = np.stack([np.choose(i, [v, q, p, p, t, v]), np.choose(i, [t, v, v, q, p, p]), np.choose(i, [p, p, t, v, v, q])], -1)
    return Image.fromarray((out * 255).astype(np.uint8)), m

"""Dithers and enlarges one low-poly render. python -I bedroom_closeup.py <render.png> <out.png>"""
import sys
import numpy as np
from PIL import Image
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16
a = np.asarray(Image.open(sys.argv[1]).convert("RGB"), np.float32) / 255
h, w = a.shape[:2]
d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w, None]
Image.fromarray((np.floor(a * 31 + d).clip(0, 31) * 255 / 31).astype(np.uint8)).resize((w * 3, h * 3), Image.NEAREST).save(sys.argv[2])

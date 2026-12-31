"""Lays a chosen painting back over the front render's frame, ready to be wrapped onto the model.
python tools/char3d/projection.py <front.png (unpainted render)> <painting.png> <out.png>"""
import sys
import numpy as np
from PIL import Image

render, painting, out = sys.argv[1:4]
box = Image.open(render).getchannel("A").getbbox()
w, h = box[2] - box[0], box[3] - box[1]
k = 1100 / h                                    # the same placing paint.py used
bw = round(w * k)
at = ((832 - bw) // 2, (1216 - 1100) // 2)
art = Image.open(painting).convert("RGB").crop((at[0], at[1], at[0] + bw, at[1] + 1100)).resize((w, h), Image.NEAREST)
a = np.array(art).astype(int)
ground = np.array(Image.open(painting).convert("RGB").getpixel((8, 8))).astype(int)
alpha = (np.abs(a - ground).sum(2) > 30) * 255
rgba = Image.fromarray(np.dstack([a, alpha]).astype(np.uint8), "RGBA")
full = Image.new("RGBA", Image.open(render).size)
full.paste(rgba, box[:2])
full.save(out)

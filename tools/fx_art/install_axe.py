"""Put a picked great-axe sprite (painted by paint.py) into the game: the icon as painted, plus the held sprite,
the same pixels turned so the haft lies along +x. Prints the held sprite's grip point for greataxe.gd.
python -I tools/fx_art/install_axe.py shots/fx_axes/axe6_reaver.png"""
import os, sys
import numpy as np
from PIL import Image

ANG = 42  # the haft's angle in blender_axes.py
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "weapons")
os.makedirs(OUT, exist_ok=True)
icon = Image.open(sys.argv[1]).convert("RGBA")
icon = icon.crop(icon.getbbox())
icon.save(os.path.join(OUT, "greataxe_c.png"))
big = icon.resize((icon.width * 8, icon.height * 8), Image.NEAREST).rotate(-ANG, Image.NEAREST, expand=True)
held = Image.fromarray(np.array(big)[4::8, 4::8], "RGBA")
held = held.crop(held.getbbox())
held.save(os.path.join(OUT, "greataxe_c_held.png"))
a = np.array(held).astype(int)
red = (a[..., 3] > 0) & (a[..., 0] > 140) & (a[..., 1] < 90)  # the grip wraps sit on the haft's axis
red[:, a.shape[1] // 2:] = False
print("held size", held.size, "haft axis y", round(float(np.nonzero(red)[0].mean()), 1))

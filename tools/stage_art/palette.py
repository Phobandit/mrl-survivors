"""Draft shared palette, taken from the art already in the game: python tools/stage_art/palette.py"""
import glob
from PIL import Image

files = ["assets/heroes/vixen_voss_c.png", "assets/bosses/rime_sovereign.png", "assets/stages/meadow/ground.png",
         "assets/stages/meadow/paving.png"] + sorted(glob.glob("assets/enemies/*.png"))
pixels = []
for f in files:
    px = [p[:3] for p in Image.open(f).convert("RGBA").getdata() if p[3] > 200]
    pixels += px[::max(1, len(px) // 4000)] * (8 if "vixen" in f else 1)  # the hero's purples and magentas must survive
strip = Image.new("RGB", (len(pixels), 1))
strip.putdata(pixels)
cols = strip.quantize(48, Image.MEDIANCUT).convert("RGB").getcolors(len(pixels))
pal = sorted((c for _, c in cols), key=lambda c: 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2])
out = Image.new("RGB", (12 * 60, ((len(pal) + 11) // 12) * 60))
for i, c in enumerate(pal):
    out.paste(c, (i % 12 * 60, i // 12 * 60, i % 12 * 60 + 60, i // 12 * 60 + 60))
out.save("shots/art_palette_draft.png")
print(" ".join("#%02x%02x%02x" % c for c in pal))

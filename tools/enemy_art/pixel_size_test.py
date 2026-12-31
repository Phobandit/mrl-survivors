"""Comparison sheet: an enemy as drawn today (shrunk in game, smoothed) against one exported at its
on-screen size and drawn 1:1. python tools/enemy_art/pixel_size_test.py  -> shots/art_pixel_size_test.png"""
from PIL import Image, ImageDraw, ImageFont

# on-screen fit boxes (w, h) in game px: creature_art _extent * sprite_scale * radius
BOXES = {"slime": (48, 40), "skeleton": (64, 57), "brute": (63, 57)}
Z = 6
font = ImageFont.truetype("arial.ttf", 18)
ground = Image.open("assets/stages/meadow/ground.png").convert("RGBA")
sheet = Image.new("RGBA", (1100, 3 * 400 + 40), (20, 24, 30, 255))
d = ImageDraw.Draw(sheet)
d.text((40, 10), "TODAY: shrunk in game, smoothed", font=font, fill="white")
d.text((580, 10), "1:1: resized once, 16 colours, 1 px outline", font=font, fill="white")

def today(im, size):
    return im.convert("RGBa").resize(size, Image.BILINEAR).convert("RGBA")

def one_to_one(im, size):
    small = im.convert("RGBa").resize(size, Image.BOX).convert("RGBA")
    alpha = small.getchannel("A").point(lambda a: 255 if a > 110 else 0)
    rgb = small.convert("RGB").quantize(16, Image.MEDIANCUT, dither=Image.NONE).convert("RGBA")
    rgb.putalpha(alpha)
    out = Image.new("RGBA", (size[0] + 2, size[1] + 2))
    edge = Image.new("RGBA", size, (14, 10, 22, 255))
    edge.putalpha(alpha)
    for dx, dy in ((0, 1), (2, 1), (1, 0), (1, 2)):
        out.alpha_composite(edge, (dx, dy))
    out.alpha_composite(rgb, (1, 1))
    return out

for row, (name, (bw, bh)) in enumerate(BOXES.items()):
    im = Image.open(f"assets/enemies/{name}.png").convert("RGBA")
    k = min(bw / im.width, bh / im.height)
    size = (round(im.width * k), round(im.height * k))
    for col, make in enumerate((today, one_to_one)):
        spr = make(im, size)
        tile = ground.crop((0, 0, 80, 64)).copy()
        tile.alpha_composite(spr, ((80 - spr.width) // 2, 64 - spr.height - 2))
        sheet.alpha_composite(tile.resize((80 * Z, 64 * Z), Image.NEAREST), (40 + col * 540, 40 + row * 400))
    d.text((530, 40 + row * 400 + 180), name, font=font, fill="white", anchor="mm")
sheet.save("shots/art_pixel_size_test.png")

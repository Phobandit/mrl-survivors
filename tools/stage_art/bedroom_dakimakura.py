"""Dakimakura options (TODO 156): clothed, standing straight, plain background. ComfyUI must be running.
Writes bedroom_art/dk_tee_<n>.png (1:3, as printed) and shots/dakimakura_vixen.png."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "enemy_art", "vixen_workflow", "scripts")); sys.dont_write_bytecode = True
import furry
from PIL import Image, ImageDraw, ImageFont, ImageEnhance, ImageFilter
OUT = os.path.join(HERE, "bedroom_art")
furry.PRE = "masterpiece, best quality, newest, very aesthetic, official art, clean lineart, cel shading, "
NEG = ("nsfw, nude, naked, topless, cleavage, underwear, panties, bra, swimsuit, bikini, leotard, short shorts, micro shorts, no pants, bottomless, see-through, sexually suggestive, seductive, "
       "nipples, genitals, explicit, midriff, thighhighs, skirt, tight clothes, lying, on back, on side, bed, spread legs, blush, "
       "child, loli, shota, young, teenager, school uniform, chibi, petite, worst quality, low quality, lowres, blurry, signature, username, watermark, logo, text, "
       "white background, simple background, bad hands, extra limbs, multiple views, cropped feet, realistic, photo, 3d")
POSE = ("solo, mature female, adult woman, tall, full body, standing straight, front view, "
        "vixenvoss, anthro, female fox, furry, white fur, lavender fur, violet eyes, short muzzle, cute face, lavender hair, magenta hair tips, ahoge, "
        "dark purple paws, dark ear tips, big fluffy lavender tail with dark purple tip, ")
TAKES = [   # label, sleepwear, expression and background, seed
    ("Tee, starry sky", "gentle smile, loose oversized white crew neck t-shirt, long baggy plaid pajama pants, detailed background, starry night sky, crescent moon, soft clouds", 9101),
    ("Band tee, neon city", "wink, loose oversized faded black t-shirt, loose knee length grey sleep shorts, detailed background, night city lights through rain, pink and blue neon bokeh", 9133),
    ("Tee, pastel clouds", "happy open smile, closed eyes, loose oversized lavender t-shirt, loose striped sleep shorts, detailed background, pastel pink sky, fluffy clouds, sparkles", 9165),
    ("Tee, sakura", "soft smile, loose oversized pink t-shirt, loose dark blue sleep shorts, fuzzy socks, detailed background, cherry blossom branches, falling petals, pale sky", 9197),
    ("Moon set, shorts", "sleepy smile, loose navy short sleeved pajama shirt with yellow stars, matching loose sleep shorts, detailed background, deep blue night, fireflies, stars", 9229),
    ("Tee, autumn", "warm smile, loose oversized rust orange t-shirt, long baggy cream pajama pants, holding a mug, detailed background, falling autumn leaves, warm evening light", 9477),
]
furry.NEG, furry.LORA = NEG + ", orange fur, red fox, yellow fur, brown fur", "vixenvoss_1200.safetensors"
pics = []
for i, (label, extra, seed) in enumerate(TAKES):
    path = os.path.join(OUT, "dk_tee_%d.png" % (i + 1))
    if not os.path.exists(path):
        im = furry.run(POSE + extra, seed, lora=0.85, steps=28, cfg=5.0, n=1, w=640, h=1536)[0]
        card = Image.new("RGB", (512, 1536), im.getpixel((4, 4)))
        card.paste(im, (-64, 0))
        card.resize((256, 768), Image.LANCZOS).save(path)
    pics.append((label, Image.open(path).convert("RGB")))
    print(label, flush=True)
sheet = Image.new("RGB", (len(TAKES) * 290, 840), (22, 20, 30))
d = ImageDraw.Draw(sheet); f = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 26)
for i, (label, im) in enumerate(pics):
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 255, 767), 34, fill=255)
    sheet.paste(im, (i * 290 + 17, 14), mask)
    d.text((i * 290 + 17, 794), "S%d. %s" % (i + 1, label), font=f, fill=(255, 255, 255))
sheet.save(os.path.join(HERE, "..", "..", "shots", "dakimakura_tee.png"))

# The five kept prints are cropped closer than the takes, so her face is big enough to read in the room.
KEPT = ("starry_sky", "neon_city", "pastel_clouds", "sakura", "moon_set")   # takes 1 to 5
DEFAULT = "pastel_clouds"
GAME = os.path.join(HERE, "..", "..", "assets", "bedroom", "dakimakura")
for i, name in enumerate(KEPT):
    close = Image.open(os.path.join(OUT, "dk_tee_%d.png" % (i + 1))).convert("RGB").crop((30, 20, 226, 608))
    close = ImageEnhance.Contrast(ImageEnhance.Brightness(close).enhance(0.72)).enhance(1.15)   # the headboard lamps light it up
    small = close.filter(ImageFilter.MedianFilter(3)).resize((56, 168), Image.BOX)   # about its size on screen: no broken linework
    small.save(os.path.join(GAME, name + ".png"))
    if name == DEFAULT:
        small.save(os.path.join(OUT, "dakimakura.png"))

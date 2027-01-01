"""Desktop wallpapers in the room's look (TODO 153): 1280x720, blocky and dithered, calm on the left where the
icons sit. ComfyUI must be running. Writes assets/ui/pc/wallpapers/*.png and shots/wallpapers.png."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(HERE, "..", "enemy_art", "vixen_workflow", "scripts")); sys.dont_write_bytecode = True
import furry
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageEnhance
OUT = os.path.join(ROOT, "assets", "ui", "pc", "wallpapers")
furry.PRE = "masterpiece, best quality, newest, very aesthetic, anime background, official art, cel shading, wide shot, "
furry.NEG = ("nsfw, nude, naked, topless, cleavage, underwear, swimsuit, see-through, sexually suggestive, nipples, genitals, explicit, "
             "child, loli, shota, young, teenager, chibi, worst quality, low quality, lowres, blurry, signature, username, watermark, logo, text, "
             "bad hands, extra limbs, realistic, photo, 3d")
GRIM = "dystopian, night, muted cold blue palette, dark, rain, fog, industrial, quiet empty left side, "
ALONE = "no humans, scenery, "
WHO = "1girl, solo, mature female, adult woman, fully clothed, on the right side of the frame, "
PAPERS = {
    "towers": ALONE + "endless brutalist apartment blocks, a few lit windows, power lines, one neon sign on the right",
    "rooftop": WHO + "long coat, sitting on a rooftop ledge, back view, looking over a dark megacity",
    "train": ALONE + "empty elevated train crossing a flooded district, red signal lights",
    "window": ALONE + "view from a dark room through a rainy window onto city lights, potted plant and a sleeping black cat on the sill",
    "walker": ALONE + "giant rusted walker robot standing idle among factories on the right, red sensor, steam",
    "fox": WHO + "fox ears, pink hair, big fluffy fox tail, black jacket, trousers, under a streetlamp with an umbrella",
}
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16
os.makedirs(OUT, exist_ok=True)
sheet = Image.new("RGB", (1280, 1080))
d = ImageDraw.Draw(sheet); f = ImageFont.load_default(28)
for i, (name, prompt) in enumerate(PAPERS.items()):
    path = os.path.join(OUT, name + ".png")
    if not os.path.exists(path):
        im = furry.run(GRIM + prompt, 9400 + i * 17, lora=0.0, steps=28, cfg=5.0, n=1, w=1344, h=768)[0]
        im = ImageEnhance.Brightness(im.resize((640, 366), Image.LANCZOS).crop((0, 3, 640, 363))).enhance(0.85)
        a = np.asarray(im, np.float32) / 255
        a = np.floor(a * 24 + np.tile(BAYER, (90, 160))[..., None]).clip(0, 24) * 255 / 24
        Image.fromarray(a.astype(np.uint8)).resize((1280, 720), Image.NEAREST).save(path)
    x, y = (i % 2) * 640, (i // 2) * 360
    sheet.paste(Image.open(path).convert("RGB").resize((640, 360), Image.LANCZOS), (x, y))
    d.rectangle((x + 590, y, x + 640, y + 38), fill=(0, 0, 0)); d.text((x + 606, y + 4), str(i + 1), fill=(255, 255, 255), font=f)
    print(name, flush=True)
sheet.save(os.path.join(ROOT, "shots", "wallpapers.png"))

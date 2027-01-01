"""Original anime art for the bedroom: posters, wall scrolls, screen wallpaper and prints (ComfyUI must be running).
Every character is an invented adult, fully dressed. Writes tools/stage_art/bedroom_art/*.png and shots/bedroom_posters.png."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "enemy_art", "vixen_workflow", "scripts")); sys.dont_write_bytecode = True
import furry
from PIL import Image, ImageDraw, ImageFont
OUT = os.path.join(HERE, "bedroom_art")
furry.PRE = "masterpiece, best quality, newest, very aesthetic, anime key visual, official art, clean lineart, cel shading, vivid colors, "
furry.NEG = ("nsfw, nude, naked, topless, cleavage, underwear, panties, bra, swimsuit, bikini, see-through, sexually suggestive, nipples, genitals, explicit, "
             "child, loli, shota, young, teenager, school uniform, chibi, worst quality, low quality, lowres, blurry, signature, username, watermark, logo, text, "
             "bad hands, extra limbs, realistic, photo, 3d")
WHO = "1girl, solo, mature female, adult woman, fully clothed, "
TALL = {
    "p_knight": WHO + "silver armored knight, red cape, greatsword, dramatic sunset sky, low angle, dynamic pose",
    "p_mage": WHO + "witch, large hat, long dark coat, glowing green magic circle, night sky",
    "p_samurai": WHO + "samurai, black hair, red haori, hakama, katana, cherry blossom storm",
    "p_gunner": WHO + "gunslinger, long brown coat, goggles, twin pistols, orange explosion behind, action pose",
    "p_idol": WHO + "idol singer, pink twintails, frilled stage dress with long sleeves, microphone, stage lights, sparkles",
    "p_wolf": WHO + "wolf ears, grey hair, leather jacket, trousers, grinning, full moon, forest",
    "p_mech": "no humans, giant mecha, white and blue armor, glowing visor, beam sword, starry space, dynamic perspective",
    "p_dragon": "no humans, huge green dragon coiling through storm clouds, golden eyes, lightning",
    "p_city": "no humans, scenery, neon city street at night, rain, glowing signs without letters, deep perspective",
    "p_sky": "no humans, scenery, floating islands, huge cumulus clouds, blue summer sky, small airship",
    "p_pilot": WHO + "mecha pilot, short blue hair, full flight jacket and pilot pants, holding helmet, hangar",
    "p_miko": WHO + "shrine maiden, long black hair, white and red traditional clothes, holding brazier flame, torii gate",
}
WIDE = {
    "w_wall": "no humans, scenery, anime wallpaper, mountain town at dusk, purple and orange sky, shooting star",
    "w_mat": "no humans, anime wallpaper, giant red moon over dark ocean waves, koi fish, stylized",
    "w_side": WHO + "mage reading a floating grimoire, long robes, blue magic light, library, wide composition",
}
for i, (name, prompt) in enumerate(list(TALL.items()) + list(WIDE.items())):
    path = os.path.join(OUT, name + ".png")
    if not os.path.exists(path):
        w, h = (832, 1216) if name in TALL else (1216, 832)
        furry.run(prompt, 5100 + i * 11, lora=0.0, steps=28, cfg=5.0, n=1, w=w, h=h)[0].resize((w // 2, h // 2), Image.LANCZOS).save(path)
    print(name, flush=True)
# the dystopian set: same slots, "d_" in front
GRIM = "dystopian, dark, muted desaturated colors, heavy shadows, rain, industrial, gritty, "
DTALL = {
    "p_knight": WHO + "armored soldier, battered riot armor, tattered red cloak, greatsword, smoke, burning sky",
    "p_mage": WHO + "hacker witch, long black hooded coat, glowing green code, cables, dark alley",
    "p_samurai": WHO + "cyber samurai, black hair, long red coat, trousers, katana, neon rain",
    "p_gunner": WHO + "mercenary, gas mask around neck, long military coat, rifle, ruins, orange haze",
    "p_idol": WHO + "android singer, headset, long sleeved black stage coat, broken screens, cold blue light",
    "p_wolf": WHO + "wolf ears, grey hair, worn leather jacket, cargo pants, concrete tower blocks, full moon",
    "p_mech": "no humans, bulky industrial walker robot, rust, hazard stripes, single round red sensor, no horns, factory, steam",
    "p_dragon": "no humans, mechanical serpent dragon coiling around a smokestack, red eyes, smog",
    "p_city": "no humans, scenery, endless brutalist concrete megacity, fog, tiny lit windows, cables overhead",
    "p_sky": "no humans, scenery, huge airship searchlight over a dark city, searchlight beam, smog",
    "p_pilot": WHO + "walker pilot, short blue hair, patched flight suit, holding scratched helmet, dark hangar",
    "p_miko": WHO + "shrine maiden, long black hair, white and red robes, lantern, ruined torii, ash falling",
}
DWIDE = {
    "w_wall": "no humans, scenery, anime wallpaper, grey brutalist city under an orange smog sunset, power lines",
    "w_mat": "no humans, anime wallpaper, giant red moon over black industrial skyline",
    "w_side": WHO + "radio operator, headphones, thick jacket, dim bunker, green monitor glow, wide composition",
}
for i, (name, prompt) in enumerate(list(DTALL.items()) + list(DWIDE.items())):
    path = os.path.join(OUT, "d_" + name + ".png")
    if not os.path.exists(path):
        w, h = (832, 1216) if name in DTALL else (1216, 832)
        furry.run(GRIM + prompt, 8800 + i * 13, lora=0.0, steps=28, cfg=5.0, n=1, w=w, h=h)[0].resize((w // 2, h // 2), Image.LANCZOS).save(path)
    print("d_" + name, flush=True)
names = list(TALL) + list(WIDE)
if "--grim" in sys.argv:
    names = ["d_" + n for n in names]
sheet = Image.new("RGB", (6 * 300, 3 * 440), (18, 16, 24))
d = ImageDraw.Draw(sheet); f = ImageFont.load_default(26)
for i, name in enumerate(names):
    im = Image.open(os.path.join(OUT, name + ".png")).convert("RGB"); im.thumbnail((296, 436))
    x, y = (i % 6) * 300, (i // 6) * 440
    sheet.paste(im, (x + 2, y + 2))
    d.rectangle((x + 2, y + 2, x + 48, y + 34), fill=(0, 0, 0)); d.text((x + 8, y + 4), str(i + 1), fill=(255, 255, 255), font=f)
sheet.save(os.path.join(HERE, "..", "..", "shots", "bedroom_posters%s.png" % ("_grim" if "--grim" in sys.argv else "")))

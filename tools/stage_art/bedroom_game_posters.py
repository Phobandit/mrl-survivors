"""Posters for made-up games in the bedroom (TODO 156), in the manner of gacha key art: one character large in frame,
a signature weapon, its own colour world. All invented adults, fully dressed. ComfyUI must be running.
Writes bedroom_art/g_*.png and shots/game_posters.png. Two takes per poster; PICK says which is used."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "enemy_art", "vixen_workflow", "scripts")); sys.dont_write_bytecode = True
import furry
from PIL import Image, ImageDraw, ImageFont
OUT = os.path.join(HERE, "bedroom_art")
furry.PRE = ("masterpiece, best quality, newest, very aesthetic, official art, gacha game splash art, dynamic pose, dutch angle, "
             "intricate layered costume, flowing hair, detailed eyes, rim light, graphic design background, ")
furry.NEG = ("nsfw, nude, naked, topless, cleavage, underwear, panties, swimsuit, leotard, bodysuit, see-through, sexually suggestive, seductive, "
             "breast focus, ass focus, thigh focus, from behind, from below, upskirt, midriff, nipples, genitals, explicit, "
             "child, loli, shota, young, teenager, school uniform, chibi, petite, worst quality, low quality, lowres, blurry, signature, "
             "username, watermark, logo, text, letters, bad hands, extra limbs, extra arms, realistic, photo, 3d")
WHO = "1girl, solo, mature female, adult woman, tall, fully clothed, "
GAMES = {   # file: (title, small line, font, title colour, band colour, prompt)
    "iron_vesper": ("IRON VESPER", "SQUAD FRONTLINE", "impact.ttf", (24, 22, 28), (236, 232, 228),
        "3girls, squad, side by side, three large faces, short white haired woman with red eyes and black beret aiming huge cannon in front, "
        "blonde woman with rifle and long white coat, dark skinned woman with black ponytail and riot shield, white military coats, black trousers, flying red shell casings, pale grey background, bold red geometric shapes, ash"),
    "tideglass": ("Tideglass", "STORIES OF THE DROWNED SKY", "georgiaz.ttf", (255, 246, 214), (12, 40, 78),
        "1girl, 2boys, adventuring party, side by side, three large faces, aqua haired mage woman with tall crystal staff in the centre, tall silver haired man with long spear, "
        "red haired archer woman, ornate blue and gold long coats, trousers, swirling water ribbons, floating ice shards, bright blue sky, golden filigree, magic circle"),
    "ember_court": ("EMBER COURT", "A BLADE FOR EVERY OATH", "ariblk.ttf", (255, 196, 70), (40, 6, 8),
        "2girls, duo, back to back, black haired woman with fox ears and huge curved greatsword, white haired woman with wolf ears and twin blades, "
        "black and crimson kimono coats, hakama pants, gold armor pauldrons, sword trails of fire, paper lanterns, embers, dark red background"),
    "null_choir": ("NULL CHOIR", "SING OR BE SILENCED", "bahnschrift.ttf", (238, 226, 255), (26, 10, 46),
        "long silver hair, violet eyes, black and white nun habit coat, long sleeves, mechanical angel wings, broken neon halo, "
        "holding giant scythe made of cables, violet glow, black background, glitch shapes"),
    "rustwake": ("RUSTWAKE", "WAKE THE GIANT", "impact.ttf", (255, 170, 60), (20, 16, 14),
        "orange ponytail, welding goggles on head, heavy yellow mechanic jacket, cargo pants, huge wrench over shoulder, grinning, "
        "giant walker robot looming behind her with red eye, toxic orange smog sky, sparks"),
}
GROUP = "multiple girls, cowboy shot, close together, overlapping, every face large in the foreground, same size, mature adults, adult women, all fully clothed, "
GROUPS = ("iron_vesper", "tideglass", "ember_court")
PICK = {"null_choir": 1, "rustwake": 1}   # file: take (0 or 1)


def title(raw, name):
    word, small, face, ink, band, _ = GAMES[name]
    im = raw.copy()
    d = ImageDraw.Draw(im)
    size = 110
    font = lambda s: ImageFont.truetype("C:/Windows/Fonts/" + face, s)
    while d.textlength(word, font=font(size)) > 384:
        size -= 2
    f, s = font(size), ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 20)
    top = 640 - size - 56
    d.polygon(((0, top + 14), (416, top - 10), (416, 640), (0, 640)), fill=band)
    d.text((208 - d.textlength(word, font=f) / 2, top + 10), word, font=f, fill=ink)
    d.text((208 - d.textlength(small, font=s) / 2, 606), small, font=s, fill=ink)
    d.rectangle((0, 0, 415, 639), outline=ink if sum(ink) > 300 else band, width=8)
    return im


if __name__ == "__main__":
    sheet = Image.new("RGB", (5 * 424, 2 * 648), (18, 16, 24))
    mark = ImageDraw.Draw(sheet)
    for i, name in enumerate(GAMES):
        for take in (0, 1):
            raw = os.path.join(OUT, "g_%s_raw%d.png" % (name, take))
            if not os.path.exists(raw):
                furry.run((GROUP if name in GROUPS else WHO) + GAMES[name][5], 2100 + i * 31 + take * 977, lora=0.0, steps=30, cfg=5.5, n=1, w=832, h=1280)[0].resize((416, 640), Image.LANCZOS).save(raw)
            card = title(Image.open(raw).convert("RGB"), name)
            sheet.paste(card, (i * 424 + 4, take * 648 + 4))
            if take == PICK.get(name, 0):
                card.save(os.path.join(OUT, "g_%s.png" % name))
        print(name, flush=True)
    sheet.resize((1696, 1037), Image.LANCZOS).save(os.path.join(HERE, "..", "..", "shots", "game_posters.png"))

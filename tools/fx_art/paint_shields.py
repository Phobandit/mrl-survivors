"""blender_shields.py renders -> ComfyUI detail repaint (ComfyUI Desktop must be open) -> game-size sprites.
python -I tools/fx_art/paint_shields.py <dir> paint     repaint into <dir>/<name>_paint.png
python -I tools/fx_art/paint_shields.py <dir>           sheet shots/art_shields4.png
python -I tools/fx_art/paint_shields.py <dir> <17-20>   install one as the carried shield and the weapon icon"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(HERE, "..", "stage_art")); sys.dont_write_bytecode = True
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import kit

SRC = sys.argv[1]
NAMES = ("face", "star", "scourge", "flame")
TALL = 62                                   # game px from tip to tip
PROMPTS = {
    "face": "red mecha riot shield with gold horns, glowing yellow eyes and steel teeth",
    "star": "white enamel riot shield with a black star emblem, gold stars and a red gem",
    "scourge": "black riot shield with orange spikes and a glowing orange visor slit",
    "flame": "black riot shield with a painted flame decal, red horns and glowing cyan eyes",
}
FIRST, SHEET = 17, "art_shields4.png"
if os.path.exists(os.path.join(SRC, "wink_design_00.png")):  # blender_shields2.py: the game's own designs
    NAMES, FIRST, SHEET = ("wink", "succubus", "garter", "moon"), 21, "art_shields5.png"
    PROMPTS = {
        "wink": "black and hot pink riot shield with a sly winking fox mask emblem, a lipstick kiss mark and a heart gem",
        "succubus": "purple riot shield with bat wings, a heart shaped glass window, pink lace trim and a heart tipped devil tail",
        "garter": "black riot shield with white lace trim, crossed pink satin straps with gold buckles, a heart padlock and a ribbon bow",
        "moon": "purple riot shield with a golden crescent moon, glossy pink hearts and a cute fanged grin",
    }
if os.path.exists(os.path.join(SRC, "sweetheart_design_00.png")):  # blender_shields3.py
    FIRST, SHEET = 25, "art_shields6.png"
    PROMPTS = {
        "sweetheart": "black heart shaped shield with pink rim, white trim and a gold heart padlock",
        "collar": "purple riot shield with a black studded leather band and a gold bell",
        "cherries": "black shield with two glossy red cherries emblem and red horns",
        "kisses": "white riot shield with pink lipstick kiss marks",
        "paw": "purple shield with white lace trim and a big pink paw print emblem",
        "pierced": "red riot shield with black bat wings, a pink heart and a devil tail",
        "corset": "black riot shield laced with pink satin ribbon through gold eyelets",
        "bedroom_eyes": "purple shield painted with a cute winking face and a fang",
        "lookout": "black riot shield with a heart shaped glass window and pink straps",
        "nightfall": "red heart shaped shield with bat wings and a golden crescent moon",
        "slime": "black shield covered in dripping glossy cyan slime with a cute winking face",
        "ghost": "purple shield with a cute winking white ghost emblem",
    }
    NAMES = tuple(PROMPTS)
if os.path.exists(os.path.join(SRC, "coffin_design_00.png")):  # blender_shields4.py
    FIRST, SHEET = 37, "art_shields7.png"
    PROMPTS = {
        "coffin": "purple coffin shaped shield with a pink cross and a red heart",
        "bat": "black bat wing shaped shield with red eyes and a fanged grin",
        "kitty": "pink cat head shaped shield with a cute winking face",
        "crescent": "golden crescent moon shaped shield with a pink heart gem",
        "buckler": "round black spiked buckler with a gold ring and a red heart",
        "gem": "cut crystal gem shaped cyan shield with a gold rim and a pink heart",
        "tombstone": "grey tombstone shaped shield with a cracked pink heart and a cute winking ghost",
        "spiderweb": "black shield with a white spider web and a red heart hourglass",
        "ninetails": "black shield with a white fox mask and a fan of pink and purple fox tails",
        "rose": "black shield with a red rose emblem and thorns",
        "moth": "purple moth wing shaped shield with pink eye spots",
        "pumpkin": "orange pumpkin shaped shield with heart shaped eyes and a fanged grin",
    }
    NAMES = tuple(PROMPTS)
STYLE = ("no humans, masterpiece, best quality, official art, professional game item illustration, anime mecha design, "
         "one shield, object focus, front view, polished painted metal, crisp cel shading, sharp specular highlights, "
         "beveled edges, subtle scratches and wear, clean thick lineart, simple flat grey background, ")


RIOT = os.path.exists(os.path.join(SRC, "police_design_00.png"))   # blender_shields6.py: police and military
GRIM = RIOT or os.path.exists(os.path.join(SRC, "grim"))
if GRIM and not RIOT:  # blender_shields5.py
    FIRST, SHEET = 49, "art_shields8.png"
    NAMES = ("bat", "coffin", "kitty", "crescent", "buckler", "gem", "tombstone", "spiderweb", "rose", "pierced", "sweetheart", "succubus_design")
    base = "grim dark weathered shield, rusted iron, chipped faded paint, deep scratches, dents, grime, moss, moonlight, "
    PROMPTS = {n: base + t for n, t in zip(NAMES, (
        "bat wing shaped, glowing red eyes, fangs", "coffin shaped, faded pink cross, heart, chain", "cat head shaped, winking cat face",
        "crescent moon shaped, tarnished, hanging heart charm", "round spiked buckler, heart, chain", "cut crystal shaped, dull teal, heart",
        "tombstone shaped, cracked heart, little ghost, chain", "spider web emblem, red heart, chain", "red rose emblem, thorns",
        "bat wings, heart pierced by a devil tail, chain", "heart shaped, old padlock", "bat wings, heart shaped window, devil tail, chain"))}
    STYLE = STYLE.replace("polished painted metal, ", "battered painted metal, ").replace("subtle scratches and wear", "heavy wear")


if RIOT:
    FIRST, SHEET = 61, "art_shields9.png"
    NAMES = ("police", "lights", "swat", "olive", "ballistic", "clear", "hazard", "arch", "breacher", "k9", "juggernaut", "badge")
    base = "grim dark battered anime riot shield, heavy armor plating, bold stencil lettering, chipped paint, scratches, moonlight, "
    PROMPTS = {n: base + t for n, t in zip(NAMES, (
        "black police shield", "navy police shield with red and blue siren lights", "black tactical swat shield with lamps",
        "olive drab military shield", "grey military ballistic shield, hazard stripes", "clear polycarbonate riot shield",
        "black police shield, yellow hazard stripes", "navy arched police shield, ghost sticker", "spiked breaching ram shield",
        "black police dog unit shield, pink paw print", "massive olive juggernaut shield, red visor", "black and gold swat shield"))}


def paint():
    from kit_blockout import furry, IN
    for name in NAMES:
        if os.path.exists(os.path.join(SRC, name + "_paint.png")):
            continue
        im = Image.open(os.path.join(SRC, name + "_design_00.png")).convert("RGBA")
        card = Image.new("RGB", (832, 1216), (118, 120, 128))
        at = ((832 - im.width) // 2, (1216 - im.height) // 2)
        card.paste(im, at, im)
        src = "mrl_shield_%s.png" % name
        card.save(os.path.join(IN, src))
        res = furry.run(STYLE + PROMPTS[name], 5521, src=src, denoise=0.3 if RIOT else 0.42, n=1, lora=0.3, steps=32, cfg=5.5)[0]
        res = res.convert("RGB").resize((832, 1216)).crop((at[0], at[1], at[0] + im.width, at[1] + im.height)).convert("RGBA")
        res.putalpha(im.getchannel("A"))    # the model's own silhouette is the one that ships
        if GRIM:  # the park's night grade
            a = np.array(res).astype(float)
            grey = a[..., :3] @ np.array([0.2126, 0.7152, 0.0722])
            a[..., :3] = (grey[..., None] + (a[..., :3] - grey[..., None]) * 0.82) * np.array([0.88, 0.94, 1.06])
            res = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
        res.save(os.path.join(SRC, name + "_paint.png"))
        print(name, flush=True)


def sprite(name):
    im = Image.open(os.path.join(SRC, name + "_paint.png")).convert("RGBA")
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 127 else 0).getbbox())
    size = (round(im.width * TALL / im.height), TALL)
    s = im.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
    a = s.getchannel("A").point(lambda v: 255 if v > 127 else 0)
    s = s.convert("RGB").quantize(48, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGBA")
    s.putalpha(a)
    return kit.rim(s)


def sheet():
    ground = Image.open(os.path.join(ROOT, "assets", "stages", "meadow", "ground.png")).convert("RGBA")
    idle = Image.open(os.path.join(ROOT, "assets", "heroes", "vixen_voss_c_idle8.png")).convert("RGBA")
    her = idle.crop((0, 0, idle.width // 4, idle.height // 8))
    CW, CH, Z = 150, 130, 3
    top = 560                                # the big art above, the in-game size below
    out = Image.new("RGB", (CW * Z * 4, (top + CH * Z) * ((len(NAMES) + 3) // 4)), (70, 72, 86))
    font = ImageFont.load_default(40)
    for i, name in enumerate(NAMES):
        big = Image.open(os.path.join(SRC, name + "_paint.png")).convert("RGBA")
        big = big.crop(big.getchannel("A").point(lambda v: 255 if v > 127 else 0).getbbox())
        big.thumbnail((CW * Z - 30, top - 60), Image.LANCZOS)
        out.paste(big, ((i % 4) * CW * Z + (CW * Z - big.width) // 2, (i // 4) * (top + CH * Z) + 50), big)
        cell = Image.new("RGBA", (CW, CH))
        for y in range(0, CH, ground.height):
            for x in range(0, CW, ground.width):
                cell.alpha_composite(ground.crop((0, 0, min(ground.width, CW - x), min(ground.height, CH - y))), (x, y))
        cell.alpha_composite(her, (6, 10))
        s = sprite(name)
        cell.alpha_composite(s, (min(92, CW - s.width), 10 + 107 - 27 - s.height // 2))
        out.paste(cell.resize((CW * Z, CH * Z), Image.NEAREST).convert("RGB"), ((i % 4) * CW * Z, (i // 4) * (top + CH * Z) + top))
        ImageDraw.Draw(out).text(((i % 4) * CW * Z + 16, (i // 4) * (top + CH * Z) + 8), str(FIRST + i), fill=(255, 255, 255), font=font)
    out.save(os.path.join(ROOT, "shots", SHEET))


arg = sys.argv[2] if len(sys.argv) > 2 else ""
if arg == "paint":
    paint()
elif arg:
    s = sprite(NAMES[int(arg) - FIRST])
    for f in ("shield_c.png", "riot_shield_c.png"):
        s.save(os.path.join(ROOT, "assets", "weapons", f))
    print("installed", arg, s.size)
else:
    sheet()

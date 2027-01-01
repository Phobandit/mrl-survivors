"""Second half of the pipeline, as used for the park: 3D render -> 1:1 pixels -> ComfyUI detail repaint -> blend -> ink rim.
python -I tools/fx_art/paint.py <weapon_render_dir> <fx_render_dir> <out_dir>   (ComfyUI Desktop must already be open)"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "stage_art")); sys.dont_write_bytecode = True
import numpy as np
from PIL import Image
import kit
from kit_blockout import furry, IN, BASE
from kit_detail import textured

WPN, FX, OUT = sys.argv[1:4]
STRONG = "strong" in sys.argv[4:]  # repaint harder and keep more of it, keeping the render's brightness and colour
os.makedirs(OUT, exist_ok=True)
STYLE = "crisp clusters, detailed layered shading, rich texture, " if STRONG else "crisp clusters, detailed layered cel shading, "
WEAPONS = {
    "pistol": "a semi-automatic handgun with a silver slide and a pink grip, inanimate object, weapon",
    "shotgun": "a pump action shotgun with a wooden stock and dark steel barrels, inanimate object, weapon",
    "smg": "a compact submachine gun with a green magazine and a wire stock, inanimate object, weapon",
    "rifle": "a rifle with a blue stock, a scope and a long barrel, inanimate object, weapon",
    "launcher": "an olive green grenade launcher tube with brass bands and a red warhead, inanimate object, weapon",
    "riot_shield": "a blue police riot shield with a steel rim and a viewing slit, inanimate object",
    "greataxe": "a double bladed great axe with a wooden haft wrapped in red cloth, steel blades, inanimate object, weapon",
    "rapier": "a slender rapier sword with a gold swept hilt, inanimate object, weapon",
    "grenade": "an olive green hand grenade with a steel lever and a gold pull ring, inanimate object, weapon",
}
EFFECTS = {
    "boom0": ("a bright orange and cream starburst explosion flash, anime visual effect", 0.3),
    "boom1": ("a billowing orange fireball explosion cloud, anime visual effect", 0.42),
    "boom2": ("a billowing purple grey smoke cloud with a small orange fire inside, anime visual effect", 0.42),
    "smoke": ("a small purple grey smoke puff, anime visual effect", 0.4),
    "muzzle": ("a sharp pink energy muzzle flash, anime visual effect", 0.28),
    "blast": ("a wide orange and cream shotgun muzzle flash, anime visual effect", 0.28),
    "hit": ("a sharp pink impact star spark, anime visual effect", 0.28),
    "bolt": ("a glowing pink energy bullet streak, anime visual effect", 0.25),
    "slash": ("a crimson crescent sword slash arc, anime visual effect", 0.3),
}


def paint(sprite, prompt, denoise, name):
    k = 896 // max(sprite.size)
    big = sprite.resize((sprite.width * k, sprite.height * k), Image.NEAREST)
    at = ((1024 - big.width) // 2, (1024 - big.height) // 2)
    card = Image.new("RGB", (1024, 1024), (118, 120, 128))
    card.paste(big, at, big)
    src = "mrl_fx_%s.png" % name
    card.save(os.path.join(IN, src))
    textured(os.path.join(IN, src), 7).save(os.path.join(IN, src))
    res = furry.run(BASE.replace("clean dark outline, crisp shading, ", STYLE) + prompt, 3317, src=src, denoise=denoise, n=1, lora=0.75, steps=30, cfg=5.0)[0]
    res = res.convert("RGB").resize((1024, 1024)).crop((at[0], at[1], at[0] + big.width, at[1] + big.height))
    return res.resize(sprite.size, Image.BOX)


def finish(folder, name, prompt, denoise, mix, colours):
    raw = kit.pixel(os.path.join(folder, name + "_00.png"))
    raw = raw.crop(raw.getbbox())
    if STRONG:
        denoise, mix = min(0.6, denoise + 0.18), 0.85
    painted = paint(raw, prompt, denoise, name)
    if STRONG:  # give the repaint the render's average brightness and saturation so it does not wash out
        a = np.array(raw.getchannel("A")) > 0
        hsv, ref = np.array(painted.convert("HSV")).astype(float), np.array(raw.convert("RGB").convert("HSV")).astype(float)
        for c in (1, 2):
            hsv[..., c] = np.clip(hsv[..., c] * ref[..., c][a].mean() / max(1.0, hsv[..., c][a].mean()), 0, 255)
        painted = Image.fromarray(hsv.astype(np.uint8), "HSV").convert("RGB")
    mixed = Image.blend(raw.convert("RGB"), painted, mix)
    mixed = mixed.quantize(colours, dither=Image.Dither.NONE).convert("RGBA")
    mixed.putalpha(raw.getchannel("A"))
    kit.rim(mixed).save(os.path.join(OUT, name + ".png"))
    kit.rim(raw).save(os.path.join(OUT, name + "_render.png"))
    print(name, raw.size, flush=True)


def keep_handle(name):
    """The repaint only wins on the steel: put the render's grips, wood, gold and outline back."""
    new = np.array(Image.open(os.path.join(OUT, name + ".png")).convert("RGBA"))
    old = np.array(Image.open(os.path.join(OUT, name + "_render.png")).convert("RGBA"))
    rgb = old[..., :3].astype(int)
    warm = rgb[..., 0] > rgb[..., 2] + 12
    solid = np.pad(old[..., 3] > 0, 2)
    inside = solid.copy()
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        inside &= np.roll(solid, (dy, dx), (0, 1))
    keep = warm | (rgb.sum(-1) < 110) | ~inside[2:-2, 2:-2]
    new[keep] = old[keep]
    Image.fromarray(new, "RGBA").save(os.path.join(OUT, name + ".png"))


AXE = " great axe held with two hands, long wooden haft with red cloth grips, forged dark steel head with a polished sharp edge, inanimate object, weapon"
AXES = {
    "axe1_dane": "a broad bladed viking dane" + AXE,
    "axe2_bearded": "a bearded" + AXE,
    "axe3_double": "a double bladed fantasy" + AXE,
    "axe4_bardiche": "a bardiche with a long crescent blade," + AXE,
    "axe5_poleaxe": "a poleaxe with a back spike and top spike," + AXE,
    "axe6_reaver": "an oversized ornate fantasy" + AXE,
}
if "axes" in sys.argv[4:]:  # only the great-axe variants (renders from blender_axes.py in the weapon folder)
    for name, prompt in AXES.items():
        finish(WPN, name, prompt, 0.4, 0.6, 32)
        keep_handle(name)
    sys.exit()
for name, prompt in WEAPONS.items():
    finish(WPN, name, prompt, 0.4, 0.6, 32)
for name, (prompt, denoise) in EFFECTS.items():
    finish(FX, name, prompt, denoise, 0.55, 24)

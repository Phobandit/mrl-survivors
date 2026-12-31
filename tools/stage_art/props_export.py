"""Breakable renders -> assets/props/<prop id>.png, with the park's repaint pass.
python tools/stage_art/props_export.py <render_dir>"""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.dont_write_bytecode = True
import kit
from PIL import Image

SRC = sys.argv[1]
PROMPTS = {"crate": "a wicker picnic basket with a handle and a red checkered cloth, inanimate object",
           "urn": "a lost teal hiking backpack sitting on the ground, inanimate object",
           "cluster": "an open navy duffel bag heaped with gold coins, inanimate object"}
os.makedirs("assets/props", exist_ok=True)
for name, prompt in PROMPTS.items():
    raw = kit.pixel(os.path.join(SRC, name + "_00.png"))
    raw = raw.crop(raw.getbbox())
    # half repaint, half render: the full repaint washed out the colours that make these easy to spot
    mixed = Image.blend(raw.convert("RGB"), kit.paint(raw, prompt, 0.28).convert("RGB"), 0.45)
    mixed = mixed.quantize(32, dither=Image.Dither.NONE).convert("RGBA")
    mixed.putalpha(raw.getchannel("A"))
    kit.rim(mixed).save("assets/props/%s.png" % name)
    kit.rim(raw).save(os.path.join(SRC, name + "_unpainted.png"))
    print(name, raw.size)

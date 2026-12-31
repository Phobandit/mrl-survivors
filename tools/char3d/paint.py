"""Paints over a front render with her LoRAs and cuts it to game size. The render keeps the silhouette.
python tools/char3d/paint.py <render.png> <out_dir>   (ComfyUI Desktop open)"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "enemy_art", "vixen_workflow", "scripts")); sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "stage_art"))
import furry
from PIL import Image, ImageFilter

IN = r"E:/Comfy-Desktop/ComfyUI-Shared/input"
src, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)
render = Image.open(src).convert("RGBA")
render = render.crop(render.getbbox())
k = 1100 / render.height
big = render.resize((round(render.width * k), 1100), Image.LANCZOS)
at = ((832 - big.width) // 2, (1216 - big.height) // 2)
card = Image.new("RGB", (832, 1216), (128, 130, 138))
card.paste(big, at, big)
card.save(os.path.join(IN, "mrl_vixen_paint.png"))

PROMPT = ("pixel art, xlyphon_style, vixenvoss, vixenface, solo, full body, anthro fox girl, adult woman, short muzzle, violet eyes, sly smile, lavender hair with magenta tips, ahoge, "
          "fluffy fur, big fluffy tail, open cropped black leather jacket, white knit top, black chest strap, white knit panties, white cable-knit leg warmers, holding pistol, "
          "clean dark outline, detailed layered shading, simple grey background")
NEG = furry.NEG.replace("background, ", "") + ", nsfw, nude, nipples, chibi, 3d, photo, red eyes, long muzzle, extra limbs, text"

def graph(denoise, seed):
    return {
        "ckpt": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": furry.CKPT}},
        "l1": {"class_type": "LoraLoader", "inputs": {"model": ["ckpt", 0], "clip": ["ckpt", 1], "lora_name": furry.LORA, "strength_model": 0.7, "strength_clip": 0.7}},
        "l2": {"class_type": "LoraLoader", "inputs": {"model": ["l1", 0], "clip": ["l1", 1], "lora_name": "vixenvoss_1200.safetensors", "strength_model": 0.8, "strength_clip": 0.8}},
        "l3": {"class_type": "LoraLoader", "inputs": {"model": ["l2", 0], "clip": ["l2", 1], "lora_name": "vixenface.safetensors", "strength_model": 0.5, "strength_clip": 0.5}},
        "skip": {"class_type": "CLIPSetLastLayer", "inputs": {"clip": ["l3", 1], "stop_at_clip_layer": -2}},
        "pos": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["skip", 0], "text": PROMPT}},
        "neg": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["skip", 0], "text": NEG}},
        "img": {"class_type": "LoadImage", "inputs": {"image": "mrl_vixen_paint.png"}},
        "lat": {"class_type": "VAEEncode", "inputs": {"pixels": ["img", 0], "vae": ["ckpt", 2]}},
        "ks": {"class_type": "KSampler", "inputs": {"model": ["l3", 0], "positive": ["pos", 0], "negative": ["neg", 0], "latent_image": ["lat", 0], "seed": seed, "steps": 30,
                                                    "cfg": 5.0, "sampler_name": "euler_ancestral", "scheduler": "normal", "denoise": denoise}},
        "dec": {"class_type": "VAEDecode", "inputs": {"samples": ["ks", 0], "vae": ["ckpt", 2]}},
        "save": {"class_type": "SaveImage", "inputs": {"images": ["dec", 0], "filename_prefix": "mrl/vixen_paint"}},
    }

import json, time, urllib.request, io, urllib.parse
def run(g):
    req = urllib.request.Request("http://127.0.0.1:8188/prompt", data=json.dumps({"prompt": g}).encode(), headers={"Content-Type": "application/json"})
    pid = json.load(urllib.request.urlopen(req, timeout=60))["prompt_id"]
    while True:
        h = json.load(urllib.request.urlopen("http://127.0.0.1:8188/history/" + pid, timeout=60))
        if pid in h:
            break
        time.sleep(3)
    im = h[pid]["outputs"]["save"]["images"][0]
    return Image.open(io.BytesIO(urllib.request.urlopen("http://127.0.0.1:8188/view?" + urllib.parse.urlencode(im), timeout=60).read())).convert("RGB")

def sprite(rgb, height=96):
    """Cut the painting back to the render's outline and shrink it to game size."""
    crop = rgb.crop((at[0], at[1], at[0] + big.width, at[1] + big.height))
    w = round(big.width * height / big.height)
    small = crop.resize((w, height), Image.LANCZOS).quantize(40, dither=Image.Dither.NONE).convert("RGBA")
    a = big.getchannel("A").resize((w, height), Image.BOX).point(lambda v: 255 if v > 110 else 0)
    small.putalpha(a)
    rim = Image.new("RGBA", (w + 2, height + 2))
    rim.paste(small, (1, 1))
    edge = Image.new("RGBA", rim.size, (18, 10, 28, 255))
    edge.putalpha(rim.getchannel("A").filter(ImageFilter.MaxFilter(3)))
    edge.alpha_composite(rim)
    return edge

sprite(card).save(os.path.join(out, "p0.png"))   # the unpainted render, for comparison
for i, denoise in enumerate((0.32, 0.45, 0.56), 1):
    im = run(graph(denoise, 8800 + i))
    im.save(os.path.join(out, "full%d.png" % i))
    sprite(im).save(os.path.join(out, "p%d.png" % i))
    print(i, denoise, flush=True)

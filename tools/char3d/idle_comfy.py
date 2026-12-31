"""idle3d.py frames -> Comfy: img2img over each render with the openpose skeleton, the Vixen character and face LoRAs,
then the head redrawn large (the two-pass graph in enemy_art/vixen_workflow/scripts/wf.py). ComfyUI Desktop must be open.
python tools/char3d/idle_comfy.py <frame_dir> <denoise> <frame numbers...>"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "enemy_art", "vixen_workflow", "scripts")); sys.dont_write_bytecode = True
from PIL import Image
import wf
from pose import draw_pose

src, denoise, frames = sys.argv[1], float(sys.argv[2]), [int(a) for a in sys.argv[3:]]
load = lambda t: {int(k): tuple(v) for k, v in json.load(open(os.path.join(src, "f%d.json" % t))).items()}
first = load(0)                                               # one head box for every frame, so the paste never jumps
for t in frames:
    render = Image.open(os.path.join(src, "f%d.png" % t)).convert("RGBA")
    flat = Image.new("RGBA", render.size, (128, 128, 134, 255))
    flat.alpha_composite(render)
    flat.convert("RGB").save(wf.IN + "mrl_idle_src%d.png" % t)
    draw_pose(load(t)).save(wf.IN + "mrl_idle_pose%d.png" % t)
    g = wf.graph("mrl_idle_pose%d.png" % t, "standing, relaxed pose, one hand on hip, holding a pistol up", first,
                 seed=7100, n=1, head_denoise=min(0.55, denoise), prefix="mrl_idle")
    g["src"] = {"class_type": "LoadImage", "inputs": {"image": "mrl_idle_src%d.png" % t}}
    g["latent"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["src", 0], "vae": ["ckpt", 2]}}
    g["sample"]["inputs"]["denoise"] = denoise
    wf.run(g)[0].save(os.path.join(src, "c%d_%d.png" % (t, round(denoise * 100))))
    print("frame", t, "done", flush=True)

"""walk3d.py's comfy renders -> redrawn by ComfyUI with the Vixen LoRAs (as idle_comfy.py, with a prompt per facing;
back views skip the face). python tools/char3d/walk_comfy.py <render_dir> <facing:frame> ...   (ComfyUI must be open)"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "enemy_art", "vixen_workflow", "scripts")); sys.dont_write_bytecode = True
from PIL import Image
import wf
from pose import draw_pose

src, DENOISE = sys.argv[1], 0.5
BACK = ("n", "ne", "nw")
VIEW = {"s": "front view, looking at viewer", "se": "three-quarter view", "sw": "three-quarter view",
        "e": "from side, profile", "w": "from side, profile", "n": "from behind, back view, facing away",
        "ne": "from behind, three-quarter back view, facing away", "nw": "from behind, three-quarter back view, facing away"}
BACK_CHAR = "vixenvoss, anthro fox girl, adult woman, black fox ears, long lavender hair with magenta tips, pale lavender fur, big fluffy tail, "
BACK_OUTFIT = ("cropped black leather jacket, white cable-knit top, full coverage white knit panties, "
               "long white ribbed knit leg warmers, bare furry thighs, dark purple paws")
NEG = ", cutout panties, open panties, crotchless, see-through, thong, ass focus"
load = lambda n: {int(k): tuple(v) for k, v in json.load(open(os.path.join(src, n + ".json"))).items()}

for job in sys.argv[2:]:
    face, t = job.split(":")
    name = "%s_%s" % (face, t)
    render = Image.open(os.path.join(src, name + ".png")).convert("RGBA")
    flat = Image.new("RGBA", render.size, (128, 128, 134, 255))
    flat.alpha_composite(render)
    flat.convert("RGB").save(wf.IN + "mrl_walk_src.png")
    draw_pose(load(name)).save(wf.IN + "mrl_walk_pose.png")
    back = face in BACK
    first = load(face + "_0")
    if back:                                                    # the head box is only used by the face pass
        first[0] = first[1]
    action = "%s, %s, holding a pistol" % (os.environ.get("POSE", "walking"), VIEW[face])
    g = wf.graph("mrl_walk_pose.png", action, first, seed=7100, n=1, face=0.0 if back else 0.5,
                 head_denoise=DENOISE, prefix="mrl_walk")
    if back:
        g["prompt"]["inputs"]["text"] = wf.PRE + BACK_CHAR + BACK_OUTFIT + ", " + action + ", " + wf.STYLE
        g["save"]["inputs"]["images"] = ["body_img", 0]
    elif face != "s":
        g["h_prompt"]["inputs"]["text"] = wf.PRE + wf.HEAD + ", " + VIEW[face]
    g["negative"]["inputs"]["text"] += NEG
    # the LoadImage nodes are keyed on the file's contents, so reusing one name per run is safe
    g["src"] = {"class_type": "LoadImage", "inputs": {"image": "mrl_walk_src.png"}}
    g["latent"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["src", 0], "vae": ["ckpt", 2]}}
    g["sample"]["inputs"]["denoise"] = DENOISE
    wf.run(g)[0].save(os.path.join(src, "c_%s.png" % name))
    print(name, flush=True)

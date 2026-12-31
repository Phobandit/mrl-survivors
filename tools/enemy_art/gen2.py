import json, time, io, sys
sys.path.insert(0,'.')
import gen
from gen import post, get
from PIL import Image
NEG="blurry, distorted, malformed, text, watermark, multiple characters, cropped, background scenery, ground shadow, 3d render, photo, realistic, gradient background"
def wf(prompt, seed, n=4, weight=0.7, size=768, wtype="style transfer", h=None):
    d={
     "4":{"class_type":"CheckpointLoaderSimple","inputs":{"ckpt_name":"AziibPixelMix.safetensors"}},
     "3":{"class_type":"CLIPSetLastLayer","inputs":{"clip":["4",1],"stop_at_clip_layer":-2}},
     "20":{"class_type":"IPAdapterModelLoader","inputs":{"ipadapter_file":"ip-adapter_sdxl_vit-h.safetensors"}},
     "21":{"class_type":"CLIPVisionLoader","inputs":{"clip_name":"CLIP-ViT-H-14-laion2B-s32B-b79K.safetensors"}},
     "22":{"class_type":"LoadImage","inputs":{"image":"mrl_style_vixen.png"}},
     "23":{"class_type":"IPAdapterAdvanced","inputs":{"model":["4",0],"ipadapter":["20",0],"image":["22",0],"clip_vision":["21",0],"weight":weight,"weight_type":wtype,"combine_embeds":"concat","start_at":0.0,"end_at":1.0,"embeds_scaling":"V only"}},
     "13":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":prompt}},
     "14":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":NEG}},
     "5":{"class_type":"EmptyLatentImage","inputs":{"width":size,"height":h or size,"batch_size":n}},
     "6":{"class_type":"KSampler","inputs":{"model":["23",0],"positive":["13",0],"negative":["14",0],"latent_image":["5",0],"seed":seed,"steps":4,"cfg":2,"sampler_name":"dpmpp_sde","scheduler":"normal","denoise":1}},
     "7":{"class_type":"VAEDecode","inputs":{"samples":["6",0],"vae":["4",2]}},
     "11":{"class_type":"SaveImage","inputs":{"images":["7",0],"filename_prefix":"mrl_v2"}},
    }
    if weight <= 0:  # no style reference: plain checkpoint
        for k in ("20","21","22","23"): d.pop(k)
        d["6"]["inputs"]["model"]=["4",0]
    return d
def run(prompt, seed, **kw):
    pid=post("/prompt",{"prompt":wf(prompt,seed,**kw)})["prompt_id"]
    while True:
        h=json.loads(get("/history/"+pid))
        if pid in h: break
        time.sleep(1)
    if h[pid]["status"]["status_str"]!="success": print(json.dumps(h[pid]["status"])[:800]); raise SystemExit
    return [Image.open(io.BytesIO(get("/view?filename=%s&subfolder=%s&type=%s"%(i["filename"],i["subfolder"],i["type"])))).convert("RGB") for i in h[pid]["outputs"]["11"]["images"]]
BASE="pixel art, chibi, big glossy eyes with white sparkle, dark plum outline, two-tone cel shading, hue-shifted shadows, full body, single creature, centered, plain white background, "
if __name__=="__main__":
    desc="skeleton imp, round skull, glowing red eyes, small dark tattered robe, flame hair"
    tests=[("w50",0.5,"style transfer"),("w80",0.8,"style transfer"),("comp",0.7,"style and composition")]
    sheet=Image.new("RGB",(4*256,3*256))
    for r,(n,w,t) in enumerate(tests):
        ims=run(BASE+desc,2001,weight=w,wtype=t)
        for i,im in enumerate(ims): sheet.paste(im.resize((256,256)),(i*256,r*256))
        print(n,flush=True)
    sheet.save("v2_test.png")


def lora_run(prompt, seed, ckpt="AziibPixelMix.safetensors", lstr=0.8, steps=4, cfg=2, sampler="dpmpp_sde", sched="normal", n=4, size=512, h=768):
    """Checkpoint + Pixel Art XL LoRA, no style reference."""
    w=wf(prompt,seed,n=n,weight=0,size=size,h=h)
    w["4"]["inputs"]["ckpt_name"]=ckpt
    w["30"]={"class_type":"LoraLoader","inputs":{"model":["4",0],"clip":["4",1],"lora_name":"pixel-art-xl.safetensors","strength_model":lstr,"strength_clip":lstr}}
    w["3"]["inputs"]["clip"]=["30",1]
    w["6"]["inputs"].update({"model":["30",0],"steps":steps,"cfg":cfg,"sampler_name":sampler,"scheduler":sched})
    pid=post("/prompt",{"prompt":w})["prompt_id"]
    while True:
        hh=json.loads(get("/history/"+pid))
        if pid in hh: break
        time.sleep(1)
    if hh[pid]["status"]["status_str"]!="success": print(json.dumps(hh[pid]["status"])[:900]); raise SystemExit
    return [Image.open(io.BytesIO(get("/view?filename=%s&subfolder=%s&type=%s"%(i["filename"],i["subfolder"],i["type"])))).convert("RGB") for i in hh[pid]["outputs"]["11"]["images"]]


def inpaint(prompt, seed, src_name, mask_name, denoise=0.8, steps=8, n=4, cfg=3):
    """Redraw only the white area of `mask_name` (both files must be in ComfyUI's input folder, same size as the source)."""
    w=wf(prompt,seed,n=1,weight=0,size=512,h=512)
    for k in ("5",): w.pop(k)
    w["30"]={"class_type":"LoraLoader","inputs":{"model":["4",0],"clip":["4",1],"lora_name":"pixel-art-xl.safetensors","strength_model":0.8,"strength_clip":0.8}}
    w["3"]["inputs"]["clip"]=["30",1]
    w["40"]={"class_type":"LoadImage","inputs":{"image":src_name}}
    w["41"]={"class_type":"LoadImageMask","inputs":{"image":mask_name,"channel":"red"}}
    w["42"]={"class_type":"VAEEncode","inputs":{"pixels":["40",0],"vae":["4",2]}}
    w["43"]={"class_type":"SetLatentNoiseMask","inputs":{"samples":["42",0],"mask":["41",0]}}
    w["44"]={"class_type":"RepeatLatentBatch","inputs":{"samples":["43",0],"amount":n}}
    w["6"]["inputs"].update({"model":["30",0],"latent_image":["44",0],"seed":seed,"steps":steps,"cfg":cfg,"sampler_name":"dpmpp_sde","scheduler":"normal","denoise":denoise})
    pid=post("/prompt",{"prompt":w})["prompt_id"]
    while True:
        hh=json.loads(get("/history/"+pid))
        if pid in hh: break
        time.sleep(1)
    if hh[pid]["status"]["status_str"]!="success": print(json.dumps(hh[pid]["status"])[:900]); raise SystemExit
    return [Image.open(io.BytesIO(get("/view?filename=%s&subfolder=%s&type=%s"%(i["filename"],i["subfolder"],i["type"])))).convert("RGB") for i in hh[pid]["outputs"]["11"]["images"]]

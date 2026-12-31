"""Furry workflow: Indigo Void Furry Fused XL (NoobAI) + xlyphon pixel LoRA. img2img or txt2img at 832x1216."""
import json,time,io,sys
import os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..'))  # tools/enemy_art/gen.py
from gen import post,get
from PIL import Image
CKPT="IVFurryF_NoobAI_V035-fp16.safetensors"
LORA="[Ilu] xlyphon_pixel_art_15ep (s1, xlyphon_style, pixel art).safetensors"
PRE="xlyphon_style, pixel art, masterpiece, best quality, newest, very aesthetic, "
NEG=("human, human skin, human ears, shiny skin, worst quality, low quality, lowres, blurry, signature, username, logo, text, watermark, bad hands, mutated hands, "
     "nsfw, nude, naked, topless, nipples, areola, genitals, explicit, see-through, child, loli, shota, young, chibi, big head, multiple girls, 2girls, "
     "extra limbs, background, ground shadow, floor, 3d, realistic, photo")
def run(prompt,seed,src=None,mask=None,denoise=0.7,n=4,lora=0.9,steps=28,cfg=4.5,sampler="euler_ancestral",w=832,h=1216,neg_extra=""):
    g={"4":{"class_type":"CheckpointLoaderSimple","inputs":{"ckpt_name":CKPT}},
       "30":{"class_type":"LoraLoader","inputs":{"model":["4",0],"clip":["4",1],"lora_name":LORA,"strength_model":lora,"strength_clip":lora}},
       "3":{"class_type":"CLIPSetLastLayer","inputs":{"clip":["30",1],"stop_at_clip_layer":-2}},
       "13":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":PRE+prompt}},
       "14":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":NEG+neg_extra}}}
    if src:
        g["40"]={"class_type":"LoadImage","inputs":{"image":src}}
        g["42"]={"class_type":"VAEEncode","inputs":{"pixels":["40",0],"vae":["4",2]}}
        if mask:
            g["41"]={"class_type":"LoadImageMask","inputs":{"image":mask,"channel":"red"}}
            g["43"]={"class_type":"SetLatentNoiseMask","inputs":{"samples":["42",0],"mask":["41",0]}}
            g["44"]={"class_type":"RepeatLatentBatch","inputs":{"samples":["43",0],"amount":n}}
        else:
            g["44"]={"class_type":"RepeatLatentBatch","inputs":{"samples":["42",0],"amount":n}}
        lat=["44",0]
    else:
        g["5"]={"class_type":"EmptyLatentImage","inputs":{"width":w,"height":h,"batch_size":n}}; lat=["5",0]; denoise=1
    g["6"]={"class_type":"KSampler","inputs":{"model":["30",0],"positive":["13",0],"negative":["14",0],"latent_image":lat,"seed":seed,"steps":steps,"cfg":cfg,"sampler_name":sampler,"scheduler":"normal","denoise":denoise}}
    g["7"]={"class_type":"VAEDecode","inputs":{"samples":["6",0],"vae":["4",2]}}
    g["11"]={"class_type":"SaveImage","inputs":{"images":["7",0],"filename_prefix":"mrl_furry"}}
    pid=post("/prompt",{"prompt":g})["prompt_id"]
    while True:
        hh=json.loads(get("/history/"+pid))
        if pid in hh: break
        time.sleep(1)
    if hh[pid]["status"]["status_str"]!="success": print(json.dumps(hh[pid]["status"])[:1200]); raise SystemExit
    return [Image.open(io.BytesIO(get("/view?filename=%s&subfolder=%s&type=%s"%(i["filename"],i["subfolder"],i["type"])))).convert("RGB") for i in hh[pid]["outputs"]["11"]["images"]]

def run_ref(prompt,seed,refs,src=None,denoise=0.6,n=4,lora=0.9,steps=28,cfg=4.5,sampler="euler_ancestral",w=832,h=1216,neg_extra="",mask=None):
    """Like run(), with IPAdapter reference images: refs=[(image_name, weight, weight_type), ...]"""
    g={"4":{"class_type":"CheckpointLoaderSimple","inputs":{"ckpt_name":CKPT}},
       "30":{"class_type":"LoraLoader","inputs":{"model":["4",0],"clip":["4",1],"lora_name":LORA,"strength_model":lora,"strength_clip":lora}},
       "3":{"class_type":"CLIPSetLastLayer","inputs":{"clip":["30",1],"stop_at_clip_layer":-2}},
       "13":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":PRE+prompt}},
       "14":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":NEG+neg_extra}},
       "20":{"class_type":"IPAdapterModelLoader","inputs":{"ipadapter_file":"ip-adapter_sdxl_vit-h.safetensors"}},
       "21":{"class_type":"CLIPVisionLoader","inputs":{"clip_name":"CLIP-ViT-H-14-laion2B-s32B-b79K.safetensors"}}}
    prev=["30",0]
    for i,(img,wt,wtype) in enumerate(refs):
        g[f"r{i}"]={"class_type":"LoadImage","inputs":{"image":img}}
        g[f"a{i}"]={"class_type":"IPAdapterAdvanced","inputs":{"model":prev,"ipadapter":["20",0],"image":[f"r{i}",0],"clip_vision":["21",0],"weight":wt,"weight_type":wtype,"combine_embeds":"concat","start_at":0.0,"end_at":1.0,"embeds_scaling":"V only"}}
        prev=[f"a{i}",0]
    if src:
        g["40"]={"class_type":"LoadImage","inputs":{"image":src}}
        g["42"]={"class_type":"VAEEncode","inputs":{"pixels":["40",0],"vae":["4",2]}}
        if mask:
            g["41"]={"class_type":"LoadImageMask","inputs":{"image":mask,"channel":"red"}}
            g["43"]={"class_type":"SetLatentNoiseMask","inputs":{"samples":["42",0],"mask":["41",0]}}
            g["44"]={"class_type":"RepeatLatentBatch","inputs":{"samples":["43",0],"amount":n}}
        else: g["44"]={"class_type":"RepeatLatentBatch","inputs":{"samples":["42",0],"amount":n}}
        lat=["44",0]
    else:
        g["5"]={"class_type":"EmptyLatentImage","inputs":{"width":w,"height":h,"batch_size":n}}; lat=["5",0]; denoise=1
    g["6"]={"class_type":"KSampler","inputs":{"model":prev,"positive":["13",0],"negative":["14",0],"latent_image":lat,"seed":seed,"steps":steps,"cfg":cfg,"sampler_name":sampler,"scheduler":"normal","denoise":denoise}}
    g["7"]={"class_type":"VAEDecode","inputs":{"samples":["6",0],"vae":["4",2]}}
    g["11"]={"class_type":"SaveImage","inputs":{"images":["7",0],"filename_prefix":"mrl_furry_ref"}}
    pid=post("/prompt",{"prompt":g})["prompt_id"]
    while True:
        hh=json.loads(get("/history/"+pid))
        if pid in hh: break
        time.sleep(1)
    if hh[pid]["status"]["status_str"]!="success": print(json.dumps(hh[pid]["status"])[:1500]); raise SystemExit
    return [Image.open(io.BytesIO(get("/view?filename=%s&subfolder=%s&type=%s"%(i["filename"],i["subfolder"],i["type"])))).convert("RGB") for i in hh[pid]["outputs"]["11"]["images"]]


def run_cn(prompt,seed,pose,vix=0.9,pix=0.7,cn_strength=0.8,cn_end=0.8,n=4,steps=30,cfg=5.0,sampler="euler_ancestral",w=832,h=1216,neg_extra="",vix_name="vixenvoss_1200.safetensors",src=None,denoise=1.0):
    """Generate with xlyphon pixel LoRA + the trained Vixen LoRA, posed by an openpose image (file in the ComfyUI input folder)."""
    g={"4":{"class_type":"CheckpointLoaderSimple","inputs":{"ckpt_name":CKPT}},
       "30":{"class_type":"LoraLoader","inputs":{"model":["4",0],"clip":["4",1],"lora_name":LORA,"strength_model":pix,"strength_clip":pix}},
       "31":{"class_type":"LoraLoader","inputs":{"model":["30",0],"clip":["30",1],"lora_name":vix_name,"strength_model":vix,"strength_clip":vix}},
       "3":{"class_type":"CLIPSetLastLayer","inputs":{"clip":["31",1],"stop_at_clip_layer":-2}},
       "13":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":PRE+prompt}},
       "14":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":NEG+neg_extra}},
       "50":{"class_type":"ControlNetLoader","inputs":{"control_net_name":"controlnet-union-sdxl-promax.safetensors"}},
       "51":{"class_type":"SetUnionControlNetType","inputs":{"control_net":["50",0],"type":"openpose"}},
       "52":{"class_type":"LoadImage","inputs":{"image":pose}},
       "53":{"class_type":"ControlNetApplyAdvanced","inputs":{"positive":["13",0],"negative":["14",0],"control_net":["51",0],"image":["52",0],"strength":cn_strength,"start_percent":0.0,"end_percent":cn_end,"vae":["4",2]}},
       }
    if src:
        g["40"]={"class_type":"LoadImage","inputs":{"image":src}}
        g["42"]={"class_type":"VAEEncode","inputs":{"pixels":["40",0],"vae":["4",2]}}
        g["44"]={"class_type":"RepeatLatentBatch","inputs":{"samples":["42",0],"amount":n}}; lat=["44",0]
    else:
        g["5"]={"class_type":"EmptyLatentImage","inputs":{"width":w,"height":h,"batch_size":n}}; lat=["5",0]; denoise=1.0
    g["6"]={"class_type":"KSampler","inputs":{"model":["31",0],"positive":["53",0],"negative":["53",1],"latent_image":lat,"seed":seed,"steps":steps,"cfg":cfg,"sampler_name":sampler,"scheduler":"normal","denoise":denoise}}
    g["7"]={"class_type":"VAEDecode","inputs":{"samples":["6",0],"vae":["4",2]}}
    g["11"]={"class_type":"SaveImage","inputs":{"images":["7",0],"filename_prefix":"mrl_cn"}}
    pid=post("/prompt",{"prompt":g})["prompt_id"]
    while True:
        hh=json.loads(get("/history/"+pid))
        if pid in hh: break
        time.sleep(1)
    if hh[pid]["status"]["status_str"]!="success": print(json.dumps(hh[pid]["status"])[:1500]); raise SystemExit
    return [Image.open(io.BytesIO(get("/view?filename=%s&subfolder=%s&type=%s"%(i["filename"],i["subfolder"],i["type"])))).convert("RGB") for i in hh[pid]["outputs"]["11"]["images"]]

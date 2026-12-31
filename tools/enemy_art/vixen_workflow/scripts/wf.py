import sys,pickle; sys.path.insert(0,'.')
import furry
from furry import *
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from pose import rig, POSES, draw_pose
IN="E:/Comfy-Desktop/ComfyUI-Shared/input/"
BOX=384
def head_box(kp):
    hx,hy=kp[0]; x=max(0,min(832-BOX,int(hx-BOX/2))); y=max(0,min(1216-BOX,int(hy-BOX*0.55))); return x,y
def head_mask():
    m=Image.new("L",(1024,1024),0); d=ImageDraw.Draw(m); k=1024/BOX
    d.ellipse([(BOX/2-125)*k,(BOX*0.55-160)*k,(BOX/2+125)*k,(BOX*0.55+90)*k],fill=255); m.filter(ImageFilter.GaussianBlur(20)).save(IN+"mrl_headmask.png")
OUTFIT=("open cropped black leather jacket, white cable-knit crop top, cleavage cutout, black buckled chest strap, white panties, white garter straps, "
        "long white ribbed knit leg warmers, bare furry thighs, dark purple paws")
CHAR="vixenvoss, vixenface, anthro fox girl, adult woman, cute face, short muzzle, big violet eyes, soft smile, lavender hair with magenta tips, ahoge, pale lavender fur, fluffy tail, "
STYLE="pixel art character sprite, compact stylized proportions, grey background"
HEAD=("vixenface, anthro fox girl head, cute face, short muzzle, big violet eyes, soft sweet smile, pale lavender fur, lavender hair with magenta tips, ahoge, black fox ears, "
      "pixel art character sprite, grey background")
NEGB=(", white background, gradient background, text, nsfw, nude, nipples, multiple heads, extra limbs, wolf, long muzzle, fangs, red eyes, blue hair, "
      "black thighhighs, black stockings, black pants, leggings, boots")
def graph(pose_img,action,kp,seed,n=4,body=0.9,face=0.5,cn=0.8,head_denoise=0.55,outfit=OUTFIT,prefix="mrl_vixen"):
    x,y=head_box(kp)
    g={"ckpt":{"class_type":"CheckpointLoaderSimple","inputs":{"ckpt_name":CKPT}},
     "lora_pixel":{"class_type":"LoraLoader","inputs":{"model":["ckpt",0],"clip":["ckpt",1],"lora_name":LORA,"strength_model":0.7,"strength_clip":0.7}},
     "lora_body":{"class_type":"LoraLoader","inputs":{"model":["lora_pixel",0],"clip":["lora_pixel",1],"lora_name":"vixenvoss_1200.safetensors","strength_model":body,"strength_clip":body}},
     "lora_face":{"class_type":"LoraLoader","inputs":{"model":["lora_body",0],"clip":["lora_body",1],"lora_name":"vixenface.safetensors","strength_model":face,"strength_clip":face}},
     "clip":{"class_type":"CLIPSetLastLayer","inputs":{"clip":["lora_face",1],"stop_at_clip_layer":-2}},
     "prompt":{"class_type":"CLIPTextEncode","inputs":{"clip":["clip",0],"text":PRE+CHAR+outfit+", "+action+", "+STYLE}},
     "negative":{"class_type":"CLIPTextEncode","inputs":{"clip":["clip",0],"text":furry.NEG.replace("background, ","")+NEGB}},
     "cn_load":{"class_type":"ControlNetLoader","inputs":{"control_net_name":"controlnet-union-sdxl-promax.safetensors"}},
     "cn_type":{"class_type":"SetUnionControlNetType","inputs":{"control_net":["cn_load",0],"type":"openpose"}},
     "pose":{"class_type":"LoadImage","inputs":{"image":pose_img}},
     "cn":{"class_type":"ControlNetApplyAdvanced","inputs":{"positive":["prompt",0],"negative":["negative",0],"control_net":["cn_type",0],"image":["pose",0],"strength":cn,"start_percent":0.0,"end_percent":0.8,"vae":["ckpt",2]}},
     "latent":{"class_type":"EmptyLatentImage","inputs":{"width":832,"height":1216,"batch_size":n}},
     "sample":{"class_type":"KSampler","inputs":{"model":["lora_face",0],"positive":["cn",0],"negative":["cn",1],"latent_image":["latent",0],"seed":seed,"steps":30,"cfg":5.0,"sampler_name":"euler_ancestral","scheduler":"normal","denoise":1.0}},
     "body_img":{"class_type":"VAEDecode","inputs":{"samples":["sample",0],"vae":["ckpt",2]}},
     # pass 2: cut the head out, redraw it large with the face LoRA only, shrink it and paste it back
     "h_clip":{"class_type":"CLIPSetLastLayer","inputs":{"clip":["h_lora",1],"stop_at_clip_layer":-2}},
     "h_lora":{"class_type":"LoraLoader","inputs":{"model":["lora_pixel",0],"clip":["lora_pixel",1],"lora_name":"vixenface.safetensors","strength_model":0.9,"strength_clip":0.9}},
     "h_prompt":{"class_type":"CLIPTextEncode","inputs":{"clip":["h_clip",0],"text":PRE+HEAD}},
     "h_neg":{"class_type":"CLIPTextEncode","inputs":{"clip":["h_clip",0],"text":furry.NEG.replace("background, ","")+", red eyes, long muzzle, wolf, fangs, blue hair, photo, 3d, blurry, text, braid, hair bow, nsfw"}},
     "crop":{"class_type":"ImageCrop","inputs":{"image":["body_img",0],"x":x,"y":y,"width":BOX,"height":BOX}},
     "up":{"class_type":"ImageScale","inputs":{"image":["crop",0],"upscale_method":"lanczos","width":1024,"height":1024,"crop":"disabled"}},
     "h_enc":{"class_type":"VAEEncode","inputs":{"pixels":["up",0],"vae":["ckpt",2]}},
     "h_mask":{"class_type":"LoadImageMask","inputs":{"image":"mrl_headmask.png","channel":"red"}},
     "h_noise":{"class_type":"SetLatentNoiseMask","inputs":{"samples":["h_enc",0],"mask":["h_mask",0]}},
     "h_sample":{"class_type":"KSampler","inputs":{"model":["h_lora",0],"positive":["h_prompt",0],"negative":["h_neg",0],"latent_image":["h_noise",0],"seed":seed+1,"steps":30,"cfg":5.0,"sampler_name":"euler_ancestral","scheduler":"normal","denoise":head_denoise}},
     "h_img":{"class_type":"VAEDecode","inputs":{"samples":["h_sample",0],"vae":["ckpt",2]}},
     "down":{"class_type":"ImageScale","inputs":{"image":["h_img",0],"upscale_method":"area","width":BOX,"height":BOX,"crop":"disabled"}},
     "m_img":{"class_type":"MaskToImage","inputs":{"mask":["h_mask",0]}},
     "m_small":{"class_type":"ImageScale","inputs":{"image":["m_img",0],"upscale_method":"area","width":BOX,"height":BOX,"crop":"disabled"}},
     "m_mask":{"class_type":"ImageToMask","inputs":{"image":["m_small",0],"channel":"red"}},
     "paste":{"class_type":"ImageCompositeMasked","inputs":{"destination":["body_img",0],"source":["down",0],"mask":["m_mask",0],"x":x,"y":y,"resize_source":False}},
     "save":{"class_type":"SaveImage","inputs":{"images":["paste",0],"filename_prefix":prefix}},
    }
    return g
def run(g):
    pid=post("/prompt",{"prompt":g})["prompt_id"]
    while True:
        h=json.loads(get("/history/"+pid))
        if pid in h: break
        time.sleep(2)
    if h[pid]["status"]["status_str"]!="success": print(json.dumps(h[pid]["status"])[:1800]); raise SystemExit
    return [Image.open(io.BytesIO(get("/view?filename=%s&subfolder=%s&type=%s"%(i["filename"],i["subfolder"],i["type"])))).convert("RGB") for i in h[pid]["outputs"]["save"]["images"]]
def sheet(rows,path,labels=None,cols=4,W=260,H=380):
    F=ImageFont.truetype("arialbd.ttf",22); S=Image.new("RGB",(cols*W,len(rows)*H),(255,255,255)); d=ImageDraw.Draw(S)
    for r,ims in enumerate(rows):
        for c,im in enumerate(ims):
            S.paste(im.resize((W,H)),(c*W,r*H)); d.rectangle([c*W+2,r*H+2,c*W+40,r*H+28],fill=(0,0,0)); d.text((c*W+7,r*H+3),str(r*cols+c+1),font=F,fill=(255,255,255))
        d.line([(0,r*H),(cols*W,r*H)],fill=(255,255,255),width=3)
    S.save(path)
head_mask()

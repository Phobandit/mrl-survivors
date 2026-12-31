import json, time, urllib.request, io, sys
from PIL import Image
import numpy as np
API="http://127.0.0.1:8188"
def post(path, d):
    r=urllib.request.Request(API+path, json.dumps(d).encode(), {"Content-Type":"application/json"})
    return json.load(urllib.request.urlopen(r))
def get(path): return urllib.request.urlopen(API+path).read()
NEG="blurry, distorted, malformed, text, watermark, multiple characters, cropped, background scenery, shadow on ground"
def workflow(prompt, seed, n=4):
    return {
     "4":{"class_type":"CheckpointLoaderSimple","inputs":{"ckpt_name":"AziibPixelMix.safetensors"}},
     "3":{"class_type":"CLIPSetLastLayer","inputs":{"clip":["4",1],"stop_at_clip_layer":-2}},
     "13":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":prompt}},
     "14":{"class_type":"CLIPTextEncode","inputs":{"clip":["3",0],"text":NEG}},
     "5":{"class_type":"EmptyLatentImage","inputs":{"width":512,"height":512,"batch_size":n}},
     "6":{"class_type":"KSampler","inputs":{"model":["4",0],"positive":["13",0],"negative":["14",0],"latent_image":["5",0],"seed":seed,"steps":4,"cfg":2,"sampler_name":"dpmpp_sde","scheduler":"normal","denoise":1}},
     "7":{"class_type":"VAEDecode","inputs":{"samples":["6",0],"vae":["4",2]}},
     "11":{"class_type":"SaveImage","inputs":{"images":["7",0],"filename_prefix":"mrl_enemy_test"}},
    }
def run(prompt, seed):
    pid=post("/prompt",{"prompt":workflow(prompt,seed)})["prompt_id"]
    while True:
        h=json.loads(get("/history/"+pid))
        if pid in h: break
        time.sleep(1)
    out=[]
    for im in h[pid]["outputs"]["11"]["images"]:
        out.append(Image.open(io.BytesIO(get("/view?filename=%s&subfolder=%s&type=%s"%(im["filename"],im["subfolder"],im["type"])))).convert("RGB"))
    return out
def cutout(img):
    a=np.array(img).astype(int)
    bg=np.median(np.concatenate([a[:6].reshape(-1,3),a[-6:].reshape(-1,3),a[:,:6].reshape(-1,3),a[:,-6:].reshape(-1,3)]),axis=0)
    d=np.abs(a-bg).sum(2)
    m=d>60
    # keep only the biggest connected blob (flood from outside = background)
    from collections import deque
    h,w=m.shape; outside=np.zeros_like(m); q=deque()
    for x in range(w):
        for y in (0,h-1):
            if not m[y,x]: outside[y,x]=True; q.append((y,x))
    for y in range(h):
        for x in (0,w-1):
            if not m[y,x] and not outside[y,x]: outside[y,x]=True; q.append((y,x))
    while q:
        y,x=q.popleft()
        for dy,dx in((1,0),(-1,0),(0,1),(0,-1)):
            ny,nx=y+dy,x+dx
            if 0<=ny<h and 0<=nx<w and not outside[ny,nx] and not m[ny,nx]:
                outside[ny,nx]=True; q.append((ny,nx))
    rgba=np.dstack([np.array(img),np.where(outside,0,255).astype(np.uint8)])
    return Image.fromarray(rgba,"RGBA")
def to_sprite(img, size=48, colors=14):
    rgba=cutout(img)
    bb=rgba.getchannel("A").getbbox()
    if bb: rgba=rgba.crop(bb)
    s=size/max(rgba.size); nw,nh=max(1,round(rgba.width*s)),max(1,round(rgba.height*s))
    small=rgba.resize((nw,nh),Image.BOX)
    a=small.getchannel("A").point(lambda v:255 if v>127 else 0)
    q=small.convert("RGB").quantize(colors=colors,method=Image.MEDIANCUT,dither=Image.NONE).convert("RGB")
    out=Image.new("RGBA",(size,size),(0,0,0,0))
    q=q.convert("RGBA"); q.putalpha(a)
    out.paste(q,((size-nw)//2,size-nh),q)
    return out
if __name__=="__main__":
    base="pixel art, single creature, centered, front view, solid flat plain background, dark fantasy horror, limited palette, clean outline, simple shapes, "
    enemies={
     "slime":"small green slime blob with two glowing eyes, cute but sinister",
     "skeleton":"skeleton imp with a round skull and glowing red eyes",
     "brute":"hulking red horned demon brute with fangs and clenched fists",
    }
    sheet=Image.new("RGBA",(4*(512//4)+0,0)) if False else None
    rows=[]
    for name,desc in enemies.items():
        imgs=run(base+desc, 1000+len(rows))
        raw=Image.new("RGB",(4*256,256))
        sp=Image.new("RGBA",(4*192,192),(18,22,34,255))
        for i,im in enumerate(imgs):
            raw.paste(im.resize((256,256)),(i*256,0))
            s=to_sprite(im).resize((192,192),Image.NEAREST)
            sp.alpha_composite(s,(i*192,0))
        raw.save(f"raw_{name}.png"); sp.save(f"sprites_{name}.png")
        rows.append((name,raw,sp))
        print("done",name,flush=True)
    W=4*256; H=sum(256+192 for _ in rows)
    sheet=Image.new("RGB",(W,H),(10,12,20)); y=0
    for n,raw,sp in rows:
        sheet.paste(raw,(0,y)); y+=256
        sheet.paste(sp.convert("RGB"),(0,y)); y+=192
    sheet.save("contact.png"); print("saved")

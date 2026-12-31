import sys, os; sys.path.insert(0,'.')
import numpy as np
from PIL import Image
from gen import cutout
OUT="C:/Users/Phoba/Documents/Godot/MRL-Survivors/assets/enemies/"
def make(src_no, name, size, eyes, ncol=13, key=False, eye_box=None):
    src=Image.open(src_no if isinstance(src_no,str) else "E:/Comfy-Desktop/ComfyUI-Shared/output/mrl_enemy_test_%05d_.png"%src_no).convert("RGB")
    rgba=cutout(src)
    a=np.array(rgba)
    if key:  # enclosed background (between legs, inside arms) too
        sa=np.array(src).astype(int)
        bgc=np.median(np.concatenate([sa[:6].reshape(-1,3),sa[-6:].reshape(-1,3)]),axis=0)
        a[...,3]=np.where(np.abs(sa-bgc).sum(2)<45,0,a[...,3])
    ys=np.where(a[...,3]>0)[0]
    if len(ys):  # the ground shadow: near-black pixels in the bottom rows
        y0,y1=ys.min(),ys.max(); cut=y1-(y1-y0)*0.07
        lum=a[...,:3].astype(int).sum(2)
        a[...,3]=np.where((np.arange(a.shape[0])[:,None]>cut)&(lum<110),0,a[...,3])
    rgba=Image.fromarray(a,"RGBA")
    alpha=a[...,3]>0
    bb=Image.fromarray((alpha*255).astype(np.uint8)).getbbox()
    rgba=rgba.crop(bb); a=np.array(rgba)
    red=(a[...,0]>170)&(a[...,1]<65)&(a[...,2]<90)&(a[...,3]>0) if eyes else np.zeros(a.shape[:2],bool)
    if eye_box:  # only count red inside this box (source image coordinates): hair and cloaks can be red too
        red=(a[...,0]>100)&(a[...,0]>a[...,1]*2.0)&(a[...,0]>a[...,2]*1.4)&(a[...,3]>0)
        bx0,by0,bx1,by1=eye_box; keep=np.zeros_like(red); keep[max(0,by0-bb[1]):max(0,by1-bb[1]),max(0,bx0-bb[0]):max(0,bx1-bb[0])]=True; red&=keep
    s=size/max(rgba.size); nw,nh=round(rgba.width*s),round(rgba.height*s)
    small=rgba.resize((nw,nh),Image.BOX)
    redm=np.array(Image.fromarray((red*255).astype(np.uint8)).resize((nw,nh),Image.BOX))>40
    alpha_s=np.array(small.getchannel("A"))>127
    px=np.array(small.convert("RGB").quantize(colors=ncol,method=Image.MEDIANCUT,dither=Image.NONE).convert("RGB"))
    px[redm&alpha_s]=(255,40,70)
    W=size+2
    out=np.zeros((W,W,4),np.uint8)
    ox,oy=(W-nw)//2,W-1-nh
    out[oy:oy+nh,ox:ox+nw,:3]=px; out[oy:oy+nh,ox:ox+nw,3]=alpha_s*255
    al=out[...,3]>0
    pad=np.pad(al,1); nb=pad[:-2,1:-1]|pad[2:,1:-1]|pad[1:-1,:-2]|pad[1:-1,2:]
    # (the old 1 px magenta rim was dropped: it looked like a pink matte left on the sprite)
    img=Image.fromarray(out,"RGBA")
    # crop empty rows/cols so the sprite fills its image (the game fits it to the box)
    bb=img.getchannel("A").getbbox(); img=img.crop(bb)
    img.save(OUT+name+".png"); return img
if __name__=="__main__":
    ims=[make(5,"skeleton",46,True),make(2,"slime",42,True),make(11,"brute",70,False,key=True)]
    prev=Image.new("RGBA",(900,360),(18,22,34,255)); x=10
    for im in ims:
        b=im.resize((im.width*4,im.height*4),Image.NEAREST); prev.alpha_composite(b,(x,350-b.height)); x+=b.width+20
    prev.save("sprites_preview.png"); print([i.size for i in ims])

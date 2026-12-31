import math
from PIL import Image, ImageDraw
LIMBS=[(1,2),(1,5),(2,3),(3,4),(5,6),(6,7),(1,8),(8,9),(9,10),(1,11),(11,12),(12,13),(1,0),(0,14),(14,16),(0,15),(15,17)]
COL=[(255,0,0),(255,85,0),(255,170,0),(255,255,0),(170,255,0),(85,255,0),(0,255,0),(0,255,85),(0,255,170),(0,255,255),(0,170,255),(0,85,255),(0,0,255),(85,0,255),(170,0,255),(255,0,255),(255,0,170),(255,0,85)]
def draw_pose(kp,size=(832,1216),w=9):
    """kp: dict index->(x,y) in canvas px (COCO-18 order). Returns an RGB openpose-style image on black."""
    im=Image.new("RGB",size,(0,0,0)); 
    from PIL import ImageDraw
    d=ImageDraw.Draw(im)
    for (a,b),c in zip(LIMBS,COL):
        if a in kp and b in kp:
            (x1,y1),(x2,y2)=kp[a],kp[b]
            L=math.hypot(x2-x1,y2-y1); ang=math.atan2(y2-y1,x2-x1)
            # ellipse-ish limb as a polygon (openpose style)
            n=16; pts=[]
            for t in range(n+1):
                u=t/n*2*math.pi; px=(L/2)*math.cos(u); py=(w/2)*math.sin(u)
                pts.append(((x1+x2)/2+px*math.cos(ang)-py*math.sin(ang),(y1+y2)/2+px*math.sin(ang)+py*math.cos(ang)))
            d.polygon(pts,fill=tuple(int(v*0.6) for v in c))
    for i,(x,y) in kp.items():
        d.ellipse([x-w/2,y-w/2,x+w/2,y+w/2],fill=COL[i%18])
    return im

def rig(hip=(416,690),lean=0,arm_a=(0,0),arm_b=(0,0),leg_a=(0,0),leg_b=(0,0),face=0,scale=1.0,flip=False,
        torso=225,sh_half=95,hip_half=52,upper=125,fore=110,thigh=235,shin=185,head=175):
    """FK rig for a compact 4-head character. Angles in degrees from straight down (legs/arms) or straight up (torso).
    arm_a/leg_a = the character's right limb (viewer's left when facing us); arm_b/leg_b = left. (shoulder_angle, elbow_bend).
    Angle 0 for arms/legs hangs straight down; +angle swings toward viewer-right."""
    S=scale; T=lambda v:v*S
    hx,hy=hip
    def pol(x,y,l,a): # a: degrees from straight down, + toward +x
        r=math.radians(a); return (x+l*math.sin(r), y+l*math.cos(r))
    nx,ny=hx+T(torso)*math.sin(math.radians(lean)), hy-T(torso)*math.cos(math.radians(lean))
    # shoulders sit perpendicular to the torso
    px,py=math.cos(math.radians(lean)),math.sin(math.radians(lean))
    s_a=(nx-T(sh_half)*px,ny-T(sh_half)*py); s_b=(nx+T(sh_half)*px,ny+T(sh_half)*py)
    h_a=(hx-T(hip_half),hy); h_b=(hx+T(hip_half),hy)
    k={}
    k[1]=(nx,ny); k[2]=s_a; k[5]=s_b; k[8]=h_a; k[11]=h_b
    e=pol(*s_a,T(upper),arm_a[0]); k[3]=e; k[4]=pol(*e,T(fore),arm_a[0]+arm_a[1])
    e=pol(*s_b,T(upper),arm_b[0]); k[6]=e; k[7]=pol(*e,T(fore),arm_b[0]+arm_b[1])
    kn=pol(*h_a,T(thigh),leg_a[0]); k[9]=kn; k[10]=pol(*kn,T(shin),leg_a[0]+leg_a[1])
    kn=pol(*h_b,T(thigh),leg_b[0]); k[12]=kn; k[13]=pol(*kn,T(shin),leg_b[0]+leg_b[1])
    hd=(nx+T(head)*0.12*math.sin(math.radians(lean)), ny-T(head)*0.62)
    fx=T(40)*face   # head turn shifts the face points sideways
    k[0]=(hd[0]+fx,hd[1]+T(10)); k[14]=(hd[0]-T(38)+fx*1.4,hd[1]-T(22)); k[15]=(hd[0]+T(38)+fx*0.6,hd[1]-T(22))
    k[16]=(hd[0]-T(78)+fx*0.5,hd[1]-T(62)); k[17]=(hd[0]+T(78)+fx*0.5,hd[1]-T(62))
    if flip: k={i:(832-x,y) for i,(x,y) in k.items()}
    return k
POSES={
 "aim_right": dict(lean=4,arm_a=(8,0),arm_b=(95,5),leg_a=(-14,10),leg_b=(16,-8),face=0.6),
 "aim_up":    dict(lean=2,arm_a=(8,0),arm_b=(140,10),leg_a=(-12,8),leg_b=(14,-8),face=0.5),
 "run_right": dict(lean=12,arm_a=(-50,60),arm_b=(100,-40),leg_a=(-40,50),leg_b=(40,-10),face=0.7,hip=(416,660)),
 "crouch":    dict(lean=14,arm_a=(20,40),arm_b=(80,10),leg_a=(-40,75),leg_b=(40,-70),face=0.6,hip=(416,780)),
 "recoil":    dict(lean=-10,arm_a=(-20,-30),arm_b=(110,0),leg_a=(-22,14),leg_b=(10,-6),face=0.4),
 "idle":      dict(lean=0,arm_a=(8,10),arm_b=(-8,10),leg_a=(-8,4),leg_b=(8,-4),face=0.0),
}

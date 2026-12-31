from PIL import Image, ImageDraw
im=Image.open("p1_base.png").convert("RGB"); W,H=im.size
# 1) leg fade: white -> pink -> magenta -> deep purple toward the knee, keeping the shading
legs=Image.new("L",(W,H),0); d=ImageDraw.Draw(legs)
d.polygon([(338,720),(445,660),(525,745),(486,830),(424,915),(410,935),(330,925),(306,905),(342,860)],fill=255)
d.polygon([(535,740),(610,650),(698,745),(708,800),(676,880),(672,930),(590,925),(548,825)],fill=255)
px=im.load(); lm=legs.load()
stops=[(742,(220,205,228)),(800,(226,170,218)),(850,(196,84,184)),(890,(160,36,152)),(925,(112,30,112))]
def col(y):
    if y<=stops[0][0]: return None
    for (y0,c0),(y1,c1) in zip(stops,stops[1:]):
        if y<=y1: t=(y-y0)/(y1-y0); return tuple(c0[i]+(c1[i]-c0[i])*t for i in range(3))
    return stops[-1][1]
for y in range(740,940):
    c=col((y//5)*5)
    if c is None: continue
    for x in range(250,720):
        if not lm[x,y]: continue
        r,g,b=px[x,y]
        if r>160 and b>170 and g>100 and abs(r-b)<60:  # light fur only
            k=min(1.08,(r+g+b)/3/214)
            px[x,y]=tuple(min(255,int(v*k)) for v in c)
# 2) panties waistband, straps, buckles, warmer points (drawn at 1/4 size so the edges stay pixelled)
S=4; OUT=(96,44,104,255); WHITE=(246,240,250,255); SHADE=(206,196,222,255); BLK=(30,16,30,255)
lay=Image.new("RGBA",(W//S,H//S),(0,0,0,0)); d=ImageDraw.Draw(lay)
p=lambda pts:[(x/S,y/S) for x,y in pts]
def strap(pts):
    d.line(p(pts),fill=OUT,width=6,joint="curve"); d.line(p(pts),fill=WHITE,width=3,joint="curve")
def buckle(x,y,dx,dy):
    # (dx,dy): the strap's direction at this point; the buckle turns with it
    import math
    n=math.hypot(dx,dy); ux,uy=dx/n,dy/n; vx,vy=uy,-ux   # u along the strap, v across it
    x,y=x/S,y/S
    box=lambda u0,u1,w:[(x+ux*u+vx*v,y+uy*u+vy*v) for u,v in ((u0,-w),(u0,w),(u1,w),(u1,-w))]
    d.polygon(box(-5.5,5.5,4.5),fill=BLK); d.polygon(box(-3.5,-1,2.5),fill=WHITE); d.polygon(box(1,3.5,2.5),fill=WHITE)
def tip(x,y):
    d.polygon(p([(x-30,y+30),(x,y-14),(x+30,y+30)]),fill=WHITE); d.line(p([(x-30,y+30),(x,y-14),(x+30,y+30)]),fill=OUT,width=1)
# straps from the hem of the top down to the waistband
strap([(472,546),(464,626)]); strap([(566,546),(576,626)])
# panties
pan=[(440,606),(478,630),(530,642),(584,630),(612,606),(592,662),(548,714),(530,724),(510,714),(468,668)]
d.polygon(p(pan),fill=WHITE); d.polygon(p([(505,690),(530,724),(555,690),(530,700)]),fill=SHADE)
d.line(p(pan+[pan[0]]),fill=OUT,width=1); d.line(p([(440,606),(478,630),(530,642),(584,630),(612,606)]),fill=OUT,width=2)
# straps come out below the panties and run down each thigh into the warmers
tip(370,915); tip(640,915)
strap([(480,672),(432,742),(398,820),(370,915)]); strap([(580,672),(612,742),(632,820),(640,915)])
buckle(432,742,-82,148); buckle(612,742,52,148)
lay=lay.resize((W,H),Image.NEAREST); im.paste(lay,(0,0),lay); im.save("p1_painted.png")
pair=Image.new("RGB",(1000,900)); 
pair.paste(Image.open("p1_base.png").crop((210,200,710,1100)),(0,0)); pair.paste(im.crop((210,200,710,1100)),(500,0)); pair.save("p1_cmp.png")

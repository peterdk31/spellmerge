"""Sketch: the Favourite as a player's staff, a head sheet (16 directions x 4 player colours) made
smaller from its own cut-out (king_open.png). Run in the game copy; S = folder of king_open.png."""
import sys, math, os
from collections import Counter
import numpy as np
from PIL import Image
S=sys.argv[1]; OUT='content/wizard/staffs/favourite_staff'; os.makedirs(OUT,exist_ok=True)
SCALE=6.2; GX,GY=106,272; F=96; CX,CY=48,54; SS=5
src=np.array(Image.open(S+'/king_open.png').convert('RGBA')).astype(int)
DARK=(22,20,35)
PAL=[(255,217,54),(206,143,35),(255,255,186),(183,178,206),(244,241,234),(49,65,188),(24,31,95),(124,150,255),(163,159,184),(179,54,172),(83,22,89),(35,125,143),(90,220,230),(137,83,59)]
FACE=(238,233,251); FX,FY=104,118
moon=Image.open('content/wizard/staffs/moon/head@2x.png').convert('RGBA')
def ramp(r):
    c=Counter(p for p in moon.crop((60,96*r+36,96,96*r+70)).getdata() if p[3]>200)
    base=Counter(p for p in moon.crop((60,96*((r+1)%4)+36,96,96*((r+1)%4)+70)).getdata() if p[3]>200)
    own=sorted((p[:3] for p in c if p not in base),key=sum); return own
ramps=[ramp(r) for r in range(4)]; print(ramps)
# every solid pixel to its nearest colour; dark outlines take the colour beside them
idx=np.full(src.shape[:2],-1)
solid=src[...,3]>128
P=np.array(PAL)
for y,x in zip(*np.nonzero(solid)):
    p=src[y,x,:3]
    if p.sum()<120 : idx[y,x]=-2; continue
    idx[y,x]=int(((P-p)**2).sum(1).argmin())
yy,xx=np.mgrid[0:src.shape[0],0:src.shape[1]]
disc=(xx-FX)**2+(yy-FY)**2<56**2
inner=disc&(idx!=0)&(idx!=1)&(idx!=2)
for _ in range(9):
    hole=idx==-2
    if not hole.any(): break
    new=idx.copy()
    for dy,dx in ((0,1),(0,-1),(1,0),(-1,0)):
        n=np.roll(idx,(dy,dx),(0,1)); m=hole&(new==-2)&(n>=0); new[m]=n[m]
    idx=new
idx[inner]=-1
idx[idx==-2]=-1
GOLD={0:(248,184,48),1:(186,108,32),2:(255,232,150)}
def col(i,r):
    c=GOLD.get(i,PAL[i]); R=ramps[r]
    if i==5: return R[len(R)//2]
    if i==6: return R[0]
    if i==7: return R[-1]
    return c
sheet=Image.new('RGBA',(F*16,F*4))
def frame(k,r,shut=False):
    a=k*math.tau/16; rot=a+math.pi/2; c,s=math.cos(rot),math.sin(rot); flip=-1 if math.cos(a)<-0.01 else 1
    grid=np.full((F,F),-1)
    for y in range(F):
        for x in range(F):
            cnt=Counter()
            for j in range(SS):
                for i in range(SS):
                    dx=(x+(i+.5)/SS-CX)*SCALE; dy=(y+(j+.5)/SS-CY)*SCALE
                    u=(c*dx+s*dy)*flip+GX; v=-s*dx+c*dy+GY
                    ui,vi=int(u),int(v)
                    cnt[idx[vi,ui] if 0<=ui<idx.shape[1] and 0<=vi<idx.shape[0] and u>=0 and v>=0 else -1]+=1
            full=SS*SS-cnt[-1]
            if full>=SS*SS*.45:
                del cnt[-1]; grid[y,x]=cnt.most_common(1)[0][0]
    im=np.zeros((F,F,4),int)
    for y,x in zip(*np.nonzero(grid>=0)): im[y,x]=(*col(grid[y,x],r),255)
    # its head, always upright, in the curl
    ox=(FX-GX)*flip/SCALE; oy=(FY-GY)/SCALE
    hx=CX+c*ox-s*oy; hy=CY+s*ox+c*oy; hx,hy=round(hx),round(hy)
    for y in range(hy-8,hy+8):
        for x in range(hx-8,hx+8):
            d=(x+.5-hx)**2+(y+.5-hy)**2
            if d<=7.3**2: im[y,x]=(*((132,120,172) if (x-hx)+(y-hy)<4 else (104,92,146)),255)
    out=im.copy(); al=im[...,3]>0
    for dy,dx in ((0,1),(0,-1),(1,0),(-1,0)):
        n=np.roll(al,(dy,dx),(0,1)); out[n&~al]=(*DARK,255)
    # the ring round the head
    for y in range(hy-9,hy+9):
        for x in range(hx-9,hx+9):
            d=(x+.5-hx)**2+(y+.5-hy)**2
            if 7.3**2<d<=8.3**2: out[y,x]=(*DARK,255)
    lx=round(math.cos(a)); ly=round(math.sin(a))
    for e in (-6,1):
        if shut:
            for i,h in enumerate((0,1,1,1,0)): out[hy+h,hx+e+i]=(*DARK,255)
            continue
        for y in range(6):
            for x in range(5):
                if (x in (0,4)) and (y in (0,5)): continue
                out[hy-3+y,hx+e+x]=(255,255,255,255)
        px=hx+e+1+(lx>0)*2+(lx==0)*1; py=hy-1+(ly>0)*2-(ly<0)*1
        for y in range(3 if ly==0 else 2):
            for x in range(2): out[py+y,px+x]=(*DARK,255)
    return Image.fromarray(out.astype('uint8'),'RGBA')
for r in range(4):
    for k in range(16): sheet.paste(frame(k,r),(k*F,r*F))
sheet.save(OUT+'/head@2x.png'); 
# the same with its eyes shut, for the picture of its rest
rest=Image.new('RGBA',sheet.size)
for r in range(4):
    for k in range(16): rest.paste(frame(k,r,True),(k*F,r*F))
rest.save(OUT+'/rest@2x.png')
bg=Image.new('RGBA',(F*8,F*2),(70,45,40,255)); bg.alpha_composite(sheet.crop((0,0,F*8,F)),(0,0)); bg.alpha_composite(sheet.crop((F*8,F,F*16,F*2)),(0,F)); bg.resize((F*16,F*4),0).save(S+'/kh.png')

import sys, math, random
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from mock_art3 import *
import numpy as np
from PIL import Image
LEAF=dict(material="Leaf")
def frond(cx,cy,a,l,droop,seed=0):
    o=[];prev=(cx,cy)
    for i in range(1,9):
        u=i/8; q=(cx+math.cos(a)*l*u,cy+math.sin(a)*l*u*.7+droop*u*u); o.append((prev,q,u)); prev=q
    out=[]
    for p,q,u in o:
        w=7*math.sin(math.pi*min(1,u*.9+.1))+1.5
        dx,dy=q[0]-p[0],q[1]-p[1]; n=math.hypot(dx,dy) or 1; nx,ny=-dy/n,dx/n
        for m in(-1,1): out.append(poly([p,q,(q[0]+m*nx*w-dx*.4,q[1]+m*ny*w+2.4-dy*.4)],bevel=.4,seam=False,**LEAF))
    return out+[rod(p,q,.7,colour=P["Leaf"][0],seam=False) for p,q,u in o]
def palm():
    o=[];prev=(44,110)
    for i in range(1,13):
        u=i/12; q=(44+14*math.sin(u*1.5),110-74*u); o.append(rod(prev,q,4.4-u*1.4,4.6-u*1.4,surface="wrap",**WOOD)); prev=q
    t=prev
    for k,(a,l,d) in enumerate([(-2.7,34,20),(-.5,34,18),(-2.1,30,4),(-1.1,30,4),(3.05,34,32),(.15,33,32),(-1.6,24,0)]): o+=frond(t[0],t[1],a,l,d,k)
    return o+[ball((t[0]-4,t[1]+4),3.4,3.6,surface="pores",**WOOD),ball((t[0]+3.6,t[1]+5),3.6,3.8,surface="pores",**WOOD)]
def fern():
    o=[]
    for a,l,d in((-2.9,22,12),(-.25,22,12),(-2.4,20,4),(-.75,20,4),(-1.57,18,0)): o+=frond(26,34,a,l,d)
    return o
def bigleaf():
    o=[rod((24,54),(24,30),1.8,**LEAF)]
    for x,y,rx,ry in((12,30,11,15),(36,28,11,15),(24,18,12,17)): o+=[ball((x,y),rx,ry,lean=.7,surface="vein",**LEAF),rod((x,y+ry*.8),(x,y-ry*.8),.6,colour=P["Leaf"][0],seam=False)]+[rod((x,y+k),(x+m*rx*.7,y+k-4),.4,colour=P["Leaf"][0],seam=False) for k in(-6,0,6) for m in(-1,1)]
    return o
def jtrunk():
    o=[poly([(10,96),(17,70),(18,0),(46,0),(46,70),(56,96),(44,90),(38,97),(30,90),(22,97)],bevel=2.6,surface="board",seed=4,**WOOD)]
    for x,s in((20,1),(40,3)):
        prev=(x,0)
        for i in range(1,12): q=(x+4*math.sin(i*.9+s),i*7.4); o.append(rod(prev,q,1.2,**LEAF)); prev=q
        for i in range(2,11,2): o.append(ball((x+4*math.sin(i*.9+s)+3,i*7.4),3.4,2.2,surface="vein",**LEAF))
    return o
def drift(): return [rod((5,19),(40,14),4,3,surface="grain",seed=4,material="Bone"),rod((40,14),(52,9),2.6,1.2,surface="grain",seed=5,material="Bone"),rod((26,15),(33,6),2,1,surface="grain",seed=6,material="Bone"),ball((6,19),2.4,2.6,colour=P["Bone"][0],seam=False)]
def shell(): return [poly([(12,3),(18,5),(21,11),(17,17),(7,17),(3,11),(6,5)],bevel=1.6,material="Skin")]+[rod((12,17),(x,5),.35,colour=P["Skin"][0],seam=False) for x in(6,9.4,14.6,18)]
def castle(): 
    A=dict(material="Skin",surface="pores")
    return [ball((24,40),22,6,**A),box(10,20,38,40,bevel=1.4,**A),box(6,12,16,38,bevel=1.4,**A),box(32,12,42,38,bevel=1.4,**A),box(19,6,29,24,bevel=1.4,**A)]+[box(x,y-3,x+2.6,y+.6,**A) for x,y in((6,12),(9.8,12),(13.4,12),(32,12),(35.8,12),(39.4,12),(19,6),(22.8,6),(26.4,6))]+[box(21,30,27,40,corner=2.6,colour=OUTLINE,seam=False),rod((24,4),(24,-0),.5,**WOOD)]
def towel(): 
    o=[box(2,3,58,31,corner=1,bevel=.8,material="Bone",surface="worn")]
    for y in(7,15,23): o.append(box(2.6,y,57.4,y+4,colour=P["Fire"][1],seam=False))
    return o
def paddle(): return [poly([(14.4,40),(18,40),(16.2,47)],bevel=.5,**WOOD),rod((16.2,24),(16.2,41),1.8,surface="grain",**WOOD),poly([(16.2,2),(22,5),(24,14),(22.4,24),(18,28),(14.4,28),(10,24),(8.4,14),(10.4,5)],bevel=1.8,surface="board",seed=2,**WOOD),box(9.4,8.4,23,11.4,material="Fire")]
def rainstick(): return [rod((12,8),(18,44),4.6,4.2,surface="wrap",**WOOD),ball((11.8,7),5.4,3.2,**LEAF),box(10,20,20.4,23,material="Water"),box(12,30,22,33,material="Water"),rod((9,10),(4,18),.7,**LEAF),ball((3.6,20),2,3,**LEAF),rod((15,10),(21,17),.7,**LEAF),ball((21.6,19),2,3,**LEAF)]
def blowpipe(): return [rod((16,6),(16,44),3.2,3.2,material="Leaf"),]+[box(12.2,y,19.8,y+1.6,material="Leaf") for y in(12,26,36)]+[ball((16,5.4),3.4,1.8,colour=OUTLINE),poly([(12,10),(4,4),(7,12)],material="Fire",bevel=.4),poly([(12,12),(3,11),(8,16)],material="Spark",bevel=.4)]
def rod_(): return [rod((20,46),(13,8),2,1.1,surface="grain",**WOOD),rod((13,8),(6,3),1.1,.6,**WOOD),rod((6,3),(4,24),.35,colour=P["Bone"][2],seam=False),ring((4.4,27),2.6,1.5,material="Stone",raised=True),ball((20,31),4.6,4.6,material="Stone",raised=True),ball((20,31),1.8,1.8,colour=OUTLINE)]
def parasol():  # the castaway 120x136
    o=[poly([(57,120),(63,120),(60,133)],bevel=.8,material="Bone"),rod((60,40),(60,122),2.8,2.6,surface="grain",seed=3,material="Bone")]
    for y in(88,104): o.append(box(56,y,64,y+4,surface="wrap",material="Leaf"))
    # canopy: eight panels
    n=8; top=(60,6); L=4;Rr=116
    def rim(u): 
        x=L+(Rr-L)*u; return (x,52-7*math.sin(math.pi*u)*-.0+ (0))
    o.append(ball((60,53),55,9,colour=OUTLINE,seam=False))
    def arc(u):  # outline of the dome
        a=math.pi*(1-u); return (60+56*math.cos(a),50-43*math.sin(a))
    for k in range(n):
        u0,u1=k/n,(k+1)/n
        x0=60-56*math.cos(math.pi*u0); x1=60-56*math.cos(math.pi*u1)
        pts=[top]
        for t in range(0,7): 
            v=t/6; f=.5; 
            pts.append((60+(x0-60)*math.sin(v*math.pi/2),6+46*(1-math.cos(v*math.pi/2))))
        for t in range(1,6):
            v=t/6; pts.append((x0+(x1-x0)*v,52-3.4*math.sin(math.pi*v)))
        for t in range(6,-1,-1):
            v=t/6; pts.append((60+(x1-60)*math.sin(v*math.pi/2),6+46*(1-math.cos(v*math.pi/2))))
        if k==5:  # a torn panel
            pts=pts[:9]+[(x0+(x1-x0)*.3,46),(x0+(x1-x0)*.5,36),(x0+(x1-x0)*.62,47)]+pts[11:]
        o.append(poly(pts,bevel=1.1,surface="worn",seed=k,material="Fire" if k%2==0 else "Bone"))
    o+=[ball((60,5),3.4,3.6,**WOOD)]
    # jungle grown over it
    r=random.Random(3)
    for k in range(9): x=r.uniform(12,46); y=52-44*math.sqrt(max(0,1-((x-60)/56)**2))+r.uniform(1,7); o.append(ball((x,y),4.2,2.8,surface="vein",**LEAF))
    o+=[rod((16,48),(14,66),1,**LEAF),ball((14,68),2.6,3.4,**LEAF),rod((30,50),(31,62),1,**LEAF),ball((31,64),2.4,3,**LEAF)]
    return o
# gardens
def hedge(w,h=36):
    r=random.Random(w); o=[box(1,3,w-1,h-1,corner=3,bevel=2.4,surface="speckle",seed=w,**LEAF),box(2,3.6,w-2,11,corner=2.4,bevel=1,colour="#76883f",seam=False)]
    for k in range(w//3): o.append(ball((r.uniform(3,w-3),r.uniform(13,h-4)),2.2,1.6,**LEAF))
    return o
def topiary(): return [box(10,50,30,62,corner=1.4,bevel=1.2,material="Skin"),box(8,48,32,52,corner=1,material="Skin"),rod((20,30),(20,50),1.8,**WOOD),ball((20,36),12,11,lean=1,surface="speckle",**LEAF),ball((20,18),9,8.6,lean=1,surface="speckle",**LEAF),poly([(14,11),(20,-1),(26,11)],bevel=1.4,surface="speckle",**LEAF)]
def bed(mat): 
    r=random.Random(5); o=[ball((40,22),38,19,material="Stone",raised=True),ball((40,22),35,16.6,surface="pores",**WOOD)]
    for k in range(34):
        a=r.uniform(0,6.28);d=math.sqrt(r.uniform(0,1)); x,y=40+31*d*math.cos(a),21+13*d*math.sin(a)
        o+=[ball((x+1.6,y+2.6),2.4,1.4,**LEAF),ball((x,y),2.9,2.5,material=mat),ball((x,y),.9,.8,colour=P["Bone"][2],seam=False)]
    return o
def shears(): # 92x128 the Shears, open
    I=dict(material="Bone"); o=[]
    for m in(-1,1):
        X=lambda x:46+m*x
        o+=[poly([(X(-3),66),(X(6),60),(X(27),10),(X(30),0),(X(20),8),(X(3),48)],bevel=2,surface="streak" if 0 else "worn",seed=3+m,**I),rod((X(2),62),(X(-15),92),3.6,3.2,surface="grain",seed=m+5,**WOOD),rod((X(-15),92),(X(-17),118),3.4,3,surface="wrap",material="Fire")]
    return o+[ball((46,62),8.4,8.4,material="Stone",raised=True),ball((46,62),3,3,colour=OUTLINE,seam=False)]
def rake(): return [rod((16,18),(16,46),1.7,surface="grain",**WOOD),box(5,13,27,17,**IRON)]+[rod((x,13),(x,5),1,.7,**IRON) for x in(6.6,11.2,16,20.8,25.4)]
def can(): return [rod((15,34),(15,46),1.8,surface="grain",**WOOD),box(7,14,24,35,corner=2,bevel=1.6,surface="worn",material="Water"),rod((24,28),(31,14),1.8,material="Water"),ball((31,12),3,2.6,material="Water"),ring((8,22),6.4,4.6,material="Water")]
def statue(): return [box(6,50,42,64,corner=1.4,bevel=1.4,surface="worn",**IRON),poly([(14,50),(17,26),(31,26),(34,50)],bevel=1.8,surface="worn",**IRON),ball((24,24),8,6,**IRON),poly([(8,24),(18,20),(23,2),(30,6),(31,20),(40,24)],bevel=1.6,surface="worn",**IRON)]
# castle
def armour(): return [box(8,58,28,63,**IRON),box(13,40,17,59,corner=1,**IRON),box(19,40,23,59,corner=1,**IRON),poly([(9,22),(27,22),(25,42),(11,42)],bevel=1.8,**IRON),ball((8,24),4,5,**IRON),ball((28,24),4,5,**IRON),ball((18,14),7,8,**IRON),box(12,12.4,24,15,colour=OUTLINE,seam=False),poly([(17,7),(19,7),(24,-1),(13,1)],material="Fire",bevel=.5)]
def table(): return [box(6,22,12,38,**WOOD),box(68,22,74,38,**WOOD),box(2,10,78,26,corner=1.6,bevel=1.6,surface="board",**WOOD),box(14,8,66,24,material="Fire",surface="worn"),ball((26,14),5,2.6,material="Bone"),ball((54,16),5,2.6,material="Bone"),rod((40,14),(40,4),1.6,material="Bone")]+flame(40,3,.6)
def throne(): return [box(8,4,44,66,corner=3,bevel=2,surface="board",**WOOD),box(13,10,39,42,corner=2,material="Fire"),box(6,40,46,50,corner=1.4,**WOOD),box(11,42,41,48,material="Fire"),box(6,30,11,52,**WOOD),box(41,30,46,52,**WOOD),ball((10,4),3.4,3.4,material="Spark"),ball((42,4),3.4,3.4,material="Spark")]
def cane(): return [rod((16,14),(16,44),1.8,1.6,colour=None,material="Stone",raised=True),ring((12,10),6,3,material="Spark"),box(13.6,18,18.4,21,material="Spark"),ball((16,45),2,2,material="Spark")]
def duster(): return [rod((16,24),(16,46),1.8,surface="grain",**WOOD)]+[ball((16+dx,14+dy),6.4,7,surface="strands",seed=k,material="Bone") for k,(dx,dy) in enumerate(((-6,2),(6,2),(0,-5),(0,4)))]
for n,f,w,h in(("palm",palm,96,118),("fern",fern,52,42),("bigleaf",bigleaf,48,56),("jtrunk",jtrunk,64,98),("drift",drift,56,26),("shell",shell,24,20),("sandcastle",castle,48,48),("towel",towel,60,34),("paddle",paddle,32,50),("rainstick",rainstick,32,50),("blowpipe",blowpipe,32,48),("fishrod",rod_,32,50),("parasol",parasol,120,136),
  ("hedge64",lambda:hedge(64),64,38),("hedge32",lambda:hedge(32,60),32,62),("topiary",topiary,40,64),("bed_fire",lambda:bed("Fire"),80,44),("bed_ice",lambda:bed("Ice"),80,44),("bed_arc",lambda:bed("Arc"),80,44),("shears",shears,92,124),("rake",rake,32,50),("can",can,36,50),("statue",statue,48,66),
  ("armour",armour,36,66),("table",table,80,42),("throne",throne,52,68),("cane",cane,32,50),("duster",duster,32,50)): save(n,f(),w,h)
def hx(s): return np.array([int(s[i:i+2],16) for i in(1,3,5)],float)
def noise(h,w,s,seed):
    r=np.random.default_rng(seed); g=r.random((h//s+3,w//s+3)); y=np.arange(h)/s; x=np.arange(w)/s
    yi=y.astype(int);xi=x.astype(int);fy=(y-yi)[:,None];fx=(x-xi)[None]; fy=fy*fy*(3-2*fy);fx=fx*fx*(3-2*fx)
    a=g[yi][:,xi];b=g[yi][:,xi+1];c=g[yi+1][:,xi];d=g[yi+1][:,xi+1]
    return (a*(1-fx)+b*fx)*(1-fy)+(c*(1-fx)+d*fx)*fy
def sea(name,W,H,depth,wave=None):  # the sea along the bottom, at 2x
    w,h=W*2,H*2; Y,X=np.mgrid[0:h,0:w].astype(float)
    n=noise(h,w,60,1)*.6+noise(h,w,22,2)*.3+noise(h,w,8,3)*.1
    shore=h-depth*2+26*np.sin(X/150)+14*np.sin(X/61+1)+(n-.5)*34
    d=Y-shore; im=np.zeros((h,w,4))
    def put(m,c,a=255): im[m]=[*hx(c),a]
    put(d>-26,"#a8875c")      # wet sand
    put(d>0,"#6fdcc0"); put(d>16,"#3fb9a8"); put(d>54,"#1e9c8c"); put(d>120,"#17776f"); put(d>200,"#125d5a")
    foam=(d>0)&(d<5+4*np.sin(X/23)); put(foam,"#f4f1ea")
    for k,(o,am) in enumerate(((34,9),(78,12),(150,10))):
        q=d-o-am*np.sin(X/(37+k*9)+k); put((q>0)&(q<2.5)&(noise(h,w,26,8+k)>.42),"#c4f6f2" if k<2 else "#1e9c8c")
    if wave:  # one wave running up the sand
        e=Y-(wave*2+20*np.sin(X/120+.6)+10*np.sin(X/43))
        up=(e>0)&(d<=0); im[up]=[*hx("#4fcbb8"),205]; m=up&(e>34); im[m]=[*hx("#7fe0cc"),150]
        m=up&(e<9+4*np.sin(X/17)); im[m]=[*hx("#f4f1ea"),255]; m=up&(e>14)&(e<18)&(noise(h,w,18,4)>.45); im[m]=[*hx("#f4f1ea"),255]
        s=up&(e>40)&(noise(h,w,7,5)>.7); im[s]=[*hx("#c4f6f2"),200]
    Image.fromarray(im.astype(np.uint8)).save(R/f"art/mock/{name}@2x.png")
sea("sea_beach",960,640,120,392); sea("sea_boss",960,640,110,470)
def checker(name,W,H):
    w,h=W*2,H*2; Y,X=np.mgrid[0:h,0:w]; s=64
    t=((X//s+Y//s)%2); a=hx("#5a5468");b=hx("#3f3b52"); im=np.where(t[...,None]==0,a,b)
    n=noise(h,w,34,3)[...,None]; im=im*(.93+.14*n); g=((X%s)<2)|((Y%s)<2); im[g]=hx("#2f2b40"); l=(((X%s)==2)|((Y%s)==2))&(t==0); im[l]=hx("#6d6780")
    c=(abs(Y-h/2-8)<74); red=hx("#6e2a34"); im[c]=red*(.92+.16*noise(h,w,16,9)[...,None][c]); e=c&(abs(Y-h/2-8)>62)&(abs(Y-h/2-8)<67); im[e]=hx("#b8801f")
    Image.fromarray(im.astype(np.uint8)).save(R/f"art/mock/{name}@2x.png")
checker("checker",896,420)
def wall(name,W):
    w,h=W*2,208; Y,X=np.mgrid[0:h,0:w]; im=np.zeros((h,w,3)); im[:]=hx("#4a4463"); row=Y//26; off=(row%2)*26; j=((Y%26)<2)|(((X+off)%52)<2); im*= (.94+.12*noise(h,w,20,2)[...,None]); im[j]=hx("#35304c"); im[h-14:]=hx("#2b2840"); im[h-16:h-14]=hx("#7a7694"); im[:8]=hx("#2b2840")
    for cx in range(150,w,300):
        dx=abs(X-cx); top=34+np.sqrt(np.clip(1-(dx/40.)**2,0,1))*-22
        o=(dx<46)&(Y<176)&(Y>top-6+0*X)&(Y>10); im[o]=hx("#2b2840"); g=(dx<38)&(Y<168)&(Y>top+4); sky=hx("#1c2350")*(1-(Y/200.))[...,None]+hx("#4c5a9c")*(Y/200.)[...,None]; im[g]=sky[g]
        m=((X-cx-8)**2+(Y-62)**2<190); im[m&g]=hx("#f4f1ea"); b=g&((dx<2)|((Y%44)<3)); im[b]=hx("#2b2840")
        for bx in(cx+150,):
            q=(abs(X-bx)<26)&(Y>16)&(Y<150-abs(X-bx)*.0+(abs(X-bx))*-.7+18); im[q]=hx("#6e2a34"); q2=q&(abs(X-bx)>21); im[q2]=hx("#b8801f"); q3=q&((X-bx)**2+(Y-76)**2<150); im[q3]=hx("#f2c230")
    Image.fromarray(im.astype(np.uint8)).save(R/f"art/mock/{name}@2x.png")
wall("castlewall",896)

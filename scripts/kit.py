"""Whole silhouette first, lit as one body, flat planes, no texture. Art pixels, foot at (0,0), y down."""
import math, sys, re
import numpy as np
from PIL import Image, ImageDraw
INK=(0x14,0x12,0x1f)
def _h(s): return [tuple(int(x[i:i+2],16) for i in (1,3,5)) for x in s.split()]
PAL=dict(Stone=_h('#2b2840 #4a4663 #7a7694'),Bone=_h('#a39fb8 #d4d0e0 #f4f1ea'),Fire=_h('#8f2d2a #e0592f #ffa23c'),
 Spark=_h('#b8801f #f2c230 #fff3a6'),Wood=_h('#3d2a2e #7a4a35 #b27a4a'),Skin=_h('#8a5a44 #d99a74 #f5cfa8'),Leaf=_h('#2f4022 #5b7233 #a0ad55'),
 Oil=_h('#211a1e #4a3729 #b88a3e'),Ink=[INK]*3)
W,H,OX,OY=460,440,230,410
SS=4
def curve(pts,closed=False,steps=10):
    n=len(pts);out=[]
    for i in range(n if closed else n-1):
        p=[pts[(i+k)%n] if closed else pts[min(n-1,max(0,i+k))] for k in(-1,0,1,2)]
        for s in range(steps):
            t=s/steps
            out.append(tuple(.5*(2*p[1][a]+(p[2][a]-p[0][a])*t+(2*p[0][a]-5*p[1][a]+4*p[2][a]-p[3][a])*t*t+(3*p[1][a]-p[0][a]-3*p[2][a]+p[3][a])*t**3) for a in(0,1)))
    if not closed: out.append(tuple(pts[-1]))
    return out
def _down(im): return np.asarray(im.resize((W,H),Image.BOX))>127
def poly(pts,smooth=False):
    if smooth: pts=curve(pts,True)
    im=Image.new('L',(W*SS,H*SS));ImageDraw.Draw(im).polygon([((x+OX)*SS,(y+OY)*SS) for x,y in pts],fill=255)
    return _down(im)
def limb(pts,radii,smooth=True):
    line=curve(pts) if smooth else [(a[0]+(b[0]-a[0])*k/20,a[1]+(b[1]-a[1])*k/20) for a,b in zip(pts,pts[1:]) for k in range(21)]
    im=Image.new('L',(W*SS,H*SS));d=ImageDraw.Draw(im);n=len(line)-1
    def r(i):
        at=i/n*(len(radii)-1);k=min(len(radii)-2,int(at));return radii[k]+(radii[k+1]-radii[k])*(at-k)
    for i in range(n+1):
        a=line[max(0,i-1)];b=line[i]
        m=max(1,int(math.hypot(b[0]-a[0],b[1]-a[1])*2))
        for s in range(m+1):
            x=a[0]+(b[0]-a[0])*s/m;y=a[1]+(b[1]-a[1])*s/m;q=r(max(0,i-1+s/m))
            d.ellipse([(x-q+OX)*SS,(y-q+OY)*SS,(x+q+OX)*SS,(y+q+OY)*SS],fill=255)
    return _down(im)
def disc(c,rx,ry=None,turn=0):
    ry=ry or rx
    return poly([(c[0]+math.cos(t)*rx*math.cos(turn)-math.sin(t)*ry*math.sin(turn),c[1]+math.cos(t)*rx*math.sin(turn)+math.sin(t)*ry*math.cos(turn)) for t in [k*math.tau/40 for k in range(40)]])
def shift(m,dx,dy):
    dx,dy=int(round(dx)),int(round(dy));o=np.zeros_like(m)
    o[max(0,dy):H+min(0,dy),max(0,dx):W+min(0,dx)]=m[max(0,-dy):H+min(0,-dy),max(0,-dx):W+min(0,-dx)];return o
def grow(m,r=1):
    for _ in range(r): m=m|shift(m,1,0)|shift(m,-1,0)|shift(m,0,1)|shift(m,0,-1)
    return m
class T:
    """turn, scale, put"""
    def __init__(s,at=(0,0),turn=0,k=1,flip=1): s.at,s.t,s.k,s.f=at,turn,k,flip
    def __call__(s,p):
        if isinstance(p,list): return [s(q) for q in p]
        x,y=p[0]*s.k*s.f,p[1]*s.k;c,n=math.cos(s.t),math.sin(s.t);return (s.at[0]+x*c-y*n,s.at[1]+x*n+y*c)
class Body:
    """Paint back to front. Every shape is cut from the one body, and the whole is lit once at the end."""
    def __init__(s):
        s.m=np.full((H,W),-1,int);s.l=np.ones((H,W),int);s.cut=np.zeros((H,W),bool);s.glow=[]; s.fix=np.zeros((H,W),bool);s.names=list(PAL);s.back=np.zeros((H,W),bool)
    def add(s,mask,mat,level=1,sh=0,hi=0,line=False,fix=False,cast=0,within=None):
        """sh: shadow on the lower right, that many px. hi: light on the upper left. cast: shadow thrown on what lies behind. line: ink round it"""
        if within is not None: mask=mask&within
        have=s.m>=0
        if cast:
            c=shift(mask,cast*.6,cast)&have&~mask&~s.fix; s.l[c]=0
        if line:
            r=grow(mask)&~mask&have; s.m[r]=s.names.index('Ink'); s.l[r]=1
        s.m[mask]=s.names.index(mat);s.l[mask]=level;s.fix[mask]=fix
        if sh: s.l[mask&~shift(mask,-sh,-sh*.55)]=0
        if hi: s.l[mask&~shift(mask,hi,hi*.7)&(s.l==1)]=2
        return mask
    def shade(s,mask,level=0,mat=None):
        mask=mask&(s.m>=0)&~s.fix
        if mat: mask=mask&(s.m==s.names.index(mat))
        s.l[mask]=level
    def erase(s,mask): s.m[mask]=-1
    def whole(s,sh,mat=None):
        """the body's own shadow, over every part"""
        u=s.m>=0; s.shade(u&~shift(u,-sh,-sh*.5),0,mat)
    def image(s,outline=True):
        o=np.zeros((H,W,4),np.uint8)
        for i,n in enumerate(s.names):
            for L in range(3):
                k=(s.m==i)&(s.l==L); o[k]=(*PAL[n][L],255)
        if outline:
            u=s.m>=0; r=grow(u)&~u; o[r]=(*INK,255)
        return Image.fromarray(o,'RGBA')
def along(pts,t):
    l=curve(pts);i=min(len(l)-2,int(t*(len(l)-1)));a,b=l[i],l[i+1];d=math.hypot(b[0]-a[0],b[1]-a[1]) or 1
    return a,((b[0]-a[0])/d,(b[1]-a[1])/d)
def sheet(items,path,bg=(84,92,58),scale=1,cols=None):
    ims=[i.image() if isinstance(i,Body) else i for i in items];cols=cols or len(ims)
    rows=(len(ims)+cols-1)//cols;b=Image.new('RGB',(W*cols,H*rows),bg)
    for k,i in enumerate(ims): b.paste(i,(k%cols*W,k//cols*H),i)
    b=b.resize((b.width*scale,b.height*scale),0);b.save(path)

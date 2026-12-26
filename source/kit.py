import numpy as np
from PIL import Image
from scipy import ndimage as nd
INK=(20,18,31)
def hx(s): s=s.lstrip('#'); return tuple(int(s[i:i+2],16) for i in (0,2,4))
def ramp(*a): return np.array([hx(x) for x in a],float)
class Can:
    def __init__(s,w,h): s.w,s.h=w,h; s.c=np.zeros((h,w,4)); s.yy,s.xx=np.mgrid[0:h,0:w].astype(float)
    def put(s,mask,rgb):
        m=mask.astype(bool); rgb=np.asarray(rgb,float)
        if rgb.ndim==1: s.c[m,:3]=rgb
        else: s.c[m,:3]=rgb[m]
        s.c[m,3]=255
    def dark(s,mask,k,tint=(1,1,1)):
        m=mask&(s.c[...,3]>0); s.c[m,:3]*=np.array(tint)*k
    def outline(s,col=INK):
        a=s.c[...,3]>0; o=nd.binary_dilation(a)&~a; s.put(o,col)
    def paste(s,o,x,y):
        x,y=int(x),int(y); x0,y0=max(0,x),max(0,y); x1,y1=min(s.w,x+o.w),min(s.h,y+o.h)
        if x1<=x0 or y1<=y0: return
        p=o.c[y0-y:y1-y,x0-x:x1-x]; m=p[...,3]>0; s.c[y0:y1,x0:x1][m]=p[m]
    def save(s,f): Image.fromarray(np.clip(s.c,0,255).round().astype('uint8'),'RGBA').save(f)
def noise(h,w,sc,seed,oct=1):
    r=np.random.default_rng(seed); out=0;amp=1;tot=0
    for o in range(oct):
        g=max(1.5,sc/2**o); gh,gw=int(h/g)+4,int(w/g)+4
        n=r.random((gh,gw)); y=np.arange(h)/g; x=np.arange(w)/g
        c=nd.map_coordinates(n,np.meshgrid(y+1,x+1,indexing='ij'),order=3,mode='nearest'); out=out+c*amp;tot+=amp;amp*=.5
    return out/tot
def smin(ds,k):
    s=None
    for d in ds:
        e=np.exp(np.clip(-d/k,-60,60)); s=e if s is None else s+e
    return -k*np.log(s+1e-30)
def capsule(xx,yy,x0,y0,x1,y1,r0,r1):
    dx,dy=x1-x0,y1-y0; L=dx*dx+dy*dy+1e-9
    t=np.clip(((xx-x0)*dx+(yy-y0)*dy)/L,0,1)
    return np.hypot(xx-x0-dx*t,yy-y0-dy*t)-(r0+(r1-r0)*t)
def circ(xx,yy,x,y,rx,ry=None):
    ry=ry or rx; return (np.hypot((xx-x)/rx,(yy-y)/ry)-1)*min(rx,ry)
def poly(xx,yy,pts):
    im=Image.new('1',(xx.shape[1],xx.shape[0]));from PIL import ImageDraw
    ImageDraw.Draw(im).polygon([(p[0]-xx[0,0],p[1]-yy[0,0]) for p in pts],fill=1); m=np.array(im)
    return np.where(m,-nd.distance_transform_edt(m),nd.distance_transform_edt(~m))
def bevel(sdf,R,H=None):
    H=H or R; d=np.clip(-sdf/R,0,1); return H*np.sqrt(np.clip(1-(1-d)**2,0,1))
def lab(height,rmp,th,sm=.8,k=1.,extra=0,light=(-.5,-.62,.6)):
    h=nd.gaussian_filter(height,sm) if sm else height
    gy,gx=np.gradient(h); n=np.sqrt(gx*gx+gy*gy+1/k**2)
    l=(-gx*light[0]-gy*light[1]+light[2]/k)/n+extra
    return l
def tone(v,rmp,th,clean=3):
    i=np.zeros(v.shape,int)
    for t in th: i+=v>t
    if clean: i=nd.median_filter(i,clean)
    return rmp[np.clip(i,0,len(rmp)-1)]
def wax(c,sdf,rmp,R=9,H=None,th=(-.05,.28,.62,.88),shadow=(5,7),sk=.6,seam=True,extra=0,spec=True,sm=1.1):
    """one run of wax over what is on c"""
    m=sdf<0
    if shadow:
        sh=nd.shift(m.astype(float),(shadow[1],shadow[0]),order=0)>.5
        c.dark(sh&~m,sk)
    l=lab(bevel(sdf,R,H),rmp,th,sm,extra=extra)
    c.put(m,tone(l,rmp,th))
    if seam:
        edge=m&~nd.binary_erosion(m); low=edge&(l<.45); c.put(low,rmp[0]*.62)
    if spec:
        s=m&(l>.955)&(sdf<-2.0)&(sdf>-R*.8); s=nd.binary_opening(s,np.ones((2,1))); c.put(s,rmp[-1]*.35+np.array([255,252,240])*.65)
def drips(c,rng,x0,x1,top,lo,hi,n,r=(4,8),k=5,wob=0):
    ds=[]
    for i in range(n):
        x=rng.uniform(x0,x1); rr=rng.uniform(*r); y=rng.uniform(lo,hi); t=top(x) if callable(top) else top
        ds.append(capsule(c.xx,c.yy,x,t,x+rng.uniform(-wob,wob),y,rr*.72,rr))
    return ds
W_IV=ramp('#5b3a35','#8c6048','#bd9366','#e2c48f','#f7e6bd')
W_OC=ramp('#4b2b2a','#75452f','#a06a34','#c79448','#e6c070')
W_RD=ramp('#2f1220','#54182a','#7c2630','#a43f38','#cf6a50')
W_VI=ramp('#1f1a35','#332a50','#4d3f6c','#6f5d8c','#9b8ab0')
W_OL=ramp('#2c2027','#463034','#634540','#83604f','#a58264')
def candle(c,x,y,h,r=6,rmp=W_IV,lit=True,seed=0):
    rng=np.random.default_rng(seed)
    b=np.maximum(np.abs(c.xx-x)-r,np.abs(c.yy-(y-h/2))-h/2)
    top=y-h; lip=nd.gaussian_filter((np.abs(c.xx-x)<=r).astype(float),0)*0
    m=(np.abs(c.xx-x)<=r)&(c.yy<=y)&(c.yy>=top+np.sin((c.xx-x)*.9+seed)*1.2)
    l=1-((c.xx-x+r*.45)/r*.75)**2; l=l-(c.xx-x)/r*.18
    glow=np.clip(1-(c.yy-top)/26,0,1)*(.35 if lit else 0)
    c.put(m,tone(l+glow,rmp,(.1,.45,.75,1.02),0))
    e=m&~nd.binary_erosion(m,np.ones((1,3))); c.put(e&(c.xx>x),rmp[0]); c.put(e&(c.xx<x),rmp[1])
    for i in range(rng.integers(1,4)):
        dx=rng.uniform(-r,r); wax(c,capsule(c.xx,c.yy,x+dx,top+2,x+dx,top+rng.uniform(.2,.75)*h,1.6,2.6),rmp,R=2.6,shadow=None,sm=.6,spec=False)
    c.put((np.abs(c.xx-x)<=1)&(c.yy<top+1)&(c.yy>top-5),INK)
    if lit: flame(c,x,top-4,.72+r/18)
def flame(c,x,y,s=1.):
    def tear(w,h,oy):
        t=(y-oy-c.yy)/h; ww=w*np.sqrt(np.clip(t+.12,0,1))*np.clip(1-t,0,1)**.75*1.75
        return (np.abs(c.xx-x-np.sin(t*3)*1.2*s)<=ww)&(t>-.12)&(t<1)
    c.put(tear(6.5*s,24*s,0),hx('e0592f')); c.put(tear(5*s,19*s,.5),hx('ffa23c')); c.put(tear(3.3*s,13*s,1),hx('fff3a6'))
class Win(Can):
    def __init__(s,c,x0,y0,x1,y1):
        ox,oy=c.xx[0,0],c.yy[0,0]; x0,x1,y0,y1=x0-ox,x1-ox,y0-oy,y1-oy
        x0,y0,x1,y1=[int(v) for v in(max(0,x0),max(0,y0),min(c.w,x1),min(c.h,y1))]
        s.w,s.h=x1-x0,y1-y0; s.c=c.c[y0:y1,x0:x1]; s.yy,s.xx=c.yy[y0:y1,x0:x1],c.xx[y0:y1,x0:x1]
_candle=candle
def candle(c,x,y,h,r=6,rmp=W_IV,lit=True,seed=0): _candle(Win(c,x-r*2-14,y-h-46,x+r*2+14,y+12),x,y,h,r,rmp,lit,seed)
def solid(c,sdf,rmp,R=6,th=(-.05,.3,.68,.9),shadow=(3,5),sk=.6,out=True,H=None,sm=.9,extra=0):
    m=sdf<0
    if shadow:
        sh=nd.shift(m.astype(float),(shadow[1],shadow[0]),order=0)>.5; c.dark(sh&~m,sk)
    l=lab(bevel(sdf,R,H),None,None,sm,extra=extra); c.put(m,tone(l,rmp,th))
    if out: c.put((sdf>=0)&(sdf<1.4),INK)
def rect(c,x,y,w,h,a=0,rr=3):
    X,Y=c.xx-x,c.yy-y; u=X*np.cos(a)+Y*np.sin(a); v=-X*np.sin(a)+Y*np.cos(a)
    qx,qy=np.abs(u)-w/2+rr,np.abs(v)-h/2+rr
    return np.hypot(np.maximum(qx,0),np.maximum(qy,0))+np.minimum(np.maximum(qx,qy),0)-rr,u,v
BRASS=ramp('#3a2618','#6b4722','#a3742c','#d8a848','#f6e096')
SILV=ramp('#23242f','#464a5c','#747a8d','#a9afbf','#e2e6ee')
WD=ramp('#241720','#3f2a2e','#65423a','#8f6348','#bb8a60')
CHINA=ramp('#5a5870','#8e8ca4','#c0bfd0','#e4e3ec','#ffffff')
ROBE=ramp('#141225','#1f1b38','#2d2750','#40386c','#5b5190')
RUST=ramp('#2f1220','#571a2a','#852a33','#ad4640','#d57458')
PAPER=ramp('#6d5f5c','#9d8b7c','#c6b498','#e2d3b2','#f6ecd0')

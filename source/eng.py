"""A fast sketch renderer on Spellmerge's rules (docs/STYLE.md): palette ramps, light from the top left,
hard shades, dark outline and seams; glows and light are effects laid over it."""
import math, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd
REPO='/home/user/spellmerge'
hx=lambda s:np.array([int(s.lstrip('#')[i:i+2],16) for i in (0,2,4)],float)
PAL={n.split(' ')[0]+(n.split(' ')[1] if n.startswith('Player') else ''):[hx(a),hx(b),hx(c)] for n,a,b,c in re.findall(r"^\| \*\*([^*]+)\*\*[^|]*\| `(#[0-9a-f]{6})` \| `(#[0-9a-f]{6})` \| `(#[0-9a-f]{6})` \|",open(REPO+'/docs/STYLE.md').read(),re.M)}
OUT=hx('14121f'); L=np.array([-.55,-.62,.56]); L/=np.linalg.norm(L)
def curve(p,closed=False,steps=9):
    p=[np.array(q,float) for q in p]; n=len(p); o=[]
    for i in range(n if closed else n-1):
        a,b,c,d=[p[(i+k)%n] if closed else p[min(n-1,max(0,i+k))] for k in (-1,0,1,2)]
        for s in range(steps):
            t=s/steps; o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    if not closed: o.append(p[-1])
    return np.array(o)
class Pic:
    """camera: world units -> pixels. (cx,cy) is the world point at the top left, S px a unit."""
    def __init__(s,W,H,S=2.,cx=0,cy=0,bg=None):
        s.W,s.H,s.S,s.c=W,H,S,np.array([cx,cy],float); s.img=np.zeros((H,W,3)); s.a=np.zeros((H,W),bool)
        s.glow=np.zeros((H,W,3)); s.lm=np.ones((H,W,3)); s.g=None; s.T=[]
        if bg is not None: s.img[:]=bg; s.a[:]=True
        s.Y,s.X=np.mgrid[0:H,0:W].astype(float)
    # --- a group is one body: its parts get seams, and one outline round the whole
    def begin(s): s.g=np.zeros((s.H,s.W),bool); s.sil=getattr(s,'sil',None)
    def end(s,outline=True,colour=OUT):
        g=s.g; s.last=g.copy()
        if outline:
            e=nd.binary_dilation(g,np.ones((3,3)))&~g; s.img[e]=colour; s.a|=e
        s.a|=g; s.g=None
        if getattr(s,'keep',None) is not None: s.keep|=s.last
    def push(s,at,turn=0.,k=1.,flip=1): s.T.append((np.array(at,float),turn,k,flip))
    def pop(s): s.T.pop()
    def px(s,p):
        q=np.atleast_2d(np.array(p,float))[:,:2].copy()
        for at,t,k,f in reversed(s.T):
            q=q*[k*f,k]; c,n=math.cos(t),math.sin(t); q=np.stack([q[:,0]*c-q[:,1]*n,q[:,0]*n+q[:,1]*c],1)+at
        return (q-s.c)*s.S
    def k(s): return s.S*math.prod([t[2] for t in s.T])
    def win(s,P,m):
        x0,y0=np.floor(P.min(0)-m).astype(int); x1,y1=np.ceil(P.max(0)+m).astype(int)+1
        x0,y0=max(0,x0),max(0,y0); x1,y1=min(s.W,x1),min(s.H,y1)
        return None if x1<=x0 or y1<=y0 else (y0,y1,x0,x1)
    def put(s,w,m,n,mat,lo=.22,hi=.76,seam=True,shift=None):
        """m mask, n normal field, in window w"""
        y0,y1,x0,x1=w; sl=np.s_[y0:y1,x0:x1]; l=n@L; i=np.where(l<lo,0,np.where(l>hi,2,1))
        if shift is not None: i=np.clip(i+shift,0,2)
        r=np.array(PAL[mat]); s.img[sl]=np.where(m[...,None],r[i],s.img[sl])
        if s.g is not None:
            if seam:
                e=nd.binary_dilation(m)&~m&s.g[sl]; s.img[sl][e]=OUT
            s.g[sl]|=m
        else: s.a[sl]|=m
    def polymask(s,P,w):
        y0,y1,x0,x1=w; im=Image.new('L',(x1-x0,y1-y0)); ImageDraw.Draw(im).polygon([(float(a-x0),float(b-y0)) for a,b in P],fill=1); return np.asarray(im)>0
    def mass(s,pts,mat,rim=5,lean=.7,smooth=True,wob=.16,lo=.36,hi=.8,seam=True,clip=None,shift=None):
        P=s.px(curve(pts,True) if smooth else pts); w=s.win(P,2)
        if w is None: return
        m=s.polymask(P,w)
        if clip is not None: m=m&clip[w[0]:w[1],w[2]:w[3]]
        if not m.any(): return
        r=max(1.,rim*s.k()); d,(iy,ix)=nd.distance_transform_edt(np.pad(m,1),return_indices=True); d=d[1:-1,1:-1]
        Y,X=np.mgrid[0:m.shape[0],0:m.shape[1]].astype(float); iy=iy[1:-1,1:-1]-1.;ix=ix[1:-1,1:-1]-1.
        q=np.clip(1-d/r,0,1)/np.maximum(d,1e-6); nx=(ix-X)*q*1.5; ny=(iy-Y)*q*1.5
        c=(P.min(0)+P.max(0))/2; h=np.maximum((P.max(0)-P.min(0))/2,1); gx=(X+w[2]-c[0])/h[0]; gy=(Y+w[0]-c[1])/h[1]
        K=s.k(); u=(X+w[2]-c[0])/K; v=(Y+w[0]-c[1])/K
        wv=wob*(np.sin(u*.31+v*.11)+.7*np.sin(v*.43-u*.17+2)+.5*np.sin((u+v)*.83))
        n=np.stack([nx+gx*lean+wv,ny+gy*lean+wv,np.ones_like(nx)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True)
        s.put(w,m,n,mat,lo,hi,seam,shift(u,v) if shift else None); return m
    def limb(s,pts,rad,mat,smooth=True,lo=.34,hi=.78,seam=True,grain=None,colour=None):
        C=curve(pts) if smooth and len(pts)>2 else np.array(pts,float); P=s.px(C); K=s.k(); t=np.linspace(0,len(rad)-1,len(P)); R=np.maximum(np.interp(t,range(len(rad)),rad)*K,.5)
        w=s.win(P,R.max()+2)
        if w is None: return
        y0,y1,x0,x1=w; Y,X=np.mgrid[y0:y1,x0:x1].astype(float); best=np.full(X.shape,1.); nx=np.zeros(X.shape); ny=nx*0; U=nx*0; V=nx*0; m=np.zeros(X.shape,bool); ln=0.
        for i in range(len(P)-1):
            a,b=P[i],P[i+1]; e=b-a; l2=e@e; l=math.sqrt(l2)
            rr=max(R[i],R[i+1])+1; xa,xb=int(max(x0,min(a[0],b[0])-rr)),int(min(x1,max(a[0],b[0])+rr+1)); ya,yb=int(max(y0,min(a[1],b[1])-rr)),int(min(y1,max(a[1],b[1])+rr+1))
            if xb<=xa or yb<=ya or l2<1e-9: ln+=l; continue
            sl=np.s_[ya-y0:yb-y0,xa-x0:xb-x0]; T=np.clip(((X[sl]-a[0])*e[0]+(Y[sl]-a[1])*e[1])/l2,0,1); r=R[i]+(R[i+1]-R[i])*T
            dx=X[sl]-a[0]-e[0]*T; dy=Y[sl]-a[1]-e[1]*T; q=np.hypot(dx,dy)/r; k=q<best[sl]
            best[sl]=np.where(k,q,best[sl]); m[sl]|=k; nx[sl]=np.where(k,dx/r,nx[sl]); ny[sl]=np.where(k,dy/r,ny[sl]); U[sl]=np.where(k,ln+T*l,U[sl]); V[sl]=np.where(k,(e[0]*dy-e[1]*dx)/l/r,V[sl]); ln+=l
        if colour is not None:
            s.img[y0:y1,x0:x1][m]=hx(colour) if isinstance(colour,str) else colour
            if s.g is not None: s.g[y0:y1,x0:x1]|=m
            return
        n=np.stack([nx,ny,np.full(X.shape,.75)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True); sh=None
        if grain: u=U/K; sh=-((np.sin(V*7+np.sin(u*.21)*1.6)>.86)&(np.sin(u*.33+V*3)>-.2)).astype(int)
        s.put(w,m,n,mat,lo,hi,seam,sh)
    def ball(s,c,rx,ry,mat=None,colour=None,lean=.8,seam=True,lo=.22,hi=.76,where=None):
        P=s.px([c]); K=s.k(); t=sum(a[1] for a in s.T); w=s.win(P,max(rx,ry)*K+2)
        if w is None: return
        y0,y1,x0,x1=w; Y,X=np.mgrid[y0:y1,x0:x1].astype(float); X=X-P[0,0];Y=Y-P[0,1]; f=math.prod([a[3] for a in s.T]); u=(X*math.cos(t)+Y*math.sin(t))*f/(rx*K); v=(-X*math.sin(t)+Y*math.cos(t))/(ry*K)
        q=u*u+v*v; m=q<=1
        if where is not None: m=m&where(u,v)
        if colour is not None:
            s.img[y0:y1,x0:x1][m]=hx(colour) if isinstance(colour,str) else colour
            if s.g is not None: s.g[y0:y1,x0:x1]|=m
            return
        n=np.stack([X/(rx*K)*lean,Y/(ry*K)*lean,np.sqrt(np.maximum(1-q,.0))+.15],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True); s.put(w,m,n,mat,lo,hi,seam)
    def line(s,pts,w,colour=OUT,smooth=True,clip=True):
        """a drawn line inside what is there"""
        P=s.px(curve(pts) if smooth and len(pts)>2 else pts); im=Image.new('L',(s.W,s.H)); d=ImageDraw.Draw(im); d.line([tuple(map(float,p)) for p in P],fill=1,width=max(1,round(w*s.k()))); m=np.asarray(im)>0
        if clip and s.g is not None: m=m&s.g
        s.img[m]=colour if not isinstance(colour,str) else (PAL[colour[:-1]][int(colour[-1])] if colour[-1] in '012' and colour[:-1] in PAL else hx(colour))
        if s.g is not None: s.g|=m
    def box(s,x0,y0,x1,y1,mat,rim=1.5,lean=.1,**kw): s.mass([(x0,y0),(x1,y0),(x1,y1),(x0,y1)],mat,rim=rim,lean=lean,smooth=False,wob=0,**kw)
    # --- light and effects
    def light(s,c,r,colour,power=1.):
        P=s.px([c])[0]; q=np.hypot(s.X-P[0],s.Y-P[1])/(r*s.k()); f=np.clip(1-q,0,1)**1.6; f=np.floor(f*14)/14; s.lm+=f[...,None]*(hx(colour)/255*power)
    def ambient(s,colour): s.lm=np.ones((s.H,s.W,3))*(hx(colour)/255)
    def shade(s):
        s.img=np.clip(s.img*s.lm,0,255); s.lm=np.ones((s.H,s.W,3))
    def add(s,m,colour,power=1.,wide=6):
        """a glowing mask"""
        c=hx(colour) if isinstance(colour,str) else colour; f=np.asarray(m,float)
        for r,p in ((wide,.9),(wide*2.6,.6)): s.glow+=nd.gaussian_filter(f,r*s.S/2)[...,None]*c*p*power
    def dot(s,c,r,colour,power=1.,wide=None,core='fffbe8'):
        P=s.px([c])[0]; K=s.k(); q=np.hypot(s.X-P[0],s.Y-P[1]); m=q<=r*K; s.img[m]=hx(colour); s.img[q<=r*K*.55]=hx(core); s.add(m,colour,power,wide or r*1.4)
    def ring(s,c,r,w,colour,power=.7,alpha=1.,gap=None,wide=5):
        P=s.px([c])[0]; K=s.k(); q=np.abs(np.hypot(s.X-P[0],s.Y-P[1])-r*K); m=q<=w*K/2
        if gap: a=np.arctan2(s.Y-P[1],s.X-P[0]); m&=np.sin(a*gap)>-.1
        s.img[m]=s.img[m]*(1-alpha)+hx(colour)*alpha; 
        if power: s.add(m*alpha,colour,power,wide)
    def disc(s,c,r,colour,alpha):
        P=s.px([c])[0]; m=np.hypot(s.X-P[0],s.Y-P[1])<=r*s.k(); s.img[m]=s.img[m]*(1-alpha)+hx(colour)*alpha
    def shot(s,at,d,r,mat='Spark',tail=30):
        a=np.array(at,float); d=np.array(d,float); d/=np.linalg.norm(d); C=[tuple(c.astype(int)) for c in PAL[mat]]; f=lambda c:'%02x%02x%02x'%c
        m=np.zeros((s.H,s.W),bool); P=s.px([a-d*tail,a]); im=Image.new('L',(s.W,s.H)); nn=np.array([-d[1],d[0]])*r*s.k()*.85; ImageDraw.Draw(im).polygon([tuple(map(float,P[0])),tuple(map(float,P[1]+nn)),tuple(map(float,P[1]-nn))],fill=1); m=np.asarray(im)>0
        s.img[m]=PAL[mat][1]; s.add(m,PAL[mat][1],.35,3); s.dot(a,r,f(C[1]),.9,r*1.1,f(C[2]))
    def bolt(s,a,b,seed,w=2.,colour='b4e82a',core='ffffff',jag=.16,power=1.):
        rng=np.random.default_rng(seed); P=[np.array(a,float),np.array(b,float)]; amp=np.linalg.norm(P[1]-P[0])*jag
        while np.linalg.norm(P[1]-P[0])>7:
            o=[P[0]]
            for u,v in zip(P,P[1:]): e=v-u; n=np.array([-e[1],e[0]])/(np.linalg.norm(e)+1e-6); o+=[(u+v)/2+n*rng.uniform(-1,1)*amp,v]
            P=o; amp*=.52
        Q=[tuple(map(float,p)) for p in s.px(P)]
        for ww,c in ((w*2.4,colour),(w,core)):
            im=Image.new('L',(s.W,s.H)); ImageDraw.Draw(im).line(Q,fill=1,width=max(1,round(ww*s.k())),joint='curve'); m=np.asarray(im)>0; s.img[m]=hx(c)
            if c==colour: s.add(m,colour,power,5)
    def beam(s,a,b,w,mat,power=1.):
        for ww,i in ((w,0),(w*.72,1),(w*.34,2)):
            P=s.px([a,b]); im=Image.new('L',(s.W,s.H)); ImageDraw.Draw(im).line([tuple(map(float,p)) for p in P],fill=1,width=max(1,round(ww*s.k()))); m=np.asarray(im)>0; s.img[m]=PAL[mat][i]
            if i==1: s.add(m,PAL[mat][1],.6*power,6)
    def sparks(s,c,r,n,mat,seed,up=0.,lo=.1):
        rng=np.random.default_rng(seed)
        for i in range(n):
            a=rng.uniform(0,math.tau); q=r*(lo+(1-lo)*rng.random()**.7); p=(c[0]+math.cos(a)*q,c[1]+math.sin(a)*q-up*rng.random()); P=s.px([p])[0].astype(int); z=rng.choice([1,2,2,3]) if s.S>=1.5 else rng.choice([1,1,2]); x,y=P
            if 0<=x<s.W-3 and 0<=y<s.H-3: s.img[y:y+z,x:x+z]=PAL[mat][rng.choice([1,2,2])]; s.glow[y:y+z,x:x+z]+=PAL[mat][1]*.6
    def smoke(s,c,r,n,seed,mat='Bone',alpha=.8,sy=.6,size=.3):
        rng=np.random.default_rng(seed); s.g=np.zeros((s.H,s.W),bool); old=s.img.copy()
        for i in range(n):
            a=rng.uniform(0,math.tau); q=r*rng.random()**.6; z=r*size*rng.uniform(.5,1.1)*(1.15-q/r*.6); s.ball((c[0]+math.cos(a)*q,c[1]+math.sin(a)*q*sy),z,z*.86,mat,seam=False,lo=.3,hi=.8)
        m=s.g; s.g=None; s.img=np.where(m[...,None],old*(1-alpha)+s.img*alpha,old)
    def lane(s,a,b,w,colour='e0592f',alpha=.22):
        """the game's warning: a faint wash between dotted edges"""
        a,b=np.array(a,float),np.array(b,float); e=(b-a)/np.linalg.norm(b-a); n=np.array([-e[1],e[0]])*w/2; P=s.px([a+n,b+n,b-n,a-n]); im=Image.new('L',(s.W,s.H)); ImageDraw.Draw(im).polygon([tuple(map(float,p)) for p in P],fill=1); m=np.asarray(im)>0; s.img[m]=s.img[m]*(1-alpha)+hx(colour)*alpha
        l=np.linalg.norm(b-a)
        for g in (1,-1):
            for t in np.arange(0,l,7): s.line([a+n*g+e*t,a+n*g+e*min(l,t+3.5)],1,hx('ffa23c'),False)
    def warn(s,c,r,alpha=.2): s.disc(c,r,'e0592f',alpha); s.ring(c,r,1.4,'ffa23c',.25,1,gap=max(8,int(r*.45)))
    def motes(s,n,seed,mat='Spark'):
        rng=np.random.default_rng(seed)
        for i in range(n): x,y=rng.integers(2,s.W-2),rng.integers(2,s.H-2); s.img[y,x]=s.img[y,x]*.3+PAL[mat][2]*.7
    def shadow(s,c,rx,ry,a=.45):
        P=s.px([c])[0]; m=((s.X-P[0])/(rx*s.k()))**2+((s.Y-P[1])/(ry*s.k()))**2<=1; s.img[m]*=1-a
    def paste(s,im,at,k=1.,turn=0.,flip=False,anchor=(.5,.5)):
        """RGBA art of 2 px a unit"""
        q=im
        if flip: q=q.transpose(Image.FLIP_LEFT_RIGHT)
        z=k*s.S/2
        if abs(z-1)>1e-3: q=q.resize((max(1,round(q.width*z)),max(1,round(q.height*z))),Image.NEAREST if z>=1 else Image.BOX)
        if turn: w0,h0=q.size; ax,ay=anchor; q=q.rotate(-math.degrees(turn),Image.NEAREST,expand=False,center=(w0*ax,h0*ay)) if False else q.rotate(-math.degrees(turn),Image.NEAREST,expand=True)
        P=s.px([at])[0]; x=round(P[0]-q.width*anchor[0]); y=round(P[1]-q.height*anchor[1]); A=np.asarray(q).astype(float)
        x0,y0,x1,y1=max(0,x),max(0,y),min(s.W,x+q.width),min(s.H,y+q.height)
        if x1<=x0 or y1<=y0: return
        A=A[y0-y:y1-y,x0-x:x1-x]; m=A[...,3]>110; s.img[y0:y1,x0:x1][m]=A[...,:3][m]; s.a[y0:y1,x0:x1]|=m
        if getattr(s,'keep',None) is not None: s.keep[y0:y1,x0:x1]|=m
    def done(s): return Image.fromarray(np.clip(s.img+s.glow,0,255).astype(np.uint8))
def rgba(im,mask): a=np.dstack([np.asarray(im),mask.astype(np.uint8)*255]); return Image.fromarray(a.astype(np.uint8),'RGBA')
FB=lambda z:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',z)
FR=lambda z:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',z)

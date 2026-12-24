import numpy as np, math
from PIL import Image, ImageDraw, ImageFilter
def hexc(s): s=s.lstrip('#'); return np.array([int(s[i:i+2],16) for i in (0,2,4)],float)
def ramp(*a): return np.array([hexc(x) for x in a])
COPPER=ramp('16090f','3a1019','77231a','bd461f','ec7a3a','ffbd96','fff1ec')
GREEN=ramp('071a1c','0d3536','17605a','2f8f7c','63c2a0','b4efcf','f4fff2')
IRON=ramp('0a0a18','15162b','262844','41456a','6d7396','b3bccd','f4f8ea')
CLOTH=ramp('120a18','2a1426','521f33','85303c','b94f4a','e79a7c','ffe9d8')
CLOUD=ramp('0b0a1c','131433','20264f','35437a','5f7a9c','b2cfa6','f4ffdc')
SLATE=ramp('090a19','10142b','1a2141','28345a','435680','7d98a6','dcf0c4')
BRICK=ramp('0c0813','1c111f','35202c','573238','84504a','c39a80','f4f0d0')
STONE=ramp('0b0b1b','161831','272b4b','3e456b','636d92','a3b4b4','eef8d2')
BONE=ramp('2b2840','5a5673','8f8ba6','c4c0d4','e6e3ea','f4f1ea','ffffff')
def lit(r,k=.34):
    """a material under the strike: its lights take the lightning's colour"""
    o=r.copy(); o[4]=r[4]*(1-k*.45)+hexc('d8ff7a')*k*.45; o[5]=r[5]*(1-k)+hexc('e2ff9a')*k; o[6]=hexc('fbffe8'); return o
LIME=hexc('b4e82a'); PALE=hexc('eeffa6'); OUT=hexc('0b0914')
def grid(W,H): return np.meshgrid(np.arange(W,dtype=float),np.arange(H,dtype=float))
def vnoise(x,y,seed=0):
    xi=np.floor(x).astype(np.int64); yi=np.floor(y).astype(np.int64); fx=x-xi; fy=y-yi
    fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
    def h(a,b):
        n=(a*374761393+b*668265263+seed*1442695041)&0xffffffff; n=((n^(n>>13))*1274126177)&0xffffffff
        return ((n^(n>>16))&0xffff)/65535.
    return (h(xi,yi)*(1-fx)+h(xi+1,yi)*fx)*(1-fy)+(h(xi,yi+1)*(1-fx)+h(xi+1,yi+1)*fx)*fy
def hash2(a,b,seed=0):
    a=a.astype(np.int64); b=b.astype(np.int64); n=(a*374761393+b*668265263+seed*1442695041)&0xffffffff
    n=((n^(n>>13))*1274126177)&0xffffffff; return ((n^(n>>16))&0xffff)/65535.
def fbm(x,y,o=5,seed=0):
    v=0;a=.5;t=0
    for i in range(o): v=v+a*vnoise(x*2**i,y*2**i,seed+i*7); t+=a; a*=.5
    return v/t
def blur(a,r):
    m=max(float(np.max(a)),1e-6)
    im=Image.fromarray((np.clip(a/m,0,1)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)); return np.asarray(im,float)/255*m
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def spline(p,n=14):
    p=np.array(p,float); q=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); o=[]
    for i in range(1,len(q)-2):
        for t in np.linspace(0,1,n,endpoint=False):
            a,b,c,d=q[i-1:i+3]; o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    o.append(p[-1]); return np.array(o)
class Sculpt:
    """A height map with materials, lit as one solid thing."""
    def __init__(s,W,H):
        s.W,s.H=W,H; s.X,s.Y=grid(W,H); s.h=np.full((H,W),-1e3); s.m=np.full((H,W),-1); s.part=np.zeros((H,W),int); s.np=0; s.mats=[]; s.dv=np.zeros((H,W)); s.gl=np.zeros((H,W))
    def mat(s,r):
        for i,x in enumerate(s.mats):
            if x is r: return i
        s.mats.append(r); return len(s.mats)-1
    def add(s,h,mask,r,newpart=True):
        k=mask&(h>s.h); s.h[k]=h[k]; s.m[k]=s.mat(r)
        if newpart: s.np+=1
        s.part[k]=s.np; return k
    def field(s,pts):
        """distance, along, side, for a line x,y,r"""
        P=np.array(pts,float); best=np.full(s.X.shape,1e9); D=best.copy(); U=D*0; V=D*0; R=D*0+1; L=0
        for a,b in zip(P[:-1],P[1:]):
            d=b[:2]-a[:2]; l=math.hypot(*d)
            if l<1e-6: continue
            m=max(a[2],b[2])+14
            x0,x1=int(max(0,min(a[0],b[0])-m)),int(min(s.W,max(a[0],b[0])+m+1)); y0,y1=int(max(0,min(a[1],b[1])-m)),int(min(s.H,max(a[1],b[1])+m+1))
            if x1<=x0 or y1<=y0: L+=l; continue
            sl=np.s_[y0:y1,x0:x1]; px=s.X[sl]-a[0]; py=s.Y[sl]-a[1]
            t=np.clip((px*d[0]+py*d[1])/l/l,0,1); r=a[2]+(b[2]-a[2])*t
            dx=px-d[0]*t; dy=py-d[1]*t; q=np.hypot(dx,dy); k=(q-r)<best[sl]
            best[sl]=np.where(k,q-r,best[sl]); D[sl]=np.where(k,q,D[sl]); R[sl]=np.where(k,r,R[sl]); U[sl]=np.where(k,L+t*l,U[sl]); V[sl]=np.where(k,np.sign(d[0]*py-d[1]*px)*q,V[sl]); L+=l
        return D,U,V,R
    def tube(s,pts,z,r,flat=1.,bump=None,newpart=True):
        D,U,V,R=s.field(pts); k=D<R; h=z+flat*np.sqrt(np.maximum(R*R-D*D,0))
        if bump is not None: h=h+bump(D,U,V,R)
        return s.add(h,k,r,newpart),U,V,R
    def ball(s,x,y,z,r,mt,sy=1.):
        q=((s.X-x)**2+((s.Y-y)/sy)**2)/r/r; return s.add(z+r*np.sqrt(np.maximum(1-q,0)),q<1,mt)
    def poly(s,pts,z,r,bevel=8,rise=1.,bump=None,ss=1):
        im=Image.new('L',(s.W,s.H)); ImageDraw.Draw(im).polygon([tuple(p) for p in pts],fill=1); k=np.asarray(im)>0
        d=np.full(s.X.shape,1e9); P=np.array(pts,float)
        ys,xs=np.where(k); 
        if len(ys)==0: return k
        dd=np.full(len(ys),1e9)
        for a,b in zip(P,np.roll(P,-1,0)):
            e=b-a; l=e@e
            if l<1e-6: continue
            t=np.clip(((xs-a[0])*e[0]+(ys-a[1])*e[1])/l,0,1); dd=np.minimum(dd,np.hypot(xs-a[0]-e[0]*t,ys-a[1]-e[1]*t))
        d[ys,xs]=dd; q=np.clip(d/bevel,0,1); h=z+rise*bevel*np.sqrt(np.maximum(1-(1-q)**2,0))
        if bump is not None: h=h+bump(s.X,s.Y,d)
        s.lastd=d; return s.add(h,k,r)
    def cut(s,k): s.h[k]=-1e3; s.m[k]=-1
    def normals(s):
        k=s.m>=0; h=s.h
        def sh(dy,dx):
            q=np.roll(h,(-dy,-dx),(0,1)); kk=np.roll(k,(-dy,-dx),(0,1)); return np.where(kk,np.clip(q-h,-3,3),-2.)
        gx=(sh(0,1)-sh(0,-1))/2; gy=(sh(1,0)-sh(-1,0))/2
        n=np.stack([-gx,-gy,np.ones_like(gx)],-1); return n/np.linalg.norm(n,axis=-1,keepdims=True)
    def light(s,key,lits=0.,**kw):
        old=s.mats
        if lits: s.mats=[lit(m,lits) for m in old]
        kw['metal']=[i for i,m in enumerate(old) if any(m is q for q in kw.get('metal',()))]
        try: return s._light(key,**kw)
        finally: s.mats=old
    def _light(s,key,rim=(.8,-.35,.25),amb=.10,kd=.75,ks=.8,metal=(),shadow=60,rimc='5a63c8',inner=None,rimk=.62,gain=1.):
        """key: ('p',x,y,z) or a direction. Returns rgb, mask"""
        n=s.normals(); k=s.m>=0
        if key[0]=='p':
            v=np.stack([key[1]-s.X,key[2]-s.Y,key[3]-np.where(k,s.h,0)],-1); dist=np.linalg.norm(v,axis=-1); l=v/dist[...,None]
            c=np.array([np.mean(l[...,i][k]) for i in range(3)])
        else:
            c=np.array(key,float); c/=np.linalg.norm(c); l=np.broadcast_to(c,n.shape)
        nl=np.sum(n*l,-1); sh=np.ones(s.h.shape); cxy=math.hypot(c[0],c[1])
        if shadow and cxy>.05:
            for i in range(2,shadow):
                dx,dy=round(c[0]/cxy*i),round(c[1]/cxy*i); q=np.roll(s.h,(-dy,-dx),(0,1)); sh=np.where(q>s.h+c[2]/cxy*i+1.5,0,sh)
        hv=l+np.array([0,0,1.]); hv/=np.linalg.norm(hv,axis=-1,keepdims=True); sp=np.maximum(np.sum(n*hv,-1),0)
        v=amb+kd*np.maximum(nl,0)*sh
        met=np.isin(s.m,list(metal)) if metal else np.zeros_like(k)
        ry=2*n[...,2]*n[...,1]; rx=2*n[...,2]*n[...,0]
        env=.20*smooth(-.75,-.5,ry)*(1-smooth(-.42,-.25,ry))-.16*smooth(.0,.2,ry)*(1-smooth(.5,.75,ry))
        v=v+np.where(met,env+ks*sp**38*sh+.16*sp**8*sh,.12*sp**10*sh)
        occ=np.clip((blur(np.where(k,s.h+200,150),7)-200-s.h)/22,0,1); v=(v-.30*np.where(k,occ,0)+s.dv)*gain
        if inner is not None: v=v+inner(s,n)
        TH=np.array([.10,.22,.38,.58,.80,1.02]); idx=np.digitize(v,TH); idx=clean(idx)
        rgb=np.zeros(s.h.shape+(3,))
        for i,r in enumerate(s.mats): q=s.m==i; rgb[q]=r[idx[q]]
        rd=np.array(rim,float); rd/=np.linalg.norm(rd); rv=np.sum(n*rd,-1); q=k&(rv>rimk+.1)&(idx<=2); rgb[q]=rgb[q]*.35+hexc(rimc)*.65
        ed=np.zeros_like(k)
        for dy,dx in ((0,1),(1,0),(0,-1),(-1,0)):
            a=np.roll(k,(dy,dx),(0,1)); ed|=k&~a; hh=np.roll(s.h,(dy,dx),(0,1)); pp=np.roll(s.part,(dy,dx),(0,1)); ed|=k&a&(pp!=s.part)&(hh>s.h+2.5)
        rgb[ed]=OUT; s.idx=idx; s.n=n; return rgb,k
def clean(i):
    for _ in range(2):
        same=sum((np.roll(i,d,ax)==i).astype(int) for d,ax in ((1,0),(-1,0),(1,1),(-1,1))); 
        nb=np.sort(np.stack([np.roll(i,d,ax) for d,ax in ((1,0),(-1,0),(1,1),(-1,1))]),0)[1]; i=np.where(same==0,nb,i)
    return i
def bolt(p,q,rng,disp=.18,depth=7,w=5.,branch=.5,lv=0,taper=True):
    """a jagged line with thin branches. [(pts,w0,w1)]"""
    P=[np.array(p,float),np.array(q,float)]; L=np.linalg.norm(P[1]-P[0]); a=disp*L
    while len(P)<2**depth+1 and np.linalg.norm(P[1]-P[0])>5:
        o=[P[0]]
        for u,v in zip(P[:-1],P[1:]):
            d=v-u; nrm=np.array([-d[1],d[0]])/(np.linalg.norm(d)+1e-6); o+=[(u+v)/2+nrm*rng.uniform(-1,1)*a+d*rng.uniform(-.12,.12),v]
        P=o; a*=.52
    n=len(P); W=[max(.5,w*((1-.55*i/n) if lv==0 else (1-i/n)**.8)*rng.uniform(.75,1.2)) for i in range(n)]; out=[(np.array(P),np.array(W),lv)]
    if lv<3:
        for i in range(2,n-2):
            if rng.random()<branch*8/n:
                d=P[min(n-1,i+3)]-P[i]; an=math.atan2(d[1],d[0])+rng.choice([-1,1])*rng.uniform(.35,.95); l=L*rng.uniform(.12,.38)*(1-.4*i/n)
                out+=bolt(P[i],P[i]+l*np.array([math.cos(an),math.sin(an)]),rng,.2,5,W[i]*.45,branch*.8,lv+1)
    return out
def seg_mask(W,H,bs,extra=0.,minlv=9):
    S=3; im=Image.new('L',(W*S,H*S)); d=ImageDraw.Draw(im)
    for P,Wd,lv in bs:
        if lv>minlv: continue
        for i in range(len(P)-1):
            a,b=P[i]*S+S/2,P[i+1]*S+S/2; w0,w1=(Wd[i]+extra)*S/2,(Wd[i+1]+extra)*S/2; t=b-a; l=np.hypot(*t)
            if l<1e-6: continue
            nn=np.array([-t[1],t[0]])/l; d.polygon([tuple(a+nn*w0),tuple(b+nn*w1),tuple(b-nn*w1),tuple(a-nn*w0)],fill=255)
            if w1>1.2: d.ellipse([b[0]-w1,b[1]-w1,b[0]+w1,b[1]+w1],fill=255)
    return np.asarray(im.resize((W,H),Image.BOX),float)/255
def draw_bolt(img,bs,power=1.,edge=LIME,halo=hexc('6fae2a'),wide=26):
    H,W=img.shape[:2]; core=seg_mask(W,H,bs)>.42; e=seg_mask(W,H,bs,3.2)>.40; g=seg_mask(W,H,bs,3)
    gl=blur(g,wide)*2.6+blur(g,wide/3.5)*1.0
    img=img+gl[...,None]*halo*power; gg=blur(g,5); img=img+gg[...,None]*edge*.55*power
    img=np.where(e[...,None],edge*.95+10,img); pale=seg_mask(W,H,bs,1.4)>.42; img=np.where(pale[...,None],PALE,img); return np.where(core[...,None],np.array([255,255,255.]),img)
def puffs(W,H,cs,key,seed=0,rampc=CLOUD,amb=.1,kd=.9,rough=5.,shadow=50,glow=None,falloff=None):
    s=Sculpt(W,H); nz=(fbm(s.X/26,s.Y/26,4,seed)-.5)
    for x,y,z,r,sy in cs:
        x0,x1,y0,y1=int(max(0,x-r-9)),int(min(W,x+r+10)),int(max(0,y-r*sy-9)),int(min(H,y+r*sy+10))
        if x1<=x0 or y1<=y0: continue
        sl=np.s_[y0:y1,x0:x1]; q=((s.X[sl]-x)**2+((s.Y[sl]-y)/sy)**2)/r/r*(1+nz[sl]*rough*.12); h=z+r*np.sqrt(np.maximum(1-q,0))+nz[sl]*rough; k=(q<1)&(h>s.h[sl]); s.h[sl]=np.where(k,h,s.h[sl]); s.m[sl]=np.where(k,s.mat(rampc),s.m[sl])
    n=s.normals(); k=s.m>=0
    v=np.stack([key[0]-s.X,key[1]-s.Y,key[2]-np.where(k,s.h,0)],-1); d=np.linalg.norm(v,axis=-1); l=v/d[...,None]; nl=np.sum(n*l,-1)*.5+.5
    f=1. if falloff is None else 1/(1+(d/falloff)**2); val=amb+kd*np.maximum(nl,0)**1.6*f+.05*(-n[...,1])
    occ=np.clip((blur(np.where(k,s.h+300,250),9)-300-s.h)/30,0,1); val=val-.25*np.where(k,occ,0)
    if glow is not None: val=val+glow(s.X,s.Y)
    s.val=val; idx=clean(np.digitize(val,[.10,.22,.38,.58,.80,1.02])); return rampc[idx],k,s
def over(img,rgb,k,x=0,y=0):
    H,W=img.shape[:2]; h,w=k.shape; x0,y0=max(0,x),max(0,y); x1,y1=min(W,x+w),min(H,y+h); a=np.s_[y0:y1,x0:x1]; b=np.s_[y0-y:y1-y,x0-x:x1-x]; img[a]=np.where(k[b][...,None],rgb[b],img[a]); return img
def save(img,f): Image.fromarray(np.clip(img,0,255).astype(np.uint8)).save(f,optimize=True)

def rest(img,k,pairs,seed,w=2.4):
    """small arcs that never stop, even at rest"""
    r=np.random.default_rng(seed); b=sum([bolt(p,q,r,.26,5,w,.35,1) for p,q in pairs],[]); H,W=k.shape
    return draw_bolt(img,b,.45,wide=7),k|(seg_mask(W,H,b,2.6)>.4)

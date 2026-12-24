"""Painter for the main menu sketches: pictures in layout units (640x360), R art pixels a unit."""
import math, numpy as np
from PIL import Image
R=2; W,H=640,360
import os
R=int(os.environ.get('PXR','2'))
def hexc(s): s=s.lstrip('#'); return np.array([int(s[i:i+2],16) for i in (0,2,4)],float)/255
OUT=hexc('14121f')
P={k:[hexc(c) for c in v.split()] for k,v in dict(
 stone='2b2840 4a4663 7a7694',bone='a39fb8 d4d0e0 f4f1ea',fire='8f2d2a e0592f ffa23c',spark='b8801f f2c230 fff3a6',
 wood='3d2a2e 7a4a35 b27a4a',skin='8a5a44 d99a74 f5cfa8',ice='1f7080 4fd6dc c4f6f2',void='4a1450 a0309a e08ad8',
 mana='161c55 2c3aa8 6f86f0',arc='3f6b10 b4e82a eeffa6',leaf='2f4022 5b7233 a0ad55',blight='4d3f12 a68a2a e3cf6b',
 p1='1d3a6b 3b73c9 7fc0f0',p2='7a2347 d9477a f59ab8',p3='1f4a3a 3f8f4f 8fd46a',p4='4a2a6b 8a4fc4 c99af0').items()}
def grid(x0=0,y0=0,w=W,h=H):
    nx,ny=int(round(w*R)),int(round(h*R))
    X,Y=np.meshgrid(x0+(np.arange(nx)+.5)/R,y0+(np.arange(ny)+.5)/R); return X,Y
def hash2(a,b,s=0):
    a=np.asarray(a).astype(np.int64);b=np.asarray(b).astype(np.int64)
    h=(a*374761393+b*668265263+s*982451653)&0x7fffffffffff
    h=((h^(h>>13))*1274126177)&0x7fffffffffff
    return ((h^(h>>16))&0xffffff)/0xffffff
def vnoise(x,y,s=0):
    xi,yi=np.floor(x),np.floor(y); fx,fy=x-xi,y-yi; fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
    a,b,c,d=hash2(xi,yi,s),hash2(xi+1,yi,s),hash2(xi,yi+1,s),hash2(xi+1,yi+1,s)
    return (a*(1-fx)+b*fx)*(1-fy)+(c*(1-fx)+d*fx)*fy
def fbm(x,y,s=0,o=4):
    t=0;a=.5;n=0
    for i in range(o): t=t+a*vnoise(x*2**i,y*2**i,s+i*17);n+=a;a*=.5
    return t/n
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def blur(a,r):
    r=max(1,int(round(r)))
    for ax in (0,1):
        for _ in range(3):
            pad=[(0,0)]*a.ndim; pad[ax]=(r+1,r); c=np.cumsum(np.pad(a,pad,mode='edge'),axis=ax)
            n=a.shape[ax]; hi=np.take(c,np.arange(2*r+1,2*r+1+n),axis=ax); lo=np.take(c,np.arange(0,n),axis=ax)
            a=(hi-lo)/(2*r+1)
    return a
BAYER=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16-.47
def bayer(h,w): return np.tile(BAYER,(h//4+1,w//4+1))[:h,:w]
def band(v,n,dith=.35):
    """v in 0..1 cut in n flat steps, their borders lightly dithered"""
    return np.clip(np.floor(v*n+.5+bayer(*v.shape)*dith)/n,0,None)
def seg(X,Y,a,b):
    ax,ay=a;bx,by=b;dx,dy=bx-ax,by-ay;L=dx*dx+dy*dy+1e-9
    t=np.clip(((X-ax)*dx+(Y-ay)*dy)/L,0,1); return np.hypot(X-ax-t*dx,Y-ay-t*dy),t
def inpoly(X,Y,pts):
    c=np.zeros(X.shape,bool);n=len(pts)
    for i in range(n):
        x1,y1=pts[i];x2,y2=pts[(i+1)%n]
        if y1==y2: continue
        m=((y1>Y)!=(y2>Y))&(X<(x2-x1)*(Y-y1)/(y2-y1)+x1); c^=m
    return c
def dil(m):
    o=m.copy();o[1:]|=m[:-1];o[:-1]|=m[1:];o[:,1:]|=m[:,:-1];o[:,:-1]|=m[:,1:]
    return o
class Pic:
    def __init__(s): s.X,s.Y=grid(); s.c=np.zeros(s.X.shape+(3,))
    def over(s,col,a):
        a=np.asarray(a,float)[...,None]; s.c=s.c*(1-a)+np.asarray(col)*a
    def add(s,col,a): s.c=s.c+np.asarray(col)*np.asarray(a)[...,None]
    def glow(s,x,y,rad,col,k,n=7,p=2.0):
        d=np.hypot(s.X-x,s.Y-y)/rad; v=np.clip(1-d,0,1)**p; s.add(col,band(v,n,.9)*k)
    def save(s,f,colours=None):
        a=(np.clip(s.c,0,1)*255+.5).astype(np.uint8); im=Image.fromarray(a)
        if colours: im=im.quantize(colours,Image.Quantize.MEDIANCUT,dither=0)
        if R==1: im=im.resize((1280,720),0)
        im.save(f,optimize=True); return im
# --- lit things: albedo, normals and mask in a box, lit by point lights and put in the picture ----
class Thing:
    def __init__(s,x0,y0,w,h):
        x0=math.floor(x0);y0=math.floor(y0); s.x0,s.y0=x0,y0; s.X,s.Y=grid(x0,y0,math.ceil(w),math.ceil(h))
        z=s.X.shape; s.m=np.zeros(z,bool);s.n=np.zeros(z+(3,));s.n[...,2]=1;s.a=np.zeros(z+(3,));s.part=np.zeros(z,int);s.e=np.zeros(z);s.shine=np.zeros(z)
    def put(s,m,col,n=None,part=0,emit=0,shine=0):
        s.m|=m; col=np.asarray(col); s.a[m]=col[m] if col.ndim==3 else col
        if n is not None: s.n[m]=(n[m] if n.ndim==3 else n)
        else: s.n[m]=(0,0,1)
        s.part[m]=part; s.e[m]=emit; s.shine[m]=shine
def nrm(x,y,z):
    x,y,z=np.broadcast_arrays(x,y,z); v=np.stack([x,y,z],-1).astype(float); return v/np.linalg.norm(v,axis=-1,keepdims=True)
def rodn(t,wx,wy,k=1.3,z=.6): return nrm(t*wx*k,t*wy*k,np.full(np.shape(t),z))
def light(X,Y,n,lights,amb):
    L=np.zeros(X.shape+(3,))+np.asarray(amb)
    for (x,y,z,col,k,rad) in lights:
        dx,dy=x-X,y-Y; d=np.sqrt(dx*dx+dy*dy+z*z); f=np.clip((n[...,0]*dx+n[...,1]*dy+n[...,2]*z)/d,0,1)
        L+=(f*k/(1+(d/rad)**2))[...,None]*np.asarray(col)
    return L
def lum(c): return c@np.array([.35,.45,.2])
def put(pic,t,lights,amb=(.16,.15,.26),steps=5,outline=OUT,fade=None,fadek=0,rim=None):
    """fade: haze colour the thing sinks into by fadek"""
    L=light(t.X,t.Y,t.n,lights,amb); l=lum(L); q=np.clip(np.round(l*steps)/steps,.5/steps,1.7)
    c=t.a*(L/np.maximum(l,1e-3)[...,None]*.75+.25)*q[...,None]
    hi=(t.shine>0)&(l>1.0); c[hi]=c[hi]*.4+np.array([1,.98,.9])*.6
    c=c*(1-t.e[...,None])+t.a*t.e[...,None]
    # dark seams between the parts, one pixel
    pr=t.part; sm=np.zeros(t.m.shape,bool); sm[1:]|=(pr[1:]!=pr[:-1])&t.m[1:]&t.m[:-1]&(pr[1:]<pr[:-1]); sm[:-1]|=(pr[1:]!=pr[:-1])&t.m[1:]&t.m[:-1]&(pr[:-1]<pr[1:])
    sm[:,1:]|=(pr[:,1:]!=pr[:,:-1])&t.m[:,1:]&t.m[:,:-1]&(pr[:,1:]<pr[:,:-1]); sm[:,:-1]|=(pr[:,1:]!=pr[:,:-1])&t.m[:,1:]&t.m[:,:-1]&(pr[:,:-1]<pr[:,1:])
    c[sm]=OUT
    ol=dil(t.m)&~t.m; 
    if R==2: ol|=dil(ol|t.m)&~t.m
    c=np.where(ol[...,None],np.asarray(outline),c); m=ol|t.m
    if fade is not None: c=c*(1-fadek)+np.asarray(fade)*fadek
    paste(pic,t,c,m)
def paste(pic,t,c,m):
    x,y=int(t.x0*R),int(t.y0*R); h,w=m.shape; X0,Y0=max(0,x),max(0,y); X1,Y1=min(W*R,x+w),min(H*R,y+h)
    if X1<=X0 or Y1<=Y0: return
    a=m[Y0-y:Y1-y,X0-x:X1-x]; pic.c[Y0:Y1,X0:X1][a]=c[Y0-y:Y1-y,X0-x:X1-x][a]
# --- the players' staffs: the game's four heads (tools/head_art.py, staff_art.py) drawn large -----
def staff(head,gx,gy,ang,s,ramp,face=None,flip=1):
    """gx,gy the grip; ang the way it points (radians, 0 right, -pi/2 up); s units a world unit"""
    r=24*s; t=Thing(gx-r,gy-r,2*r,2*r); X,Y=t.X,t.Y; w=(math.cos(ang),math.sin(ang)); a=(w[1]*flip,-w[0]*flip)
    rx,ry=(X-gx)/s,(Y-gy)/s; u=rx*w[0]+ry*w[1]; v=rx*a[0]+ry*a[1]
    def N(nu,nv,nz): return nrm(nu*w[0]+nv*a[0],nu*w[1]+nv*a[1],nz)
    C=P['p%d'%ramp]; wood=P['wood'];gold=P['spark']
    end={'curl':10.4,'crystal':8,'moon':9,'star':13}[head]
    bend={'curl':lambda q:-.7*np.sin(np.pi*np.clip(q/10,0,1)),'crystal':lambda q:.25*np.sin(q*.5),'moon':lambda q:-.9*np.clip((-q-.5)/1.5,0,1),'star':lambda q:.6*np.sin((q+10)*.42)-.25}[head]
    off=v-bend(u); half=1.42+.14*np.sin(u*1.7)+.12*vnoise(u*1.3,u*0,3)-.03*np.clip(-u,0,9)
    for at,side in {'star':[(9.6,1),(3.6,-1)],'crystal':[(4,1)],'moon':[(5.5,-1)],'curl':[(-6,1)]}[head]:
        half=half+np.where(off*side>0,.8*np.clip(1-abs(u-at)/1.2,0,1),0)
    m=(u>=-13)&(u<=end)&(abs(off)<=half); sv=np.clip(off/half,-1,1)
    g=fbm(u*.55+7,sv*2.2+u*.03,5+ramp,3); streak=np.where(g>.6,1.35,np.where(g<.4,.62,1.0)); alb=wood[1]*1.12*streak[...,None]
    t.put(m,alb,N(0*u,sv*1.35,np.full(u.shape,.6)),1)
    bands={'curl':[(-2.5,1.5),(5,6)],'crystal':[(-13,-11.2),(-1.5,1.2)],'moon':[(-3.4,-1.2),(7.6,9)],'star':[(-1.6,.8),(-13,-11.6)]}[head]
    for b0,b1 in bands:
        bm=(u>=b0)&(u<=b1)&(abs(off)<=half+.22); wrap=.5+.5*np.sin((u*3.2+sv*1.2)*2)
        t.put(bm,gold[1]*(.78+.3*(wrap>.35))[...,None],N(0*u,sv*1.3,np.full(u.shape,.6)),2,shine=1)
    if head=='curl':
        c=(10.0,4.4); du,dv=u-c[0],v-c[1]; rr=np.hypot(du,dv); ph=(np.arctan2(du,-dv))%(2*np.pi) # 0 at the shaft's end, going on along it
        best=np.full(u.shape,9.);bt=np.zeros(u.shape); tn=1.75
        for k in range(3):
            tt=(ph/(2*np.pi)+k)/tn; ok=tt<=1; rad=4.4-1.8*tt; hw=1.15-.45*tt; d=(rr-rad)/hw
            up=ok&(abs(d)<abs(best)); best=np.where(up,d,best); bt=np.where(up,k,bt)
        cm=abs(best)<=1; radn=np.where(rr>0,1/np.maximum(rr,.01),0); g=fbm(ph*3,best*1.6,8,3)
        t.put(cm&(rr<=5.7),wood[1]*1.12*np.where(g>.6,1.3,np.where(g<.4,.65,1))[...,None],N(du*radn*best*1.3,dv*radn*best*1.3,np.full(u.shape,.6)),0)
        t.part[cm]=np.where(bt[cm]==0,4,3)
        gm=rr<=1.95; z=np.sqrt(np.clip(1-(rr/2)**2,0,1)); t.put(gm,C[2]*(.75+.35*(du*w[0]+dv*a[0]+du*w[1]+dv*a[1]<.2))[...,None],N(du/2,dv/2,z+.2),5,.45,1)
    if head=='crystal':
        um=(u-12.3); reach=np.where(um>=0,um/5.6,-um/3.8); av=abs(v)/3.9; cm=(av+reach<=1)
        # the collar: three wooden claws
        fl=1.1+np.clip((u-6.6)/3,0,1)*2.0; cl=(u>=6.6)&(u<=9.8)&(abs(v)<=fl); t.put(cl,wood[1]*1.1,N(0*u,v/fl*1.3,np.full(u.shape,.6)),1)
        nu=np.where(um>=0,.6,-.5); nv=np.where(av<.28,0,np.sign(v)*1.25); base=C[1]*1.15
        alb=np.where((av<.28)[...,None],C[1]*1.35,np.where((v*a[0]+0*v<0)[...,None],C[1]*1.1,C[1]*.85)); alb=np.where(((abs(av-.28)<.05)|(abs(um)<.18))[...,None],C[2]*1.1,alb)
        t.put(cm,alb,N(nu,nv,np.full(u.shape,1.3)),5,.4,1)
        for q,l in ((-1,2.4),(1,2.4)):
            d,_=seg(u,v,(8.4,q*2.0),(8.4+l,q*3.0)); t.put(d<.62,wood[1]*1.2,N(0*u,np.full(u.shape,q*.6),np.full(u.shape,.8)),6)
    if head=='moon':
        du,dv=u-13.5,v; rr=np.hypot(du,dv); cm=(rr<=4.7)&(np.hypot(du-2.7,dv)>3.55); z=np.sqrt(np.clip(1-(rr/4.7)**2,0,1))
        alb=np.repeat((C[1]*1.2)[None,None],u.shape[0],0).repeat(u.shape[1],1); inn=np.hypot(du-2.7,dv)<4.15; alb[inn]=C[2]
        for cu,cv,cr in((-1.9,2.3,.95),(-3.1,-.6,.8),(-1.2,-2.8,.75),(-2.6,1,.4)):
            d=np.hypot(du-cu,dv-cv); alb[d<cr]=C[0]*1.3; alb[(d>=cr)&(d<cr+.22)]=C[2]
        t.put(cm,alb,N(du/4.7*.8,dv/4.7*.8,z+.35),5,.35,1)
    if head=='star':
        cx,cy=gx+w[0]*15.4*s,gy+w[1]*15.4*s; dx,dy=(X-cx)/s,(Y-cy)/s; ax,ay=abs(dx)/6.0,abs(dy)/5.6; cm=ax**.6+ay**.6<=1; sx,sy=np.sign(dx),np.sign(dy)
        lit=np.where(ax>=ay,sy<0,sx<0); alb=np.where(lit[...,None],C[2]*1.02,C[1]*.95)
        t.put(cm,alb,nrm(sx*.5,sy*.5,np.full(u.shape,1.)),5,.4,1)
        d=np.hypot(dx,dy); t.put(d<=1.5,gold[1],nrm(dx/1.5,dy/1.5,np.sqrt(np.clip(1-(d/1.5)**2,0,1))+.3),6,.3,1)
    t.meta=(gx,gy,w,a,s); return t
def tip(t,u=14): gx,gy,w,a,s=t.meta; return gx+w[0]*u*s,gy+w[1]*u*s
def face(pic,t,at=3.6,look=(0,0),mood='neutral',style='round',turn=0.0,size=.84,amt=1.0,side=0.0):
    """Two eyes and two brows over the staff's neck, upright in the picture but for `turn`."""
    gx,gy,w,a,s=t.meta; cx,cy=gx+w[0]*at*s+a[0]*side*s,gy+w[1]*at*s+a[1]*side*s; s=s*size
    X,Y=grid(math.floor(cx-9*s),math.floor(cy-9*s),math.ceil(18*s)+1,math.ceil(18*s)+1); th=Thing(cx-9*s,cy-9*s,18*s+1,18*s+1); X,Y=th.X,th.Y
    c0,s0=math.cos(turn),math.sin(turn); x=((X-cx)*c0+(Y-cy)*s0)/s; y=(-(X-cx)*s0+(Y-cy)*c0)/s
    col=np.zeros(X.shape+(3,)); m=np.zeros(X.shape,bool); lw=.42 if s>2.2 else .55
    def pt(k,c): col[k]=c; m[k]=True
    for q in(-1,1):
        ex=x-q*2.75; rx,ry=2.45,3.35
        if style=='wide': rx,ry=2.75,3.8
        d=(ex/rx)**2+(y/ry)**2; e=np.sqrt(d); eye=e<=1; rim=(e>1-lw/2.6)&(e<=1+lw/2.6)
        if style=='closed':
            k=(abs(y-(.5-.28*(ex/1.9)**2)-0.4)<lw*.8)&(abs(ex)<2.3); pt(k,OUT); continue
        pt(eye,P['bone'][2]); pt(eye&((ex*.7+y*.5)>1.55),P['bone'][1]); 
        pr=1.25 if style!='wide' else .95; px,py=look[0]*1.0,look[1]*1.5
        pd=np.hypot(ex-px,(y-py)*.88); pt(eye&(pd<=pr),OUT); pt(eye&(np.hypot(ex-px+.45,y-py+.5)<=.42),P['bone'][2])
        if style=='sparkle': pt(eye&(np.hypot(ex-px-.5,y-py-.55)<=.33),P['spark'][2])
        cut={'narrow':-1.0,'heavy':-.2}.get(style)
        if cut is not None:
            sl=.35*q if style=='narrow' else 0; ln=y-(cut-sl*ex*1.2)
            pt(eye&(ln<0),P['wood'][1]*1.0); pt(eye&(abs(ln)<lw*.75),OUT)
        pt(rim,OUT)
        bx=ex*q # outward positive
        yb={'neutral':-4.9+0*bx,'raised':-6.4+.10*bx**2,'angry':-4.3-.55*bx,'furious':-4.0-.85*bx,'worried':-5.3+.6*bx}[mood]
        th_=.62-.12*abs(bx)/2; pt((abs(y-yb)<th_+.55)&(abs(bx)<2.7),OUT); pt((abs(y-yb)<th_+.1)&(abs(bx)<2.3),P['wood'][1]); pt((y-yb<-.12)&(y-yb>-th_-.1)&(abs(bx)<2.2),P['wood'][2])
    paste(pic,th,col,m)
# --- spells ------------------------------------------------------------------------------------
def bolt(pic,a,b,seed,wid=1.0,col='arc',jag=.22,fork=2,glow=1.0):
    rng=np.random.default_rng(seed); pts=[np.array(a,float),np.array(b,float)]; amp=np.hypot(*(pts[1]-pts[0]))*jag
    while np.hypot(*(pts[1]-pts[0]))>4.5:
        q=[pts[0]]
        for i in range(len(pts)-1):
            d=pts[i+1]-pts[i]; n=np.array([-d[1],d[0]])/(np.hypot(*d)+1e-6); q+=[(pts[i]+pts[i+1])/2+n*rng.uniform(-1,1)*amp*.5,pts[i+1]]
        pts=q; amp*=.52
    D=np.full(pic.X.shape,99.)
    for i in range(len(pts)-1):
        p,q=pts[i],pts[i+1]; x0=max(0,int((min(p[0],q[0])-14)*R));x1=min(W*R,int((max(p[0],q[0])+14)*R));y0=max(0,int((min(p[1],q[1])-14)*R));y1=min(H*R,int((max(p[1],q[1])+14)*R))
        if x1<=x0 or y1<=y0: continue
        d,_=seg(pic.X[y0:y1,x0:x1],pic.Y[y0:y1,x0:x1],p,q); D[y0:y1,x0:x1]=np.minimum(D[y0:y1,x0:x1],d)
    c=P[col]; pic.add(c[1],band(np.clip(1-D/13,0,1)**2,5,.8)*.42*glow); pic.over(c[0]*.9,D<wid+1.1); pic.over(c[1],D<wid+.55); pic.over(c[2],D<wid*.8); pic.over(np.array([1,1,.97]),D<wid*.42)
    for f in range(fork):
        i=rng.integers(len(pts)//5,max(len(pts)//5+1,4*len(pts)//5)); d=pts[-1]-pts[0]; an=math.atan2(d[1],d[0])+rng.choice([-1,1])*rng.uniform(.5,1.1); l=np.hypot(*d)*rng.uniform(.18,.34)
        if l>8: bolt(pic,pts[i],pts[i]+l*np.array([math.cos(an),math.sin(an)]),seed*7+f+1,wid*.55,col,jag,1 if l>40 else 0,glow*.6)
def shard(pic,x,y,ang,l,w,lights=None,k='ice'):
    t=Thing(x-l,y-l,2*l,2*l); c,s=math.cos(ang),math.sin(ang); u=(t.X-x)*c+(t.Y-y)*s; v=-(t.X-x)*s+(t.Y-y)*c
    m=np.where(u>0,u/l,-u/(l*.55))+abs(v)/w<=1; I=P[k]; t.put(m&(v<=0),I[2],None,1,1); t.put(m&(v>0),I[1],None,1,1); t.put(m&(v>w*.35),I[0]*1.3,None,1,1); t.put(m&(abs(v+w*.15)<.4),np.array([1,1,1]),None,1,1)
    put(pic,t,[],outline=I[0]*.55)
def fireball(pic,x,y,r,seed=1,dirv=(0,0),tongues=1.0,cols=None,t=0):
    X,Y=pic.X-x,pic.Y-y; d=np.hypot(X,Y); th=np.arctan2(Y,X); sw=th+1.1*np.log(d/r+.35)
    n=fbm(np.cos(sw)*2.6+9+seed,np.sin(sw)*2.6+d/r*1.4-t,seed,4); al=(X*dirv[0]+Y*dirv[1])/r
    f=1.12-d/r*(1-.55*tongues*np.clip(n-.32,0,1)*1.5)+ (n-.5)*.75 + .22*np.clip(al,-1,3)*(d>r*.2)*(np.hypot(*dirv)>0)
    cols=cols or [(.02,P['fire'][0]),(.17,P['fire'][1]),(.36,P['fire'][2]),(.54,P['spark'][1]),(.68,P['spark'][2]),(.86,np.array([1,1,.96]))]
    for k,c in cols: pic.over(c,f>k)
def motes(pic,n,seed,col,x=(0,W),y=(0,H),size=(.5,1),fn=None):
    rng=np.random.default_rng(seed)
    for _ in range(n):
        mx,my=rng.uniform(*x),rng.uniform(*y); k=rng.uniform(.35,1)
        if fn: k*=fn(mx,my)
        if k<.06: continue
        q=max(1,int(round(rng.choice(size)*R))); i,j=int(my*R),int(mx*R); pic.c[i:i+q,j:j+q]=pic.c[i:i+q,j:j+q]*(1-min(1,k))+np.asarray(col)*min(1,k)
def eyes(pic,x,y,s,col,look=(0,0),mood=.35,slit=True,only=2):
    """Two stray's eyes of their own light in the dark"""
    X,Y=pic.X,pic.Y; X0,X1=max(0,int((x-7*s)*R)),min(W*R,int((x+7*s)*R));Y0,Y1=max(0,int((y-6*s)*R)),min(H*R,int((y+6*s)*R))
    if X1<=X0 or Y1<=Y0: return
    xs,ys=(X[Y0:Y1,X0:X1]-x)/s,(Y[Y0:Y1,X0:X1]-y)/s; c=pic.c[Y0:Y1,X0:X1]; col=np.asarray(col)
    g=np.clip(1-np.hypot(xs,ys)/6.5,0,1)**2; c+=(col*.34*band(g,5,.8)[...,None])
    for q in ((-1,1) if only==2 else (0,)):
        ex=xs-q*2.0; rx=1.6 if q else 2.0; e=(ex/rx)**2+(ys/1.55)**2<=1; e&=ys>(-.7-mood*(q*ex))
        c[e]=col; c[e&(ys>.75)]=col*.72; px=look[0]*.55; c[e&(abs(ex-px)<.36)&(abs(ys)<1.2)]=OUT

"""Round 2: the Shears as somebody. Wood whose grain runs round the eyes as round knots, steel worn on purpose."""
from kit import *
YY,XX=np.mgrid[0:H,0:W];XX=XX-OX+.5;YY=YY-OY+.5
def blur(a,r):
    for ax in(0,1):
        k=2*r+1;p=np.pad(a,[(r+1,r) if i==ax else (0,0) for i in(0,1)],mode='edge');c=np.cumsum(p,axis=ax)
        a=(np.take(c,range(k,p.shape[ax]),ax)-np.take(c,range(0,p.shape[ax]-k),ax))/k
    return a
def lit(mask,R,soft=2):
    """how much light the round form takes: from the upper left"""
    d=np.zeros((H,W));m=mask.copy()
    for _ in range(R): d+=m;m=m&shift(m,1,0)&shift(m,-1,0)&shift(m,0,1)&shift(m,0,-1)
    h=np.sqrt(np.clip(1-(1-d/R)**2,0,1))*R;h=blur(blur(h,soft),soft)
    gy,gx=np.gradient(h);n=np.sqrt(gx**2+gy**2+1);return (gx*.52+gy*.6+.62)/n
def inv(f,x,y):
    x=x-f.at[0];y=y-f.at[1];c,n=math.cos(f.t),math.sin(f.t);return (x*c+y*n)/f.k/f.f,(-x*n+y*c)/f.k
def hsh(a,b): v=np.sin(a*127.1+b*311.7)*43758.5453;return v-np.floor(v)
def wood(b,mask,u,v,R=9,groove=.16,wide=3.2,t=(.42,.86),streak=.2,line=True,mat='Wood',cast=0,seed=0):
    """u along the grain, v across it"""
    b.add(mask,mat,1,line=line,cast=cast)
    L=lit(mask,R);i=np.floor(v/wide)+seed;g=hsh(i,np.floor(u/34+hsh(i,3)*7))
    L=L+(g-.5)*streak
    lev=np.where(L<t[0],0,np.where(L>t[1],2,1));b.l[mask]=lev[mask]
    fr=v/wide-np.floor(v/wide);gr=(fr<1.1/wide)&(hsh(i,np.floor(u/26+hsh(i,9)*5)+50)<groove)&mask
    b.l[gr]=np.maximum(0,b.l[gr]-1)
def handle(b,f,s,bend=0,L=176,r=9):
    n=24;pts=[(s*8+bend*math.sin(math.pi*k/n),-4+k/n*(L+4)) for k in range(n+1)]
    m=limb(f(pts),[r,r*.92,r*.92,r,r+3],False)
    x,y=inv(f,XX,YY);v=x-bend*np.sin(np.pi*np.clip((y+4)/(L+4),0,1))
    wood(b,m,y,v+40,R=9,groove=.42,wide=3,seed=5+s)
    cut=limb(f([(p[0]-s*(r-2.4),p[1]) for p in pts[:-2]]),[2,2],False)&m;b.add(cut,'Skin',1)
    b.l[cut&(np.floor(y+x*s*.5)%17==0)]=0  # the saw's marks, square across
def head(b,f,pts,eyes,groove=.2,seed=0,cast=5,R=15,smooth=True):
    m=poly(f(curve(pts,True) if smooth else pts));x,y=inv(f,XX,YY);v=x.copy()
    for ex,ey,r in eyes:  # the grain flows round a knot
        dx,dy=x-ex,y-ey;d=np.hypot(dx,dy)+1e-6;v=v-np.sign(dx)*np.exp(-np.maximum(d-r*.7,0)/(r*.9))*r*.75
    wood(b,m,y,v+90,R=R,groove=groove,wide=4,seed=seed,cast=cast,t=(.4,.88),streak=.16);return m
def eye(b,f,c,rx,ry,look,lid,within=None,low=0):
    """lid: how far down it comes at its left and right, 0 to 1; low: the lower lid"""
    x,y=c;e=poly(f([(x+math.cos(k*math.tau/32)*rx,y+math.sin(k*math.tau/32)*ry) for k in range(32)]))
    b.add(grow(e,2),'Ink',1,fix=True);b.add(e,'Bone',2,fix=True);b.add(e&~shift(e,-3,-3),'Bone',1,fix=True)
    p=(x+look[0]*(rx-6),y+look[1]*(ry-6));b.add(poly(f([(p[0]+math.cos(k*math.tau/24)*5.6,p[1]+math.sin(k*math.tau/24)*6.4) for k in range(24)]))&e,'Ink',1,fix=True)
    q=f(p);b.add(disc((q[0]-2,q[1]-2.5),1.7)&e,'Bone',2,fix=True)
    ly=lambda t:y-ry+2*ry*t
    lm=grow(e,2)&poly(f([(x-rx-6,y-ry-8),(x+rx+6,y-ry-8),(x+rx+6,ly(lid[1])),(x-rx-6,ly(lid[0]))]))
    b.add(lm,'Wood',1,fix=False);b.l[lm&~shift(lm,2,3)]=2;ed=lm&~shift(lm,0,-2)&e;b.add(ed,'Ink',1,fix=True)
    if low:
        lo=e&poly(f([(x-rx-6,y+ry+8),(x+rx+6,y+ry+8),(x+rx+6,y+ry-2*ry*low),(x-rx-6,y+ry-2*ry*low)]));b.add(lo,'Wood',0)
def steel(b,f,pts,s,edge,ridge,nicks=(),scr=(),smooth=False,cast=0,dark=False):
    """edge: the ground edge along the seam; ridge: the line the plane breaks on. Three flat planes, then wear by hand."""
    m=poly(f(curve(pts) if smooth else pts))
    for n in nicks: m=m&~poly(f(n))
    b.add(m,'Bone',1 if s<0 else 0,line=True,cast=cast)
    b.l[m&poly(f(ridge))]=2 if s<0 else 1
    b.l[m&poly(f(edge))]=0 if s<0 else 2
    if s<0: b.l[m&~shift(m,2,1)]=2
    for a in scr: # honing marks, along the blade
        l=limb(f(a),[1,1],False)&m;b.l[l]=np.where(b.l[l]==0,1,0)
    return m

def gardener(b,f,s,pose,bend=0):
    """1. The Head Gardener: today's Shears, put in order. The heel of each blade is its brow."""
    w=pose!='still'
    head(b,f,[(0,-40),(s*26,-46),(s*48,-34),(s*52,-10),(s*42,14),(s*22,28),(0,30)],[(s*25,-10,15)],seed=2+s,smooth=False) if 0 else head(b,f,curve([(0,-40),(s*26,-46),(s*48,-34),(s*52,-10),(s*42,14),(s*22,28),(0,30)]),[(s*25,-10,15)],seed=2+s,smooth=False)
    eye(b,f,(s*25,-9),15,14,(.1 if s<0 else -.5,.35) if pose=='still' else (-.6,.2),(.38,.5) if s<0 else (.5,.38),low=.12) if not w else eye(b,f,(s*25,-9),15.5,15,(-.55,.1),(.12,.42) if s<0 else (.42,.12))
    d=5 if w else 0
    out=curve([(0,-212),(s*13,-176),(s*27,-120),(s*33,-72),(s*36,-52)])+curve([(s*37,-52),(s*46,-51),(s*64,-60)])+curve([(s*64,-60),(s*56,-39),(s*32,-26+d),(s*5,-14+d)])+[(0,-14+d)]
    steel(b,f,out,s,[(0,-212),(s*5,-180),(s*7,-30),(0,-20)],[(0,-212),(s*20,-120),(s*19,-52),(s*42,-44),(s*70,-60),(s*70,-75),(s*50,-78),(s*44,-230)] if s<0 else [(0,-212),(s*17,-120),(s*17,-40),(s*4,-20),(0,-20)],
      nicks=[[(-40,-104),(-22,-98),(-40,-91)]] if s<0 else [],scr=[[(s*13,-96),(s*12,-62)],[(s*17,-86),(s*16,-70)]],cast=6)

def pair(b,f,s,pose,bend=0):
    """2. Left and Right: sawn from one staff, back to back, and not on speaking terms."""
    w=pose!='still'
    if s<0:
        steel(b,f,[(0,-226),(-8,-190),(-19,-60),(-24,-46),(-24,-30),(0,-26)],s,[(0,-226),(-4,-190),(-5,-30),(0,-30)],[(0,-226),(-12,-60),(-14,-30),(-60,-30),(-40,-226)],scr=[[(-9,-100),(-9,-70)]],cast=0)
        P=curve([(0,-48),(-20,-52),(-36,-42),(-37,-26)])+curve([(-37,-24),(-50,-12),(-70,4),(-66,10),(-50,8),(-36,8)])+curve([(-36,10),(-41,20),(-34,32),(-14,38),(0,38)])
        head(b,f,P,[(-19,-17,12)],seed=1,smooth=False)
        eye(b,f,(-19,-16),13,12,(-.75,.15),(.34,.56) if not w else (.05,.5),low=.12)
        b.add(limb(f([(-41,-25),(-22,-26),(-4,-15)]),[4,5,3.4]),'Wood',0,hi=2,line=True)
        b.shade(limb(f([(-34,20),(-24,17),(-15,20)]),[1,1.4,1]),0) 
    else:
        steel(b,f,curve([(5,-160),(17,-140),(27,-100),(29,-66),(26,-40)])+[(0,-26),(0,-172),(4,-166),(2,-160)],s,[(0,-226),(5,-150),(6,-30),(0,-30)],[(0,-226),(14,-120),(15,-30),(0,-30)],nicks=[[(-3,-124),(8,-118),(-3,-112)]],scr=[[(18,-100),(19,-78)]],cast=0)
        P=curve([(0,-42),(22,-47),(40,-38),(44,-22),(43,-12)])+curve([(43,-12),(54,-20),(65,-17),(66,-6),(56,2),(44,3)])+curve([(44,4),(49,18),(38,34),(16,40),(0,38)])
        head(b,f,P,[(21,-13,14)],seed=4,smooth=False)
        eye(b,f,(21,-11),14.5,15,(.62,-.05) if not w else (.3,.5),(.2,.06) if not w else (.0,.0))
        b.add(limb(f([(7,-35),(20,-40),(37,-31)] if not w else [(6,-40),(21,-43),(38,-31)]),[3,4.2,3]),'Wood',0,hi=2,line=True)
        b.shade(limb(f([(26,23),(34,20),(41,22)]),[1,1.4,1]),0)
        # blunt, and its tip gone

def cap(b,f,s,pose,bend=0):
    """3. The Nightcap: thrown out head first, and its steel has been bent over its eyes ever since."""
    w=pose!='still'
    head(b,f,curve([(0,-40),(s*30,-42),(s*47,-22),(s*50,4),(s*40,26),(s*20,40),(0,42)]),[(s*23,-6,14)],seed=3+s,smooth=False)
    eye(b,f,(s*22,-5),14,14,(-.5,-.35) if not w else (-.5,.1),((.3,.2) if s<0 else (.2,.3)) if not w else ((.08,.44) if s<0 else (.44,.08)),low=.14 if not w else 0)
    # a pouch under each eye, a deep line by the nose
    b.shade(limb(f([(s*10,15),(s*22,19),(s*35,13)]),[1,1.6,1]),0);b.shade(limb(f([(s*8,24),(s*17,30),(s*19,37)]),[1,1.5,1]),0)
    up=-16 if w else 0
    mid=curve([(0,-14+up),(-3,-70),(8,-122),(44,-160),(88,-158)])
    if s<0: P=mid+curve([(88,-158),(48,-186),(2,-172),(-34,-128),(-50,-76),(-61,-28+up)])+curve([(-61,-26+up),(-46,-16+up),(-22,-20+up),(0,-14+up)])
    else: P=mid+curve([(88,-158),(62,-146),(44,-118),(46,-76),(61,-28+up)])+curve([(61,-26+up),(46,-16+up),(22,-20+up),(0,-14+up)])
    m=steel(b,f,P,s,[(0,0)]*3,curve([(-70,-20),(-26,-50),(-20,-110),(14,-158),(60,-172)])+[(60,-240),(-120,-240)] if s<0 else curve([(0,0),(16,-50),(22,-110),(48,-140),(90,-158)])+[(0,-170),(-40,-40)],
      scr=[[(-34,-96),(-37,-70)],[(-28,-100),(-31,-80)]] if s<0 else [[(33,-90),(33,-66)]],cast=8)
    b.l[m&poly(f([(s*70,-24+up),(s*46,-13+up),(s*22,-17+up),(0,-10+up),(0,-19+up),(s*22,-26+up),(s*46,-23+up),(s*70,-34+up)]))]=0
    b.l[m&grow(limb(f(mid),[1.4,1.4],False),1)]=2 if s>0 else 0
    # the dent it landed on
    b.shade(limb(f([(8,-150),(20,-140),(18,-128)] if s<0 else [(50,-140),(44,-130)]),[1.2,2,1.2]),0)

LOOKS=dict(gardener=gardener,pair=pair,cap=cap)
def halves(b,fn,fs,pose,bend):
    for s in fs: handle(b,fs[s],s,bend[s])
    for s in fs: g=fs[s];fn(b,T(g.at,g.t,.86),s,pose,bend[s])
def bolt(b,at,r=8):
    m=b.add(disc(at,r),'Stone',1,sh=5,hi=3,line=True);b.add(limb([(at[0]-r*.5,at[1]+r*.25),(at[0]+r*.5,at[1]-r*.25)],[1.1,1.1],False),'Ink',1,fix=True)
def make(look,pose='still'):
    b=Body();fn=LOOKS[look];pin={'gardener':6,'pair':34,'cap':12}[look];r={'gardener':8,'pair':7,'cap':11}[look]
    if pose=='still':
        tilt={'gardener':.05,'pair':-.03,'cap':.04}[look];bend={'gardener':-12,'pair':9,'cap':-17}[look]
        f=T((math.sin(tilt)*176,-176*math.cos(tilt)),tilt)
        halves(b,fn,{1:f,-1:f},pose,{1:bend,-1:bend})
        bolt(b,f((0,pin*.86)),r*.9)
    elif pose=='wind':
        P=(0,-150)
        halves(b,fn,{s:T(P,s*.5-.1) for s in(1,-1)},pose,{1:-13,-1:13})
        bolt(b,P,9)
    else:
        halves(b,fn,{-1:T((-100,-176),-.1),1:T((96,-176),.16)},pose,{-1:-13,1:13})
        bolt(b,T((-100,-176),-.1)((-3,pin*.86)),r*.9)
    return b
if __name__=='__main__':
    ims=[make(l,p) for l in LOOKS for p in('still','wind','halves')];sheet(ims,sys.argv[1],cols=3,bg=(176,146,100))

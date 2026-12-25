from kit import *
# Each look is made of two halves; `half(side)` draws one, about the pin at (0,0), blade up, handle down.
def handle(b,f,s,mat='Wood',L=142,r=8,bend=0):
    """one staff, sawn in two along its length: the cut face is pale and dead straight"""
    pts=[(s*7+bend*math.sin(math.pi*u),-6+u*(L+6)) for u in(0,.2,.4,.6,.8,1)]
    m=b.add(limb(f(pts),[r,r*.9,r*.9,r,r+2]),mat,1,sh=5,hi=2,line=True)
    cut=limb(f([(p[0]-s*(r-2.2),p[1]) for p in pts]),[1.6,1.6]);b.add(cut&m,'Skin',1)
    return m

def last_hedge(b,f,s,bend=0,open_=False):
    """1. the last perfect hedge, and the blade is its cut face"""
    handle(b,f,s,bend=bend)
    o=[(0,-196),(s*14,-176),(s*38,-128),(s*56,-78),(s*61,-34),(s*54,-6)]
    out=curve(o);T_=poly(f(out+[(s*50,0),(0,0)]))
    tree=b.add(T_,'Leaf',0,line=True)
    if s<0:
        base=[(-8,-206),(-13,-180),(-20,-158),(-25,-136),(-32,-114),(-35,-92),(-39,-72),(-38,-50),(-40,-30),(-37,-10),(-38,4)]
        edge=[]
        for k,(x,y) in enumerate(base[:-1]):  # the light stops in clumps, as it does on a clipped hedge
            x2,y2=base[k+1];edge+=[(x,y),(x+7,(y*.6+y2*.4)),(x+5,(y*.25+y2*.75))]
        lit=poly(f(edge+[(-90,4),(-90,-210)]))
        b.shade(tree&lit,1);b.shade(tree&lit&~shift(T_,3,3),2)
    for x,y in(([(-16,-120),(-22,-96),(-14,-88),(-26,-24),(-12,-28),(-50,-60),(-47,-88),(-42,-22)]) if s<0 else [(14,-140),(20,-86),(46,-44),(16,-30),(36,-26),(12,-98),(50,-70),(40,-78)]):
        b.shade(poly(f([(x-4,y+1),(x,y-3),(x+4,y),(x,y+2)]))&tree&(b.l==0),1) if (x>-40) else b.shade(poly(f([(x-4,y+1),(x,y-3),(x+4,y),(x,y+2)]))&tree,0)
    # its blade: the one straight bright line
    bl=b.add(poly(f([(-s*1,-208),(s*5,-186),(s*6,-20),(s*3,8),(-s*1,8)])),'Bone',2 if s<0 else 1,line=True)
    if s>0: b.shade(bl&poly(f([(3,-240),(30,-240),(30,20),(3,20)])),0)
    # an eye clipped into the leaves: all but shut, not amused
    h=0 if not open_ else 4
    b.add(poly(f([(s*13,-55),(s*28,-59),(s*46,-65),(s*42,-52+h*.4),(s*30,-45+h),(s*19,-46+h)]),True),'Ink',1,fix=True)
    b.add(poly(f([(s*18,-53),(s*30,-55),(s*40,-58),(s*34,-50+h*.5),(s*24,-49+h*.5)]),True),'Spark',2,fix=True)
    if s>0: # the wizard's one snip
        bite=poly(f([(90,-146),(49,-137),(36,-131),(38,-122),(25,-116),(23,-106),(33,-101),(29,-93),(42,-88),(62,-90),(90,-90)]))
        b.erase(bite)
        for p,q in(((28,-119),(37,-122)),((25,-104),(36,-103)),((31,-93),(42,-95))): b.add(limb(f([p,q]),[2,2],False),'Skin',2,fix=True)

def the_view(b,f,s,bend=0,open_=False):
    """2. the sunset it was thrown out for, in its blades"""
    handle(b,f,s,mat='Oil',bend=bend)
    o=[(0,-200),(s*14,-170),(s*35,-122),(s*49,-74),(s*48,-34),(s*30,-6),(0,8)]
    bl=b.add(poly(f(curve(o))),'Stone',0,line=True)
    y=lambda t:poly(f([(-90,t),(90,t),(90,30),(-90,30)]))
    b.add(bl&y(-112),'Fire',0);b.add(bl&y(-72),'Fire',1)
    b.add(bl&disc(f((0,-42)),36*f.k),'Fire',2);b.add(bl&disc(f((0,-38)),25*f.k),'Spark',2)
    b.glow.append((f((0,-42)),80,(255,170,70),.22))
    # a hedge cut dead straight, but for the hole he had made in it
    hedge=[(-90,40),(-90,-44),(-17,-44),(-13,-39),(-15,-34),(-5,-31),(3,-34),(11,-31),(13,-39),(17,-44),(90,-44),(90,40)]
    b.add(bl&poly(f(hedge)),'Ink',1,fix=True)
    e=bl&~shift(bl,4,2) if s<0 else bl&~shift(bl,-3,0)
    b.add(e,'Bone',2 if s<0 else 0)
    # eyes shut: it will not look
    if open_: b.add(poly(f([(s*11,-18),(s*22,-24),(s*36,-28),(s*30,-18),(s*18,-15)])),'Spark',2,fix=True)
    else: b.add(limb(f([(s*13,-23),(s*22,-18),(s*32,-24)]),[1.2,2,1.2]),'Spark',2,fix=True)

def plumb(b,f,s,bend=0,open_=False):
    """3. straight steel that sights along its own edge"""
    handle(b,f,s,mat='Oil',r=7.5,bend=bend)
    B=poly(f([(0,-206),(s*27,-40),(s*46,-32),(s*46,-6),(s*24,8),(0,8)]))
    bl=b.add(B,'Bone',1 if s<0 else 0,line=True)
    if s<0: b.shade(bl&poly(f([(0,-210),(-14,-40),(-20,-30),(-70,-22),(-70,-60)])),2)
    else: b.shade(bl&poly(f([(0,-206),(9,-40),(9,8),(0,8)])),1)
    if s<0:
        b.add(poly(f([(-39,-24),(-9,-19),(-13,-10),(-24,-7),(-35,-13)])),'Ink',1,fix=True);b.add(poly(f([(-28,-20),(-18,-19),(-18,-12),(-24,-10),(-28,-13)])),'Spark',1,fix=True)
    else: b.add(limb(f([(11,-14),(22,-19),(37,-13)]),[1.8,3,1.8]),'Ink',1,fix=True)

def pinned(b,at,r=8): b.add(disc(at,r),'Oil',2,sh=5,line=True,fix=False)
def bob(b,at,L=58):
    b.add(limb([at,(at[0],at[1]+L)],[1,1],False),'Bone',2,fix=True)
    x,y=at[0],at[1]+L;m=b.add(poly([(x-8,y),(x+8,y),(x+7,y+10),(x,y+28),(x-7,y+10)]),'Spark',1,sh=5,hi=2,line=True)
LOOKS=dict(hedge=last_hedge,view=the_view,plumb=plumb)
def make(look,pose='still'):
    b=Body();fn=LOOKS[look];P=(0,-142)
    if pose=='still':
        tilt={'hedge':-.05,'view':.10,'plumb':-.13}[look];bend={'hedge':10,'view':-16,'plumb':0}[look]
        f=T((-math.sin(tilt)*-1*142,-142),tilt)
        f=T((math.sin(tilt)*142,-142*math.cos(tilt)),tilt)
        for s in(1,-1): fn(b,f,s,bend)
        c=f((0,2 if look!='view' else 4))
        if look!='hedge': pinned(b,c,7)
        if look=='plumb': bob(b,(c[0],c[1]+6))
    elif pose=='wind':
        P=(0,-126);tl=-.12
        for s in(1,-1): fn(b,T(P,s*.52+tl),s,s*-12,True)
        pinned(b,P,8)
        if look=='plumb': bob(b,(P[0],P[1]+6),66)
    else:
        for s,x,t in((-1,-96,-.14),(1,92,.2)): fn(b,T((x,-142),t),s,s*12,True)
        if look=='plumb': bob(b,(-96,-136))
    return b
if __name__=='__main__':
    sheet([make(l,p) for l in LOOKS for p in('still','wind','halves')],sys.argv[1],cols=3)

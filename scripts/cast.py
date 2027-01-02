"""The four characters of docs/milestones/character-rooms.md (throwaway)."""
from __future__ import annotations
import math, sys
sys.path.insert(0, "/home/user/spellmerge/tools/boss_designs")
from shapes import *  # noqa
import sprite_rules as sr
P = sr.PALETTE
SIZE = (120, 144)
FX, FY = 60.0, 136.0
WOOD = dict(material="Wood", surface="grain")
Tau = math.tau

def smooth(t): t=max(0.0,min(1.0,t)); return t*t*(3-2*t)
def span(t,a,b): return smooth((t-a)/(b-a))
def hump(t,a,b,c,d): return span(t,a,b)*(1-span(t,c,d))

def star(c, r, mat="Spark", shade=2, thin=0.22):
    pts=[]
    for i in range(8):
        a=i*math.pi/4 - math.pi/2; q=r if i%2==0 else r*thin
        pts.append((c[0]+math.cos(a)*q,c[1]+math.sin(a)*q))
    return poly(pts, bevel=0, colour=P[mat][shade], seam=False)

def face(c, gap, rx, ry, look, blink, lidm, lid=(0.25,0.25), brow=None, browm="Wood", thick=1.5):
    """Two eyes; `blink` 0 to 1; `brow`: ((inner dx,dy),(outer dx,dy)) from each eye's middle."""
    out=[]
    for s in (-1,1):
        e=(c[0]+s*gap,c[1])
        out+=eye(e,rx,ry,look)
        l,r = lid if s<0 else (lid[1],lid[0])
        l,r = l+(1-l)*blink, r+(1-r)*blink
        if l>0 or r>0: out+=lidded(e,rx,ry,(l,r),lidm)
        if brow:
            (ix,iy),(ox,oy)=brow if not isinstance(brow,dict) else brow[s]
            a=(e[0]-s*ix,e[1]+iy); b=(e[0]+s*ox,e[1]+oy)
            out.append(limb([a,((a[0]+b[0])/2,(a[1]+b[1])/2-1.0),b],[thick*.8,thick,thick*.6],material=browm))
    return out

# --- the Angel ------------------------------------------------------------------------------------
def wing(root, side, open_, flut):
    """A wing on `root`: an arch of bone, long feathers hung along it and short ones over their roots. `open_` 0 folded to 1 spread."""
    mix=lambda u,v:u+(v-u)*open_
    arch=[(0,0),(mix(5.5,9),mix(-5.5,-9.5)),(mix(11.5,21),mix(-5.0,-16)),(mix(14.5,31),mix(1.5,-17.5))]
    arch=[(root[0]+side*x,root[1]+y+flut*(x/31)*-2.0) for x,y in arch]
    out=[]
    n=8
    for i in range(n):
        k=i/(n-1)                                   # 0 at the tip, 1 by the staff
        (bx,by),_=along(arch,1-k*.86)
        an=math.radians(mix(84+10*k,-28+ (k**.8)*128))
        long=mix(27-15*k,21-8.5*k)
        dx,dy=math.cos(an)*side,math.sin(an)
        m=(bx+dx*long*.55+side*mix(1.2,0),by+dy*long*.55-mix(0,1.0)); tip=(bx+dx*long,by+dy*long)
        out.append(relit(limb([(bx,by),m,tip],[1.9,2.75,.8],material="Bone"),0.30,0.80))
    for i in range(5):
        k=.10+i*.2
        (bx,by),_=along(arch,1-k*.9)
        an=math.radians(mix(86+8*k,0+k*100)); long=mix(10-3*k,8.5-2*k)
        dx,dy=math.cos(an)*side,math.sin(an)
        out.append(relit(limb([(bx,by),(bx+dx*long,by+dy*long)],[2.6,1.5],material="Bone"),0.34,0.66))
    out.append(relit(limb(arch,[2.4,2.7,2.5,1.7],material="Bone"),.2,.5))
    out.append(ball(root,2.6,2.6,material="Spark"))
    return out

def halo(c, rx, ry, lit, tilt=0.0):
    pts=[]
    for i in range(16):
        a=Tau*i/16; x,y=math.cos(a)*rx,math.sin(a)*ry
        pts.append((c[0]+x*math.cos(tilt)-y*math.sin(tilt),c[1]+x*math.sin(tilt)+y*math.cos(tilt)))
    pts.append(pts[0])
    return [relit(limb(pts,[1.55,1.55],material="Spark"),0.1,0.5-0.5*lit)]

def angel(t, give=None):
    g=give if give is not None else 0.0
    w=math.sin(Tau*t); w2=math.sin(Tau*t+1.2)
    op=hump(g,.10,.34,.74,.96) if give is not None else 0.0
    lift=hump(g,.14,.38,.74,.98)*7+ (1.0+1.0*w)
    nod=hump(g,.36,.5,.66,.8)
    fx,fy=FX,FY-3-lift
    line=[(fx,fy),(fx-2.5+w*.4,fy-22),(fx+2.2+w*.6,fy-42),(fx+0.6+w*.9,fy-62)]
    nx,ny=line[-1]
    head=(nx,ny-11+nod*1.5)
    out=[]
    # The far half of the halo lies behind the head, so it is drawn first, whole; the near half again in front.
    hc=(head[0]+w2*.5,head[1]-15.5-op*3.0+nod)
    out+=halo(hc,10.5,3.7,op,-0.10)
    root=(nx,ny+1.5)
    for s in (-1,1): out+=wing((root[0]+s*3.6,root[1]+1.0),s,0.05+0.05*w+op*.95,w2*.6+op*math.sin(g*40)*1.0)
    out.append(limb(line,[2.3,2.5,2.4,2.6],material="Bone",seed=5))
    # Birch: dark dashes across the pale shaft.
    for i,(k,q) in enumerate([(.06,1),(.14,-1),(.22,1),(.27,-1),(.62,1),(.69,-1),(.76,1),(.84,-1),(.9,1)]):
        (x,y),_=along(line,k); out.append(rod((x+q*.2,y),(x+q*2.2,y-.2),.42,colour=P["Stone"][0],seam=False))
    # Its foot: the gold cone it was pushed on to a tree's top with.
    x,y=line[0]; out.append(poly([(x-2.9,y-6),(x+2.9,y-6),(x+1.0,y+3.2),(x-1.0,y+3.2)],bevel=.8,material="Spark")); out.append(band(line,.10,3.2,1.1,material="Spark"))
    # The hand's place, and what is left of the tinsel round it.
    out+= [stretch(line,.36,.52,3.3,material="Fire",surface="wrap"),band(line,.35,3.6,1.1,material="Spark"),band(line,.53,3.6,1.1,material="Spark")]
    # A fir twig and one glass ball, still hooked on.
    (bx,by),_=along(line,.66)
    tw=(bx+7.5,by+2.0)
    out.append(rod((bx,by),tw,.7,material="Wood",seam=False))
    for k in range(5):
        p=(bx+1.5+k*1.5,by+.4+k*.4)
        for s in (-1,1): out.append(rod(p,(p[0]+1.9,p[1]+s*2.5),.55,material="Leaf",seam=False))
    bb=(tw[0]-.6+w*.9,tw[1]+6.0)
    out+= [rod(tw,(bb[0],bb[1]-3),.3,colour=P["Spark"][0],seam=False),relit(ball(bb,3.1,3.1,lean=.8,material="Fire",glint=True),.62,.93),box_(bb[0]-.9,bb[1]-4,bb[0]+.9,bb[1]-2.6,"Spark")]
    # The neck's collar, and a turned wooden ball for a head, painted once.
    out+= [limb([(nx-5.0,ny+1),(nx,ny+2.2),(nx+5.0,ny+1)],[1.7,2.1,1.7],material="Spark")]
    out.append(relit(ball(head,11.2,10.8,lean=.8,material="Bone"),0.16,0.72))
    # A cap of gold curls, carved.
    hx,hy=head
    for dx,dy,r in [(-9.6,-3.2,2.7),(9.6,-3.2,2.7),(-8.2,-6.8,3.1),(8.2,-6.8,3.1),(-5,-9.4,3.2),(5,-9.4,3.2),(0,-10.4,3.4)]:
        out.append(ball((hx+dx,hy+dy),r,r,lean=.7,material="Spark"))
        out.append(ring((hx+dx,hy+dy),r*.55,r*.28,colour=P["Spark"][0],seam=False))
    for s in (-1,1): out.append(ball((hx+s*7.4,hy+5.2),1.9,1.3,colour=P["Skin"][2],seam=False))
    bl=blink(t) if give is None else max(hump(g,.40,.46,.60,.68)*1.0,0)
    out+=face((hx,hy+.9),4.5,3.5,3.9,(0.0,.45 if give is None else .5),bl,"Bone",(0.10,0.24),((1.0,-5.6),(3.4,-4.4)),"Spark",1.0)
    # The near half of the halo.
    out+=[clip(p,lambda x,y,cy=hc[1]: y>cy+.3) for p in halo(hc,10.5,3.7,op,-0.10)]
    if give is not None:
        # A small ring of light comes off it, falls and grows to the one who took it.
        f=(g-.42)/.34
        if 0<f<1:
            r=4+9*smooth(f); gy=ny+4+ (fy-ny+1)*smooth(f)
            k=2 if f<.8 else 1
            out.append(limb([(nx+math.cos(Tau*i/16)*r,gy+math.sin(Tau*i/16)*r*.42) for i in range(17)],[1.1,1.1],colour=P["Spark"][k],seam=False))
        for i in range(7):
            q=(g-.30-i*.035)/.34
            if 0<q<1:
                a=i*2.4; rr=17+6*math.sin(i*1.7)
                out.insert(0,star((nx+math.cos(a)*(rr+6),head[1]+6-22*q+math.sin(a)*12),3.2*math.sin(math.pi*q)+.3,"Spark",2))
    return out

def box_(x0,y0,x1,y1,mat): return sr.box(x0,y0,x1,y1,bevel=.3,material=mat)
def blink(t,at=.78): 
    d=abs(t-at); return max(0.0,1-d/.045)

# --- the Mentor -----------------------------------------------------------------------------------
def mentor(t, give=None):
    g=give if give is not None else 0.0
    w=math.sin(Tau*t); w2=math.sin(Tau*t+1.0)
    up=hump(g,.06,.18,.22,.28)*9+hump(g,.30,.36,.38,.42)*4      # it lifts its foot and raps
    tip=hump(g,.44,.56,.74,.94)
    fx,fy=FX+1,FY-up
    bob=w*.7
    line=[(fx,fy),(fx+4.5,fy-20),(fx-3.0+w*.3,fy-44+bob*.3),(fx-6.5+w*.5,fy-60+bob),(fx+0.5+w*.6,fy-71+bob)]
    nx,ny=line[-1]
    out=[]
    out.append(clip(limb(line,[3.1,3.1,2.8,2.9,3.2],seed=9,**WOOD),lambda x,y: y<fy-5))
    # A knot with a shoot that never came to anything.
    (kx,ky),_=along(line,.27); out+= [ball((kx+2.4,ky),2.4,2.8,seed=3,**WOOD),ball((kx+3.0,ky),.9,1.1,colour=P["Wood"][0],seam=False)]
    # Its foot is a stump of chalk in a brass holder: it writes with it.
    x,y=line[0]
    out+= [poly([(x-2.5,y-5),(x+2.5,y-5),(x+2.1,y+2.6),(x-1.2,y+3.0)],bevel=.8,material="Bone"),limb([(x-3.0,y-6.6),(x,y-6),(x+3.0,y-6.6)],[1.8,1.9,1.8],material="Spark")]
    # The hand's place.
    out+= [stretch(line,.44,.58,3.8,material="Slate",surface="wrap"),band(line,.43,4.0,1.1,material="Spark"),band(line,.59,4.0,1.1,material="Spark")]
    # The head: a big old knot of wood, leaning over whoever it is teaching.
    lean=.07+.02*w-tip*.05
    h=[]
    h.append(relit(mass([(-13,-6),(-11,-15),(0,-18),(11,-15),(13.5,-6),(11.5,3),(5,8),(-5,8),(-11.5,3)],rim=5,lean=.8,seed=6,cracks=[[(8,2),(10,-3)],[(-10,1),(-8,4)]],**WOOD),0.2,0.76))
    bl=blink(t) if give is None else blink(g,.5)
    look=(.15,.35) if give is None else ((.15,.35+.5*hump(g,.05,.2,.5,.6)))
    for s in (-1,1):
        h+=eye((s*5.6,-3.4),4.5,4.4,look); h+=lidded((s*5.6,-3.4),4.5,4.4,tuple(a+(1-a)*bl for a in ((.34,.20) if s<0 else (.20,.34))),"Wood")
    # Eyebrows so old that they hang down its sides like a beard.
    raise_=hump(g,.44,.54,.74,.9)*2.2
    for s in (-1,1):
        h.append(relit(limb([(s*1.2,-8.6-raise_),(s*7,-11.2-raise_),(s*13.0,-8.4-raise_*.6),(s*16.0+w2*.3*s,-.5),(s*15.2+w2*.9,8+abs(w)*.2),(s*16.8+w2*1.4,14)],[1.6,2.5,2.6,2.3,1.8,.5],material="Bone"),0.34,0.66))
        h.append(limb([(s*12.4,-7.0-raise_*.6),(s*13.4,1),(s*12.6+w2*.7,8.5)],[1.5,1.5,.5],material="Bone"))
    # The cap: the band it sits in, the board over it, a tassel.
    h.append(relit(mass([(-10.5,-13.5),(-10.5,-21),(10.5,-21),(10.5,-13.5),(0,-11.6)],rim=3,lean=.8,smooth=False,material="Slate"),.18,.8))
    h.append(rod((-10.2,-14.8),(10.2,-14.8),.8,material="Spark"))
    h.append(poly([(-23,-22.6),(0,-16.2),(23,-22.6),(23,-20.8),(0,-14.2),(-23,-20.8)],bevel=0,colour=P["Slate"][0]))
    h.append(poly([(-23,-22.8),(0,-29.4),(23,-22.8),(0,-16.2)],bevel=1.4,material="Slate",seam=True))
    h.append(ball((0,-23.2),1.7,1.1,material="Spark"))
    sw=w2*1.3+tip*3
    h.append(limb([(0,-23.4),(-10,-21.6),(-18.4,-20.0),(-19.4+sw*.3,-14),(-19.6+sw*.8,-9)],[.6,.6,.6,.6,.6],material="Spark",seam=False))
    h.append(limb([(-19.6+sw*.8,-9.6),(-19.8+sw,-3.6)],[1.3,2.1],material="Spark"))
    out+=turned(h,(0,0),lean,(nx,ny-4))
    if give is not None:
        # What it chalked on the floor, and the card that comes up out of it, a level better.
        c=(FX+27,FY-4)
        a=span(g,.24,.44); fade=1-span(g,.86,.97)
        if a>0 and fade>0.05:
            n=int(26*a); 
            col=P["Bone"][2 if fade>.6 else 1]
            pts=[(c[0]+math.cos(Tau*i/26-2.4)*13,c[1]+math.sin(Tau*i/26-2.4)*5.6) for i in range(n+1)]
            if len(pts)>1: out=[limb(pts,[.8,.8],smooth=False,colour=col,seam=False)]+out
        r=span(g,.44,.62)*(1-span(g,.84,.96))
        if r>0.02:
            cc=(c[0]+1,c[1]-4-25*span(g,.44,.66)); k=.35+.65*r
            out+=card(cc,k,2 if g>.66 else 1)
            pop=(g-.64)/.2
            if 0<pop<1:
                for i in range(6):
                    an=i*Tau/6+.3; out.append(star((cc[0]+math.cos(an)*(9+9*pop),cc[1]+math.sin(an)*(11+9*pop)),3.0*math.sin(math.pi*pop)+.3,"Spark",2))
    return out

def card(c,k,level,mat="Fire",turn=0.0):
    """A spell card with a bolt on it and its level's pips."""
    q=[relit(poly([(-7,-9.5),(7,-9.5),(7,9.5),(-7,9.5)],bevel=1.1,material="Bone"),.3,.8),
       poly([(-5.2,-7.6),(5.2,-7.6),(5.2,3.4),(-5.2,3.4)],bevel=0,colour=P["Stone"][0],seam=False),
       limb([(-3.4,1.2),(0,-2.2),(2.2,-4.6)],[1.0,1.7,2.3],material=mat,seam=False),ball((2.4,-4.6),1.3,1.3,colour=P[mat][2],seam=False)]
    for i in range(level): q.append(ball(((i-(level-1)/2)*4.4,6.4),1.5,1.5,colour=P["Spark"][1],seam=False))
    return turned(q,(0,0),turn,c,k)

# --- the Trickster --------------------------------------------------------------------------------
def trickster(t, give=None):
    g=give if give is not None else 0.0
    w=math.sin(Tau*t); w2=math.sin(Tau*t+1.4); w3=math.sin(2*Tau*t)
    sh=hump(g,.06,.12,.24,.32)*math.sin(g*95)           # it shakes its bells
    fan=hump(g,.30,.50,.78,.94)
    hop=abs(math.sin(Tau*t))*1.6 if give is None else hump(g,.26,.34,.38,.46)*6
    fx,fy=FX-2,FY-2-hop
    line=[(fx,fy),(fx-4.5,fy-16),(fx+4.5+w*.3,fy-34),(fx-3+w*.6+sh,fy-52),(fx+2+w+sh*1.5,fy-64)]
    nx,ny=line[-1]
    out=[limb(line,[2.9,3.0,2.9,2.8,2.9],seed=12,**WOOD)]
    # A ribbon wound up it, two colours.
    for i in range(9):
        k=.10+i*.095
        if .44<k<.60: continue
        out.append(band(line,k,3.1,1.15,1.6,material="Void" if i%2 else "Spark"))
    out+= [stretch(line,.44,.58,3.7,material="Void",surface="wrap"),band(line,.43,3.9,1.1,material="Spark"),band(line,.59,3.9,1.1,material="Spark")]
    out.append(ball((fx,fy-1.5),3.7,3.7,material="Spark",glint=True)); out.append(rod((fx-1.6,fy+.2),(fx+1.6,fy+.2),.5,colour=P["Spark"][0],seam=False))
    h=[]
    # The cap's three horns, a bell on each, behind the face.
    def horn(pts,mat,sway,bellr=2.9):
        pts=[(x+sway*(i/(len(pts)-1))**2*2.4,y+abs(sway)*(i/(len(pts)-1))**2*.7) for i,(x,y) in enumerate(pts)]
        e=pts[-1]; b=(e[0],e[1]+2.6)
        return [relit(limb(pts,[6.6,5.6,3.9,1.5],material=mat),.24,.74),ball(b,bellr,bellr,material="Spark",glint=True),rod((b[0]-1.3,b[1]+1.0),(b[0]+1.3,b[1]+1.0),.45,colour=P["Spark"][0],seam=False)]
    s1,s2,s3=w2+sh*2,w+sh*2,-w2+sh*2
    # The ruff under it: points in two colours.
    h.append(limb([(-13,5.5),(0,9.5),(13,5.5)],[2.0,2.6,2.0],material='Void'))
    for i in range(7):
        a=math.radians(200-i*36.7); dx,dy=math.cos(a),abs(math.sin(a))
        x=(i-3)*4.6; 
        yy=8.6-abs(i-3)*1.0; h.append(poly([(x-3.0,yy-2),(x+3.0,yy-2),(x*1.22,yy+8.4-abs(i-3)*.6+w3*.3)],bevel=.8,material="Spark" if i%2 else "Void"))
    h+=horn([(1,-9),(2,-20),(-1,-28),(-8,-31)],"Spark",s2)
    h+=horn([(-5,-7),(-14,-16),(-23,-15),(-26,-5)],"Void",s1)
    h+=horn([(5,-7),(14,-16),(23,-14),(25,-3)],"Void",s3)
    # The face: a mask, pale on one side.
    o=[(-11,-5),(-9.5,-10),(0,-12),(9.5,-10),(11,-5),(9.5,2.5),(4,8),(0,9.6),(-4,8),(-9.5,2.5)]
    h.append(relit(mass(o,rim=4.5,lean=.8,material="Bone"),.18,.74))
    dark=relit(mass(o,rim=4.5,lean=.8,material="Void",seam=False),.44,.9); h.append(clip(dark,lambda x,y: x>.6+.7*math.sin(y*.5)))
    # The cap's edge over the brow.
    h.append(limb([(-11.6,-6.5),(-6,-10.4),(0,-11.6),(6,-10.4),(11.6,-6.5)],[1.9,2.1,2.2,2.1,1.9],material="Spark"))
    bl=blink(t,.5); wink=hump(g,.50,.56,.70,.78) if give is not None else 0
    lk=(.55*math.sin(Tau*t),.1) if give is None else (0,-.35*fan)
    h+=eye((-5.0,-1.4),4.3,4.8,lk); h+=lidded((-5.0,-1.4),4.3,4.8,tuple(a+(1-a)*bl for a in (.05,.22)),"Bone")
    h+=eye((5.4,-1.0),3.7,3.5,lk); h+=lidded((5.4,-1.0),3.7,3.5,tuple(a+(1-a)*max(bl,wink) for a in (.42,.26)),"Void")
    h.append(limb([(-2.2,-6.0),(-5.5,-8.0),(-9.3,-6.2)],[1.0,1.3,.8],material="Oil")); h.append(limb([(2.0,-3.9),(5.5,-5.6),(9.2,-6.2)],[1.0,1.3,.8],material="Oil"))
    # A diamond painted under one eye.
    h.append(poly([(-5,4.2),(-3.8,6.0),(-5,7.8),(-6.2,6.0)],bevel=0,colour=P["Void"][1],seam=False))
    out+=turned(h,(0,0),.05+.06*w+sh*.10+ .12*fan,(nx,ny-6))
    if fan>.02:
        # Three cards out of the cap, face down: every one has a price.
        for i in (-1,0,1):
            a=i*.55*fan; r=8+34*fan
            cc=(nx+2+math.sin(a)*r*1.05,ny-14-math.cos(a)*r+abs(i)*3)
            q=[relit(poly([(-6.2,-8.4),(6.2,-8.4),(6.2,8.4),(-6.2,8.4)],bevel=1.1,material="Void"),.3,.8),
               poly([(0,-5.6),(3.8,0),(0,5.6),(-3.8,0)],bevel=.6,material="Spark"),ball((0,0),1.1,1.5,colour=P["Void"][0],seam=False)]
            out+=turned(q,(0,0),a*.8+.03*w,cc,.4+.6*fan)
            z=(g-.44-.05*(i+1))/.2
            if 0<z<1: out.append(star((cc[0]+5,cc[1]-7),4.2*math.sin(math.pi*z),"Spark",2))
    return out

# --- the Veteran ----------------------------------------------------------------------------------
def veteran(t, give=None):
    g=give if give is not None else 0.0
    w=math.sin(Tau*t); w2=math.sin(Tau*t+1.1)
    st=hump(g,.05,.16,.19,.235)                       # it lifts itself and stamps
    att=hump(g,.235,.30,.84,.98)                      # at attention: straight, chin up
    fx,fy=FX-4,FY-9*st
    b=1-att
    line=[(fx,fy),(fx+2.5*b,fy-22),(fx-2.0*b+w*.2,fy-44+w*.3),(fx+1.5*b+w*.4,fy-62+w*.5-2.5*att)]
    nx,ny=line[-1]
    out=[]
    # The colours: a torn pennant from the bar under its blade. Hangs at rest; out straight as it is raised.
    un=.20+.80*hump(g,.30,.46,.82,.97)
    bar=(nx+3,ny-24)
    pts_t,pts_b=[],[]
    n=9
    for i in range(n):
        k=i/(n-1); 
        sag=(1-un)*k*k*14
        wv=math.sin(k*5.5-Tau*(t if give is None else g*4))*(1.2+2.0*un)*k
        x=bar[0]+k*(13+27*un); y=bar[1]-5+sag+wv
        pts_t.append((x,y)); pts_b.append((x-k*(1-un)*3,y+14-3.5*k))
    tail=[(pts_t[-1][0]-7,(pts_t[-1][1]+pts_b[-1][1])/2+.8)]
    shape=pts_t+tail+pts_b[::-1]
    out.append(relit(mass(shape,rim=3,lean=.3,smooth=False,wobble=.5,material="Water"),.34,.78))
    stripe=[(a[0],a[1]+ (b_[1]-a[1])*.40) for a,b_ in zip(pts_t,pts_b)][:-1]; stripe2=[(a[0],a[1]+(b_[1]-a[1])*.62) for a,b_ in zip(pts_t,pts_b)][:-1]
    out.append(clip(poly(stripe+stripe2[::-1],bevel=0,colour=P["Bone"][1],seam=False),lambda x,y:True))
    hx,hy=pts_b[5]; out.append(ball((hx,hy-1.2),1.7,2.0,colour=OUTLINE,seam=False))   # a hole
    # The shaft: thick and straight, a notch for every fight.
    out.append(clip(limb(line,[3.3,3.6,3.5,3.4],seed=17,**WOOD),lambda x,y: y<fy-8))
    for i in range(5):
        (x,y),_=along(line,.70+i*.035); out.append(rod((x-2.6,y),(x+1.0,y-.7),.5,colour=P["Wood"][0],seam=False))
    (x,y),_=along(line,.86); out.append(rod((x-2.6,y+1.6),(x+1.0,y-5),.5,colour=P["Wood"][0],seam=False))
    x,y=line[0]
    out+= [poly([(x-3.6,y-9),(x+3.6,y-9),(x+2.8,y-1.6),(x,y+2.6),(x-2.8,y-1.6)],bevel=1.1,material="Slate"),limb([(x-3.9,y-9),(x,y-8.4),(x+3.9,y-9)],[1.3,1.4,1.3],material="Stone",raised=True)]
    out+= [stretch(line,.36,.54,4.2,material="Skin",surface="wrap"),band(line,.35,4.5,1.2,material="Slate"),band(line,.55,4.5,1.2,material="Slate")]
    # Its head: a knot of wood under a dented iron hat, a spear's blade through the hat.
    h=[]
    h.append(limb([(0,-16),(0,-26)],[2.3,1.9],material="Slate"))
    h.append(limb([(-7.5,-22.2),(0,-22.6),(8.5,-22.2)],[1.4,1.6,1.4],material="Spark"))
    blade=[(-1.8,-25),(-6.6,-30.5),(-6.0,-36),(0,-47.5),(3.2,-41.5),(1.9,-39.4),(5.6,-37.6),(6.6,-30.5),(1.8,-25)]
    h.append(relit(poly(blade,bevel=2.0,material="Bone"),.30,.86))
    h.append(clip(poly(blade,bevel=0,colour=P["Bone"][0],seam=False),lambda x,y:False))
    h.append(rod((0,-43),(0,-27),.55,colour=P["Bone"][0],seam=False))
    h.append(relit(mass([(-10.5,-5),(-9,-10),(9,-10),(10.5,-5),(9.5,3),(4,7.5),(-4,7.5),(-9.5,3)],rim=4.5,lean=.8,seed=8,**WOOD),.2,.78))
    bl=blink(t,.3)
    lk=(.25*math.sin(Tau*t+.6),.15) if give is None else (0,-.1)
    h+=eye((-4.7,-1.8),4.1,4.0,lk); h+=lidded((-4.7,-1.8),4.1,4.0,tuple(a+(1-a)*bl for a in (.34,.28)),"Wood")
    h+=eye((5.0,-1.8),3.7,3.3,lk); h+=lidded((5.0,-1.8),3.7,3.3,tuple(a+(1-a)*bl for a in (.40,.52)),"Wood")
    h.append(rod((6.4,-6.5),(8.0,3.6),.55,colour=P["Skin"][2],seam=False))     # an old scar
    # The moustache: horsehair, and proud of it.
    for s in (-1,1):
        h.append(relit(limb([(s*.4,4.4),(s*5,4.6+w2*.2),(s*10.5,6.6+w2*.3),(s*14.6,3.4+w2*.9-1.6*att)],[2.0,2.9,2.1,.5],material="Bone"),.32,.64))
    # The hat.
    h.append(relit(mass([(-11.5,-7.5),(-11.4,-13),(-7,-17.6),(0,-18.8),(7,-17.6),(11.4,-13),(11.5,-7.5),(0,-5.6)],rim=5,lean=.9,material="Stone",raised=True),.20,.70))
    h.append(ball((5.6,-13.0),2.4,1.7,lean=-.9,material="Stone",raised=True))
    h.append(relit(limb([(-17,-5.6),(-9,-8.6),(0,-9.4),(9,-8.6),(17,-5.6)],[1.5,2.3,2.5,2.3,1.5],material="Stone",raised=True),.22,.66))
    for dx in (-7,0,7): h.append(ball((dx,-9.0+abs(dx)*.06),.9,.8,colour=P["Spark"][1],seam=False))
    out+=turned(h,(0,0),-.03*b+.02*w*b-.03*att,(nx,ny-6))
    if give is not None:
        # The stamp: dust from under its foot.
        d=(g-.235)/.24
        if 0<d<1:
            for i in range(8):
                s=-1 if i%2 else 1; r=(6+i*2.2)*d+4; q=(1-d)*(2.6-.15*i)+.2
                out.append(ball((fx+s*r,FY+1-4*math.sin(math.pi*d)*(.5+.1*i)),q,q*.8,colour=P["Tomb"][2 if i%3 else 1],seam=False))
        z=(g-.46)/.2
        if 0<z<1: out.append(star((nx,ny-53),6.5*math.sin(math.pi*z),"Bone",2))
    return out

CAST={"angel":angel,"mentor":mentor,"trickster":trickster,"veteran":veteran}
if __name__=="__main__":
    from pathlib import Path
    from concurrent.futures import ProcessPoolExecutor
    def one(j):
        n,t,g,o=j; Path(o).write_bytes(sr.draw(CAST[n](t,g),*SIZE).png())
    jobs=[(n,0.1,None,f"k_{n}_0.png") for n in CAST]+[(n,0.1,x,f"k_{n}_{i+1}.png") for n in CAST for i,x in enumerate((.36,.62))]
    import multiprocessing as mp
    ps=[]
    with ProcessPoolExecutor(4) as ex: list(ex.map(one_,jobs)) if False else None
    for j in jobs: one(j)
    from PIL import Image
    W,H=240,288
    sheet=Image.new("RGB",(W*2*4,H*2*3),(70,62,58))
    for c,n in enumerate(CAST):
        for r in range(3):
            im=Image.open(f"k_{n}_{r}.png").convert("RGBA").resize((W*2,H*2),0); sheet.paste(im,(c*W*2,r*H*2),im)
    sheet.save("keys.png")

import sys
from kit import *
W_BR=ramp('#2c1d24','#46303a','#64474a','#866153','#ab8464')
def cone(c,cx,foot,top,wb,wt,rmp,n,seed,rr=(5,10),R=7,jag=26,k=6,**kw):
    r=np.random.default_rng(seed); ds=[]
    for j in range(n):
        u=-1+2*(j+.5)/n+r.uniform(-.06,.06); y1=foot-abs(u)**2*(foot-top)*.13-r.uniform(0,jag); rad=r.uniform(*rr)
        ds.append(capsule(c.xx,c.yy,cx+u*wt,top+abs(u)**2*12,cx+u*wb,y1,rad*1.15,rad))
    s=smin(ds,k); wax(c,s,rmp,R=R,**kw); return s
def eye(c,x,y,rx,ry,open_,glow,look=(0,0)):
    s=circ(c.xx,c.yy,x,y,rx+3,ry+3); c.put(s<0,hx('#1a1016'))
    lid=y-ry+2*ry*(1-open_)
    e=circ(c.xx,c.yy,x,y,rx,ry)<0; vis=e&(c.yy>lid+((c.xx-x)/rx)**2*2)
    c.put(vis,hx('#f4e2b0') if glow else hx('#d4d0e0')); 
    c.put(vis&(circ(c.xx,c.yy,x,y,rx,ry)>-3),hx('#e0a83c') if glow else hx('#a39fb8'))
    c.put(vis&(circ(c.xx,c.yy,x+look[0],y+look[1],4.2,8)<0),INK)
    l=e&~vis; c.put(l,W_BR[2]); c.put(l&(c.yy<y-ry+5),W_BR[3]); c.put(e&(np.abs(c.yy-lid-((c.xx-x)/rx)**2*2)<1.6),W_BR[0]*.6)
def mound(lit,open_):
    c=Can(330,420); cx,ft=165,404
    # the staff that stuck in it, long ago: a crook of old wood with candles along its curl
    W=ramp('#2a1b22','#4b3030','#754a38','#a06b46','#c8935c')
    pts=[(cx+6,300),(cx+4,190),(cx+16,110)]+[(cx-14+34*np.cos(a),92-40*np.sin(a)) for a in np.linspace(-.35,3.9,16)]
    d=np.min([capsule(c.xx,c.yy,*p,*q,9,9) for p,q in zip(pts,pts[1:])],axis=0)
    c.put(d<0,tone(lab(bevel(d,9),None,None,1),W,(-.05,.3,.68,.9))); e=(d<0)&(d>-1.5); c.put(e&((c.xx>cx)|(c.yy>100)),W[0])
    cone(c,cx,ft,170,142,34,W_BR*.85,17,1,(9,15),R=9,jag=12)
    cone(c,cx+4,ft-22,168,124,30,W_VI*.85,15,2,(6,11),jag=50)
    cone(c,cx-3,ft-38,160,112,30,W_BR,17,3,(7,12),jag=46)
    cone(c,cx+2,ft-92,150,88,30,W_RD*.95,15,4,(5,8),jag=62)
    cone(c,cx,ft-84,146,86,30,W_OC*.95,15,8,(5,9),jag=80)
    cone(c,cx-2,ft-168,126,60,26,W_IV,13,5,(5,8),jag=60)
    # the face: brows of wax, two great eyes
    ey=262
    for sx in(-1,1):
        eye(c,cx+sx*33-2,ey,21,17,open_,lit,(-4,3))
    for sx in(-1,1):
        wax(c,smin([capsule(c.xx,c.yy,cx+sx*62-2,ey-14,cx+sx*34-2,ey-22,7,10),capsule(c.xx,c.yy,cx+sx*34-2,ey-22,cx+sx*8-2,ey-9,10,6),capsule(c.xx,c.yy,cx+sx*60-2,ey-12,cx+sx*64-2,ey+24+sx*6,5,4)],5),W_OC,R=7,shadow=(1,4),sk=.6)
    wax(c,smin([capsule(c.xx,c.yy,cx-2,ey-6,cx-5,ey+34,5,10),capsule(c.xx,c.yy,cx-5,ey+30,cx-16,ey+78,8,3)],5),W_IV,R=7,shadow=(3,4))
    for x,y,h,r_ in((cx-30,152,34,6),(cx-14,140,46,7),(cx+34,150,28,6),(cx+20,142,20,5),(cx-44,170,26,5),(cx+50,172,34,6),(cx-88,330,30,6),(cx+92,344,24,6),(cx+78,352,36,7),(cx-104,356,20,5)): candle(c,x,y,h,r_,W_IV,lit and x not in(cx+50,cx-44,cx+34),int(x))
    for x,y,h in((cx-46,88,22),(cx-14,52,24),(cx+18,86,18)): candle(c,x,y+4,h,5,W_IV,lit,int(x)+3)
    c.outline(); c.save(f'mound_{"lit" if lit else "out"}.png')
def pile(name,seed,cs,lit,w=150,h=170,bw=54):
    c=Can(w,h); cx,ft=w/2,h-14
    cone(c,cx,ft,ft-40,bw,bw*.5,W_BR*.9,11,seed,(7,11),jag=8); cone(c,cx+2,ft-8,ft-48,bw*.86,bw*.5,[W_VI,W_RD][seed%2]*.9,11,seed+1,(4,7),jag=24)
    cone(c,cx,ft-13,ft-54,bw*.75,bw*.48,W_OC*.9,11,seed+2,(4,7),jag=24)
    for i,(x,y,hh,r_) in enumerate(cs):
        rm=[W_IV,W_IV,W_OC,W_RD][(seed+i)%4]; candle(c,cx+x,ft-y,hh,r_,rm,lit and i!=1,seed+i)
    cone(c,cx-3,ft-30,ft-56,bw*.5,bw*.4,W_IV*.96,9,seed+3,(3,6),jag=20)
    for i,(x,y,hh,r_) in enumerate(cs[-2:]): candle(c,cx+x*.6,ft-y+16,hh*.6,r_,W_IV,lit and i==0,seed+i+40)
    c.outline(); c.save(f'{name}_{"lit" if lit else "out"}.png')
def wheel(lit):
    """the chandelier that fell, flat on the floor, half sunk"""
    c=Can(330,300); cx,cy=165,160; R=112; xx,yy=c.xx,c.yy
    IR=ramp('#15131f','#262433','#3c394c','#5c586e','#8d889c')
    rr=np.hypot(xx-cx,yy-cy)
    def bar(s,rm=IR,w=5,sh=(4,6)): wax(c,s,rm,R=w,shadow=sh,sk=.55,spec=False,th=(.1,.45,.75,.93))
    for a in np.linspace(.25,.25+np.pi*2,6,endpoint=False)[:6]: bar(capsule(xx,yy,cx,cy,cx+np.cos(a)*R,cy+np.sin(a)*R,5,5))
    bar(np.abs(rr-R)-9,w=8); bar(np.abs(rr-46)-5); bar(rr-19,w=12)
    for a in np.linspace(0,2*np.pi,24,endpoint=False): c.put(np.hypot(xx-cx-np.cos(a)*R,yy-cy-np.sin(a)*R)<2.1,IR[4])
    # its chain, run out over the floor
    for i in range(9):
        x,y=cx+100+i*8,cy-92-i*2-6*np.sin(i); s=np.abs(circ(xx,yy,x,y,7 if i%2 else 5,4.5))-1.7; bar(s,w=2,sh=(2,3))
    r=np.random.default_rng(5)
    for q in range(8):
        a=q*np.pi/4+.65; x,y=cx+np.cos(a)*R,cy+np.sin(a)*R
        ds=[circ(xx,yy,x,y,17,12)]+[capsule(xx,yy,x,y,x+r.uniform(-34,34),y+r.uniform(4,30),6,3.5) for _ in range(5)]
        wax(c,smin(ds,5),W_BR,R=6,shadow=(3,4)); wax(c,smin([d+5 for d in ds],5),[W_OC,W_IV,W_RD,W_IV][q%4]*.95,R=5,shadow=None)
    for q in sorted(range(8),key=lambda q:np.sin(q*np.pi/4+.65)):
        a=q*np.pi/4+.65; x,y=cx+np.cos(a)*R,cy+np.sin(a)*R; candle(c,x,y+2,[30,18,38,24,14,34,22,28][q],[7,6,8,7,7,8,6,7][q],W_IV,lit and q in(0,2,3,5,7),q)
    c.save(f'wheel_{"lit" if lit else "out"}.png')
def row(lit,name,xs,seed):
    c=Can(int(xs)+40,90); r=np.random.default_rng(seed); x=16
    its=[]
    while x<xs+20: its.append((x,r.uniform(10,52),r.uniform(4,8))); x+=r.uniform(9,21)
    for x,h,rad in its: candle(c,x,80+r.uniform(-3,3),h,rad,[W_IV,W_IV,W_OC,W_IV,W_RD][r.integers(5)],lit and r.random()<.42,int(x))
    c.outline(); c.save(f'{name}_{"lit" if lit else "out"}.png')
if __name__=='__main__':
    from multiprocessing import Pool
    P=Pool(4); J=[]
    for l in(0,1):
        J+=[P.apply_async(mound,(l,.62 if l else .34)),P.apply_async(wheel,(l,)),P.apply_async(pile,('pile1',2,[(-26,40,58,8),(-6,46,84,9),(16,42,50,8),(30,34,34,7)],l)),P.apply_async(pile,('pile2',5,[(-20,40,34,8),(2,46,60,10),(24,36,46,7)],l,130,140,44)),
        P.apply_async(row,(l,'row1',440,1)),P.apply_async(row,(l,'row2',250,2)),P.apply_async(row,(l,'row3',80,3))]
    [j.get() for j in J]

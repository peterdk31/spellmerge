from lib import *; from eyes import eye,dizzy
W,H=430,340
STAFFX,FOOT=280,600; K=.54; OX,OY=190-280*K,325-600*K
class SK(Sculpt):
    def tr(s,p): return [(q[0]*K+OX,q[1]*K+OY)+tuple(v*K for v in q[2:]) for q in p]
    def tube(s,p,z,*a,**k): return super().tube(s.tr(p),z*K,*a,**k)
    def poly(s,p,z,r,bev=8,*a,**k): return super().poly(s.tr(p),z*K,r,bev*K,*a,**k)
BEND=0.
def bow(x,y):
    """the whole body bends one way, as a mast in the wind"""
    t=max(0,(600-y)/500.); return x+BEND*t*t,y+abs(BEND)*.34*t**3*(abs(BEND)>150)
def sc(cs): return [(bow(x,y)[0]*K+OX,y*K+OY,z*K,r*K,sy) for x,y,z,r,sy in cs]
def pt(x,y): x,y=bow(x,y); return (x*K+OX,y*K+OY)
def staff(img,mood,hot,tilt=0.):
    """a slim, elegant copper staff: long taper, one flame-shaped finial that is its head"""
    s=SK(W,H); X=STAFFX
    def R(p):
        return [bow(x,y)+tuple(r) for x,y,*r in p]
    s.tube(R([(X,FOOT,3)]+[(X,y,14+5*(570-y)/230) for y in range(570,330,-20)]),0,COPPER,1.)
    for y,r in ((556,19),(486,22),(466,22),(364,28)): s.tube(R([(X-r+3,y,7),(X+r-3,y,7)]),12,COPPER,1.)
    # finial: a drop with a needle
    s.poly([tuple(p) for p in np.array([q[:2] for q in R(spline([(X+a*1.55,360-b*1.55) for a,b in ((0,166),(4,122),(24,88),(33,48),(20,12),(0,0),(-20,12),(-33,48),(-24,88),(-4,122),(0,166))],8))])],2,COPPER,46,1.,lambda A,B,d:2.2*np.sin((A*.9+B*.45)/6.)*np.clip((OY+262*K-B)/20,0,1)*np.clip(d/6,0,1))
    st=vnoise(s.X/4,s.Y/60,3); g=(s.m>=0)&(st>.8)&(s.Y>310*K+OY); s.m[g]=s.mat(GREEN)
    if hot: rgb,k=s.light((.1,-.5,.7),amb=.16,kd=.7,ks=1.,metal=[COPPER,GREEN],lits=.45)
    else: rgb,k=s.light((-.6,-.55,.55),amb=.06,kd=.74,ks=1.,metal=[COPPER,GREEN])
    c,sn=math.cos(tilt),math.sin(tilt)
    def at(x,y): return pt(x,y)
    for i,(dx,sd) in enumerate(((-25,-1),(26,1))):
        x,y=at(X+dx,288)
        if mood=='daze': r=(21,26); p=((6,8,5),(-7,-5,5))[i]; dizzy(rgb,x,y,14,16.5,i*2.)
        elif mood=='calm': eye(rgb,x,y,14,16.5,-4.5,3.5,6,.38,.10,0.,sd)
        else: eye(rgb,x,y,14.5,16.5,3*-sd,3,3.6,.32,.5,0,sd,hot=True)
        k=k|(np.hypot((s.X-x)/16.3,(s.Y-y)/19)<1)
    return over(img,rgb,k),k
GLOW=ramp('07060f','0c0b1e','14163a','20325a','4a7a3a','b4e82a','eeffa6')
def cloak(size,seed=2):
    """back and front puffs of a hooded cloak of cloud; size 0..1"""
    rng=np.random.default_rng(seed); X=STAFFX; back=[]; front=[]
    if size<.7:   # calm: a cape of storm on one shoulder, blown out behind it
        P=spline([(206,392),(272,398),(356,418),(446,424),(540,372),(640,286)],16); n=len(P)
        for i,(x,y) in enumerate(P):
            t=i/n; w=np.interp(t,[0,.12,.38,.62,.85,1],[36,58,74,60,36,7])
            for j in range(5): back.append((x+rng.uniform(-10,10),y+30+rng.uniform(-.7,.8)*w,-46,w*.52+4,.86))
            for j in range(4 if i%2==0 else 2):
                u=rng.uniform(-1,1); front.append((x+rng.uniform(-10,10),y+34+u*w*.86,26*(1-u*u)+rng.uniform(-5,5)+(0 if x<330 else 8),w*rng.uniform(.30,.52)+5,.86))
        return back,front
    hole=lambda y: np.interp(y,[120,150,200,255,300,350,430,600],[0,46,76,86,76,46,24,8])
    def put(L,x,y,z,r): L.append((x,y,z,r*rng.uniform(.9,1.1),.88))
    # one mass: hood, two great raised shoulders, and a cape that narrows to the foot
    E=spline([(0,58),(62,84),(98,140),(150,168),(214,150),(246,204),(222,270),(176,330),(132,400),(92,470),(56,536),(24,592)],9)
    for j,(dx,y) in enumerate(E):
        t=j/len(E); r=np.interp(y,[58,150,220,400,592],[40,50,56,40,15])
        for sd in (-1,1):
            for q,zz in ((.80,10),(.45,-20),(.1,-40)): put(back,X+sd*(dx*q),y+6,zz-70,r*1.05)
            if j%3==0:
                put(front,X+sd*(dx-r*.55),y+rng.uniform(-6,6),18+rng.uniform(-6,6),r*.92)
            if j%2==0:
                rr=r*rng.uniform(.38,.56); put(front,X+sd*(dx-r*.10),y+rng.uniform(-9,9),24,rr)
    for y in np.arange(120,590,17):
        w=np.interp(y,E[:,1][np.argsort(E[:,1])],E[:,0][np.argsort(E[:,1])]); h=hole(y)
        for sd in (-1,1):
            x=h+16
            while x<w-18:
                r=np.interp(y,[120,220,400,592],[27,42,30,11])*rng.uniform(.75,1.1); put(front,X+sd*(x+r*.55),y+rng.uniform(-8,8),44*(1-(x/ max(w,1))**2)+rng.uniform(-6,6),r); x+=r*1.0
    # the tail of the cape blows out along the roof
    return back,front
def info(state): return dict(tip=pt(280,92),tip2=pt(420,150),l=pt(96,300),r=pt(464,300),foot=(280*K+OX,600*K+OY))
def draw(state):
    """'calm','charged','daze' -> rgb, mask, lights"""
    global BEND; BEND=0.; img=np.zeros((H,W,3)); k=np.zeros((H,W),bool); X,Y=grid(W,H)
    if state=='daze':
        BEND=190.; img,k=staff(img,'daze',False,0.); BEND=0.
        for i,(x,y) in enumerate(((236,214),(252,176),(222,184))):   # the last wisp
            pass
        c=[]   # what is left of the storm goes round its head
        for ax,ay,z in ((300,120,1.2),(560,96,1.4),(560,300,1.1),(250,280,.9)):
            for dx,dy,r in ((0,0,15),(-15,5,10),(16,5,11),(4,8,11),(-26,9,5),(28,9,6)): c.append((ax+dx*z,ay+dy*z,0,r*z,.8))
        rgb,q,_=puffs(W,H,sc(c),(60,-60,120),3,amb=.12,kd=.8,rough=2.5); e=q&~(np.roll(q,1,0)&np.roll(q,-1,0)&np.roll(q,1,1)&np.roll(q,-1,1)); rgb[e]=OUT; over(img,rgb,q); return img,k|q,info(state)
    XU,YU=(X-OX)/K,(Y-OY)/K; big=state=='charged'; BEND=-90. if big else 62.; b,f=cloak(1. if big else .3)
    if big:
        veins=[]
        for i,((x0,y0),(x1,y1)) in enumerate((((214,214),(66,196)),((348,210),(496,204)),((212,330),(150,470)),((350,322),(404,452)),((268,118),(238,60)))): veins+=bolt(pt(x0,y0),pt(x1,y1),np.random.default_rng(40+i),.30,6,3.6,.3,1)
        vm=blur(seg_mask(W,H,veins,3),12); vn=blur(seg_mask(W,H,veins,3),4)
        rgb,q,_=puffs(W,H,sc(b),(-60,-60,180),1,amb=-.06,kd=.6,rough=3); over(img,rgb,q); k|=q
        d=np.hypot((XU-280)/70,(YU-262)/105); XU=XU-BEND*np.clip((600-YU)/500,0,2)**2; d=np.hypot((XU-280)/70,(YU-262)/105); inn=(np.abs(XU-280-np.sin(YU/60)*4)<np.interp(YU,[120,150,190,250,300,350,430,600],[0,52,86,96,84,54,30,8]))&(YU>120)&(YU<590); v=1.1-d*.62+(fbm(X/15,Y/30,4,5)-.5)*.7; img[inn]=GLOW[clean(np.digitize(v,[.05,.22,.44,.68,.84,.98]))][inn]; k|=inn
        img,ks=staff(img,'mad',True); k|=ks
        ig=lambda x,y:2.2*vm+1.0*vn+.34*np.exp(-((np.hypot(((x-OX)/K-250),((y-OY)/K-290)/1.7)-52)/34)**2); rgb,q,_=puffs(W,H,sc(f),(-60,-60,170),1,amb=.0,kd=.74,rough=3.,glow=ig); over(img,rgb,q); k|=q
        e=q&~(np.roll(q,1,0)&np.roll(q,-1,0)&np.roll(q,1,1)&np.roll(q,-1,1))&(np.roll(k,1,0)&np.roll(k,-1,0)&np.roll(k,1,1)&np.roll(k,-1,1)); img[e]=img[e]*.45
        vis=[v for v in veins]; img=draw_bolt(img,vis,.35,wide=9); k|=seg_mask(W,H,vis,3)>.4
    else:
        key=(-60,-30,170); rgb,q,_=puffs(W,H,sc(b),key,1,amb=.0,kd=.65); over(img,rgb,q); k|=q
        img,ks=staff(img,'calm',False); k|=ks
        rgb,q,_=puffs(W,H,sc(f),key,1,amb=.06,kd=.86,rough=5,glow=lambda x,y:.0*np.exp(-(((x-311)/24)**2+((y-402)/15)**2))); over(img,rgb,q); k|=q
    e=k&~(np.roll(k,1,0)&np.roll(k,-1,0)&np.roll(k,1,1)&np.roll(k,-1,1)); img[e]=OUT
    if not big: img,k=rest(img,k,[((OX+230*K,OY+450*K),(OX+330*K,OY+470*K)),((OX+400*K,OY+490*K),(OX+520*K,OY+440*K)),((OX+560*K,OY+420*K),(OX+640*K,OY+330*K))],5,3.)
    return img,k,info(state)
if __name__=='__main__':
    o=np.zeros((H,W*3,3))+hexc('171a38')
    for i,n in enumerate(('daze','calm','charged')): r,k=draw(n); over(o,r,k,i*W,0)
    save(o,'t_storm.png')

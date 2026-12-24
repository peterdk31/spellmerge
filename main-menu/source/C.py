from cast import *
CX=462; FL=88; KY=200
STR=['fire','ice','arc','void']
def halfw(y):
    y=np.asarray(y,float); return 37+3*np.sin(y*.09)+ (smooth(166,262,y)*.75+.25*smooth(168,200,y))*205
def pillar(p,y0,y1,w=15,ph=0.):
    X,Y=p.X-CX,p.Y; m=(Y<y0)&(Y>y1); k=np.clip((y0-Y)/26,0,1)**.6; W_=w*k*(1+.12*np.sin(Y*.13+ph))
    g=np.clip(1-abs(X)/(W_*3.6+1),0,1)**2*((Y<y0+10)&(Y>y1)); p.add((1,.62,.4),band(g,8,.9)*.75)
    p.over(P['void'][0],m&(abs(X)<W_*1.45+3*(fbm(X*0+3,Y*.09+ph,4,3)-.3)*3)); p.over(P['fire'][0],m&(abs(X)<W_*1.22+2*np.sin(Y*.4)))
    order=[]
    for j,c in enumerate(STR):
        a=Y*.085+j*math.pi/2+ph; order.append((np.cos(a),np.sin(a),c))
    core=m&(abs(X)<W_*.62); p.over(P['spark'][1],m&(abs(X)<W_*.95)); p.over(P['spark'][2],core)
    for front in(False,True):
        for co,si,c in order:
            x0=si*W_*1.12; th=W_*.34*(1+.35*co); v=m&(abs(X-x0)<th)&((co>0)==front); 
            p.over(P[c][0],v); p.over(P[c][1],v&(abs(X-x0)<th*.78)); p.over(P[c][2],v&(abs(X-x0+th*.2)<th*.36))
        if not front: p.over(np.array([1,1,.94]),m&(abs(X)<W_*.42))
def scene():
    p=Pic(); X,Y=p.X,p.Y; glowL=(1.2,.72,.45)
    lights=[(CX,KY,50,(1.25,.75,.42),2.6,95),(CX,150,55,(1.1,.8,.6),1.1,70)]
    # ---- the shaft's back wall and the crypt's dark
    hw=halfw(Y); ins=(abs(X-CX)<hw)&(Y>FL); sx=np.clip((X-CX)/hw,-1,1); 
    ua=np.arcsin(np.clip(sx,-.999,.999))*3.2; row=np.floor(Y/11); u=ua+.5*(row%2); fu=u-np.floor(u); fy=Y/11-row; ju=np.minimum(fu,1-fu)*12*np.sqrt(1-sx*sx+.05); jy=np.minimum(fy,1-fy)*11; j=np.minimum(ju,jy)
    n=nrm(-sx*1.2+(fbm(u*2,Y*.2,3,3)-.5)*1.5+np.where(ju<1.6,np.sign(fu-.5)*.6,0),(fbm(u*3,Y*.25,5,3)-.5)*1.5+np.where(jy<1.6,np.sign(fy-.5)*.7,0),np.full(X.shape,.7))
    h=hash2(row,np.floor(u),3); al=P['stone'][1]*(.75+.5*h[...,None]); L=light(X,Y,n,lights,(.12,.12,.24)); l=lum(L); q=np.clip(np.floor(l*9+.5+bayer(*l.shape)*.8)/9,.05,1.5); wall=al*(L/l[...,None])*q[...,None]; wall[j<.55]*=.3
    # the crypt opening out: the wall gives way to the dark, far pillars in it
    open_=smooth(188,236,Y+14*fbm(X*.05,Y*.03,8,3))[...,None]
    back=hexc('15122a')*(1+.9*np.clip(1-np.hypot((X-CX)/260,(Y-235)/90),0,1)[...,None]); back=back+np.array([.42,.22,.16])*band(np.clip(1-np.hypot((X-CX)/210,(Y-228)/95),0,1)**1.6,9,.9)[...,None]
    for px,w,k in [(255,13,.55),(318,17,.75),(606,17,.75),(560,12,.5),(205,10,.4),(372,10,.5)]:
        c=(abs(X-px)<w*(1+.35*smooth(214,196,Y)+.3*smooth(292,312,Y))); d=c&(Y<330); back[d]=back[d]*(1-k*.8)+OUT*k*.8; e=c&~(np.roll(c,-3*R,1) if px<CX else np.roll(c,3*R,1)); back[e]+=np.array([.16,.09,.08])*np.clip(1.2-abs(px-CX)/230,0,1)
    p.c[:]=wall*(1-open_)+back*open_
    p.glow(CX,150,110,(1,.6,.4),.35,8)
    # ---- the rock the picture is cut through
    edge=hw+(34*(fbm(X*.045,Y*.045,5,4)-.5)+13*(vnoise(X*.16,X*0,6)-.4))*np.clip((Y-160)/40,0,1); rock=(abs(X-CX)>=edge)&(Y>FL)|((Y<=FL)&((X<322+6*np.sin(Y*.1))|(X>612+4*np.sin(Y*.13))))
    f=fbm(X*.035,Y*.05,21,5); st=fbm(X*.012+f*.8,Y*.075,22,4); rk=hexc('1a1730')*(.55+.9*st[...,None]); rk[abs(st-.5)<.012]*=.7; rk[f>.66]*=1.14
    dist=np.abs(X-CX)-edge; lit=np.clip(1-dist/26,0,1)*np.clip(1.1-abs(Y-190)/170,0,1); rk=rk+np.array([.45,.25,.17])*band(lit**2.2,6,.9)[...,None]
    ln=rock&(dist<9)&(Y>FL)&(Y<176); br=np.floor(Y/11+hash2(np.sign(X-CX),0,3)*0); rk[ln]=(P['stone'][1]*(.8+.5*hash2(br,np.sign(X-CX),7)[...,None])*np.array([1.25,.95,.85]))[ln]; rk[ln&((Y%11<1)|(dist>8.2))]=OUT; rk[ln&(dist<1.2)]=np.array([.95,.72,.55])
    p.c[rock]=rk[rock]
    # bits of the old in the rock: roots, skulls, a staff or two that never got all the way down
    rng=np.random.default_rng(6)
    for i in range(13):
        x0=rng.uniform(300,640) if i%3 else rng.uniform(20,300); y0=FL-2 if x0>322 and x0<612 else rng.uniform(-6,30); x,y=x0,y0; a=1.57+rng.uniform(-.5,.5)
        for k in range(26):
            a+=rng.uniform(-.35,.35); a=a*.94+1.57*.06; nx,ny=x+4*math.cos(a),y+4*math.sin(a); d,_=seg(X,Y,(x,y),(nx,ny)); p.over(hexc('3d2a2e')*.8,rock&(d<1.9*(1-k/28))&~ln); x,y=nx,ny
    for nme,x,y,s,rot in [('bone_husk',392,150,.75,.9),('cudgel',560,140,.7,-1.9),('bone_scepter',356,118,.6,2.2),('fork',590,186,.62,1.2)]:
        stray(p,nme,x,y,s,[(CX,150,60,glowL,1.3,70)],rot=rot,amb=(.17,.16,.3),blind=True)
    # ---- home: the wizard's warm room
    rm=(Y<FL-4)&~rock; v=np.clip(1.05-np.hypot((X-CX)/190,(Y-46)/95),0,1); b=band(v,8,.7)[...,None]; plank=np.floor((X)/13); wc=(hexc('5a2f2c')*(1-b)+hexc('e79a4e')*b)*(.88+.2*hash2(plank,plank*0,2)[...,None]); wc[(X%13)<.8]*=.72; p.c[rm]=wc[rm]
    for yy,x0,x1 in [(22,548,604),(44,548,604),(64,548,604)]: # shelves
        p.over(hexc('3d2023'),rm&(abs(Y-yy)<1.6)&(X>x0)&(X<x1)); xx=x0+2
        while xx<x1-4:
            w=rng.uniform(2.5,5.5); hh=rng.uniform(9,16); c=[P['fire'][0],P['leaf'][1],P['blight'][1],P['stone'][1],P['wood'][2]][rng.integers(5)]
            bk=rm&(X>xx)&(X<xx+w)&(Y<yy-1.6)&(Y>yy-1.6-hh); p.c[bk]=c*.95; p.c[bk&(X<xx+1)]=c*1.4; p.c[bk&(X>xx+w-.6)]=c*.45; xx+=w+(rng.random()<.15)*4
    win=rm&((np.hypot(X-362,Y-32)<17)|((abs(X-362)<17)&(Y>32)&(Y<56))); p.over(hexc('3d2023'),rm&((np.hypot(X-362,Y-32)<20)|((abs(X-362)<20)&(Y>=32)&(Y<59)))); p.c[win]=hexc('232a5e'); p.c[win&(np.hypot(X-367,Y-28)<6.5)]=P['bone'][2]; p.c[win&(np.hypot(X-364,Y-26.5)<5.6)]=hexc('232a5e'); p.c[win&((abs(X-362)<.8)|(abs(Y-38)<.8))]=hexc('3d2023')
    slab=(Y>=FL-4)&(Y<FL+7)&(abs(X-CX)>31+2.5*np.sin(X*3))&(X>320)&(X<614); pc=(P['wood'][2]*(.8+.35*hash2(np.floor(X/22),0*X,4)[...,None])); pc[Y>FL-1]*=.55; pc[(X%22)<.9]*=.4; p.c[slab]=pc[slab]; p.c[slab&(Y<FL-3)]=P['skin'][2]*.95; p.c[slab&(Y>=FL+6)]=OUT
    # broken boards thrown up from the hole
    for x,y,a,l in [(420,62,.7,9),(508,54,-.9,10),(498,24,.3,6),(436,20,-1.2,6),(520,76,-.3,7)]:
        t=Thing(x-l,y-l,2*l,2*l); c,s=math.cos(a),math.sin(a); u=(t.X-x)*c+(t.Y-y)*s; w=-(t.X-x)*s+(t.Y-y)*c; t.put((abs(u)<l*.8)&(abs(w)<2),P['wood'][2],nrm(-s*np.sign(w)*.4,c*np.sign(w)*.4,np.ones(u.shape))); put(p,t,[(CX,60,30,(1.2,.9,.6),2,60)],(.3,.25,.25))
    wizard(p)
    # ---- the heap, the four and their spell
    crowd=[(238,256,1.2,'fork'),(278,250,1.15,'bone_scepter'),(312,262,1.35,'torch'),(350,252,1.1,'crypt_mite'),(602,250,1.3,'bone_husk'),(632,262,1.4,'fork'),(252,284,1.2,'splinter')]
    far=[(CX,KY,70,glowL,3.0,130)]
    for x,y,s,nm in crowd: d=math.hypot(CX-x,KY-y); stray(p,nm,x,y,s,far,((CX-x)/d,-.3),amb=(.09,.09,.2),rot=.06*math.sin(x),fade=hexc('15122a'),fadek=.18)
    rubble(p,CX,292,190,372,[(CX,KY,55,glowL,2.6,95)],3,230)
    p.glow(CX,KY,150,(1,.55,.3),.55,9)
    S=[('curl',352,292,-1.0,4.4,1,'round','raised',(.6,-.9),.1),('moon',421,312,-1.36,4.3,3,'heavy','neutral',(.3,-.7),.05),('crystal',503,312,-1.78,4.3,2,'wide','worried',(-.2,-1),-.05),('star',568,294,-2.12,4.5,4,'narrow','furious',(-.6,-.9),-.12)]
    ls=[(CX,KY,46,(1.25,.8,.5),2.7,85),(CX-150,150,120,(.5,.6,1.1),.55,200),(CX+170,150,120,(.5,.6,1.1),.55,200)]
    ths=[staff(h,x,y,a,s,r,flip=1 if x<CX else -1) for h,x,y,a,s,r,*_ in S]
    pillar(p,KY+4,-10)
    flyhat(p); fireball(p,CX,KY,24,8,dirv=(0,-.6))
    for t,c,(h,x,*_) in zip(ths,['ice','arc','fire','void'],S): stream(p,tip(t,15),(CX,KY),c,1 if x<CX else -1)
    for t,(h,x,y,a,s,r,st,mo,lk,tn) in zip(ths,S): put(p,t,ls,(.16,.15,.28)); face(p,t,look=lk,mood=mo,style=st,turn=tn)
    for k,(path,c) in enumerate(CARDS[:6]):
        a=[3.35,-.3,2.72,.38,-2.3,-.85][k]; rx=[96,96,84,86,68,70][k]; card(p,CX+rx*math.cos(a),KY-6+rx*.62*math.sin(a),[-.3,.3,.2,-.2,.35,-.35][k],[.92,.92,.85,.85,.7,.7][k],path,c)
    bolt(p,(CX-14,KY-10),(378,176),4,.6,fork=2); bolt(p,(CX+14,KY-10),(548,184),9,.6,fork=2); bolt(p,(CX+4,118),(CX+34,128),2,.5,fork=0); bolt(p,(CX-3,160),(CX-36,150),7,.5,fork=0)
    # the nearest of the crowd, in front, dark against it
    near=[(258,332,2.5,'bone_husk',.08),(322,346,2.0,'splinter',.1),(620,330,2.7,'cudgel',-.08),(566,350,1.9,'crypt_mite',-.1),(392,352,1.5,'crypt_mite',0)]
    for x,y,s,nm,ro in near: d=math.hypot(CX-x,KY-y); stray(p,nm,x,y,s,[(CX,KY,14,glowL,2.6,150)],((CX-x)/d,-.7),rot=ro,amb=(.10,.09,.2))
    motes(p,120,5,(1,.75,.45),x=(300,625),y=(95,330),fn=lambda x,y:np.clip(1.2-abs(x-CX)/150,0,1)); motes(p,50,8,P['spark'][2],x=(CX-60,CX+60),y=(20,270),size=(1,1.5))
    p.over(OUT,band(smooth(285,60,X)*.55,9,.9)*(Y>90)); return p
def stream(p,a,b,c,sd):
    n=26; pts=[]
    for i in range(n+1):
        t=i/n; x=a[0]+(b[0]-a[0])*t; y=a[1]+(b[1]-a[1])*t; dx,dy=b[0]-a[0],b[1]-a[1]; k=math.sin(t*math.pi)*.32*sd; pts.append((x-dy*k,y+dx*k))
    D=np.full(p.X.shape,99.)
    for i in range(n):
        d,_=seg(p.X,p.Y,pts[i],pts[i+1]); D=np.minimum(D,d-(1.6+2.6*(i/n)+.7*math.sin(i*1.9)))
    p.add(P[c][1],band(np.clip(1-D/12,0,1)**2,5,.8)*.5); p.over(P[c][0],D<1); p.over(P[c][1],D<.1); p.over(P[c][2],D<-1.1); p.over((1,1,1),D<-2.3)
def wizard(p):
    """Home, and the wizard in it: thrown back by what comes up the hole, the hat gone"""
    x,y=404,FL-4; s=1.12; t=Thing(x-60,y-90,150,92); X,Y=(t.X-x)/s,(t.Y-y)/s; L=[(CX,40,34,(1.25,.95,.65),1.7,90),(380,-30,60,(1,.8,.6),.7,120)]
    lean=-.16; X=X-lean*Y
    rb=P['stone'][1]*1.15; hem=inpoly(X,Y,[(-17,0),(-13,-22),(-10,-37),(9,-37),(12,-22),(18,0)]); fold=np.sin(X*.75+Y*.08)
    t.put(hem,rb,nrm(X/16+fold*.35,Y*0-.1,np.full(X.shape,.6)),1); t.put(hem&(Y>-3.2),P['spark'][1],nrm(X/16,-.2,np.full(X.shape,.7)),2); t.put(hem&(abs(Y+20)<1.6),P['wood'][1],nrm(X/16,0,.7),2)
    for q in(-1,1): t.put((np.hypot((X-q*8-2)/6.5,(Y+1)/3.2)<1)&(Y<=.2),P['wood'][1],nrm(X*.05,-.4,np.full(X.shape,.7)),3)
    def arm(a,b,c):
        for (p0,p1,w0,w1) in((a,b,4.2,4.4),(b,c,4.4,6)):
            d,u=seg(X,Y,p0,p1); m=d<w0+(w1-w0)*u; t.put(m,rb*1.05,nrm((X-p0[0]-(p1[0]-p0[0])*u)/6,(Y-p0[1]-(p1[1]-p0[1])*u)/6,np.full(X.shape,.6)),4)
        a_=math.atan2(c[1]-b[1],c[0]-b[0]); hx,hy=c[0]+4*math.cos(a_),c[1]+4*math.sin(a_); m=np.hypot(X-hx,Y-hy)<3.3
        for k in(-.75,-.25,.25,.75):
            d,_=seg(X,Y,(hx,hy),(hx+7.5*math.cos(a_+k),hy+7.5*math.sin(a_+k))); m|=d<1.15
        t.put(m,P['skin'][2],nrm((X-hx)/5,(Y-hy)/5,np.full(X.shape,.7)),5)
    arm((8,-33),(18,-40),(24,-52)); arm((-8,-33),(-19,-37),(-25,-48))
    hd=np.hypot(X/9.6,(Y+46)/9.6)<1; t.put(hd,P['skin'][2]*.97,nrm(X/10,(Y+46)/10,np.full(X.shape,.6)),6)
    be=inpoly(X,Y,[(-9.5,-45),(-7,-41),(7,-41),(9.5,-45),(9,-33),(5,-24),(-1,-13),(-4,-22),(-9,-32)]); t.put(be,P['bone'][1]*np.where(np.sin(X*1.7+Y*.3)>.5,.8,1)[...,None],nrm(X/12,.05,np.full(X.shape,.7)),7)
    # hair on end, the bald top, the mouth and the eyes wide
    for k in range(7):
        q=-1 if k<4 else 1; a_=[-2.9,-2.6,-2.35,-3.15,-.25,-.55,-.8][k]; b0=(9*math.cos(a_),-46+9*math.sin(a_)); d,u=seg(X,Y,b0,(b0[0]+9*math.cos(a_),b0[1]+9*math.sin(a_))); t.put(d<1.7*(1-u*.8),P['bone'][2],None,7)
    t.put(np.hypot((X-1)/2.6,(Y+36.5)/3)<1,OUT,None,8,1); t.put(np.hypot((X-2.6)/3.1,(Y+42)/2.3)<1,P['skin'][1],nrm(X/8,(Y+42)/5,np.full(X.shape,.8)),9)
    for q in(-3.6,5): 
        e=np.hypot((X-q)/3.6,(Y+48.5)/4)<1; t.put(e,P['bone'][2],None,10,1); t.put(np.hypot(X-q-1.2,Y+47)<1.2,OUT,None,10,1)
        t.put((abs(Y+55.5+.12*abs(X-q))<1)&(abs(X-q)<3.6),P['bone'][0],None,11)
    put(p,t,L,(.4,.32,.36),steps=6)
    # the Favourite, polished and smug, by the shelves
    im=np.asarray(load('/home/user/spellmerge/art/story/favourite@2x.svg')).astype(float)/255; t=Thing(516,18,32,68); i=np.clip(((t.Y-20)*1.45).astype(int),0,im.shape[0]-1); j=np.clip(((t.X-532)*1.45+im.shape[1]/2).astype(int),0,im.shape[1]-1); m=im[i,j,3]>.5; t.put(m,im[i,j,:3],None,1,.9); put(p,t,[(CX,40,40,(1,1,1),1,90)],(.6,.6,.6))
def flyhat(p):
    # the hat, off
    hx,hy,ha=447,22,.5; t=Thing(hx-44,hy-44,88,88); c,q=math.cos(ha),math.sin(ha); u=(t.X-hx)*c+(t.Y-hy)*q; v=-(t.X-hx)*q+(t.Y-hy)*c
    u=u/1.2;v=v/1.2;cone=inpoly(u,v,[(-11,4),(-7,-12),(-3,-21),(4,-29),(12,-26),(7,-21),(7,-12),(11,4)]); t.put(cone,P['blight'][1],nrm(u/10,v*0-.2,np.full(u.shape,.6)),1); t.put(cone&(v>-1)&(v<3),P['spark'][1],nrm(u/10,0,.6),2); t.put(np.hypot(u/21,(v-5)/3.8)<1,P['blight'][1],nrm(u/40,(v-5)/5,np.full(u.shape,.7)),3); put(p,t,[(CX,50,30,(1.2,.9,.6),1.8,70)],(.45,.38,.35))
if __name__=='__main__': scene().save('C_%d.png'%R)

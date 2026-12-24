from lib import *
W,H=1280,720; RY,EY=252,596; RL,RR=236,1010
WARM=ramp('2a1010','5a2414','a04a1c','e08a2c','ffc860','fff0b0','ffffff')
def sky(flash,seed=5):
    """flash: list of (x,y,radius,power): lightning inside the cloud"""
    X,Y=grid(W,H); rng=np.random.default_rng(seed); cs=[]
    v=.05+.30*np.clip(Y/330,0,1)+(fbm(X/150,Y/46,5,3)-.5)*.5; wx=(fbm(X/60,Y/40,4,51)-.5)*150; wy=(fbm(X/60,Y/40,4,52)-.5)*110
    for x,y,r,p in flash: v+=p*.95*np.exp(-(np.hypot(X-x+wx,(Y-y+wy)*1.3)/(r*1.35))**2)
    img=CLOUD[clean(np.digitize(v,[.12,.26,.44,.68,.9,1.1]))]
    g=lambda x,y: sum(p*(1.0*np.exp(-(np.hypot(x-a,(y-b)*1.15)/r)**2)+.25*np.exp(-(np.hypot(x-a,y-b)/(r*2.4))**2)) for a,b,r,p in flash)
    # heaped banks of cloud, the nearer the darker and the bigger
    for bank,(base,hh,n,rr) in enumerate(((210,150,150,(16,44)),(262,120,120,(20,52)))):
        cs=[]
        for i in range(n):
            x=rng.uniform(-40,1320); top=base-hh*(.25+.75*vnoise(np.array(x/170.),np.array(bank*7.3),11)); y=rng.uniform(top,base+60); r=rng.uniform(*rr)*(.7+.5*(y-top)/(base+60-top)); cs.append((x,y,-r*.3+bank*6+(y-top)*.2,r,.78))
        fl=max(flash,key=lambda f:f[3])
        rgb,k,_=puffs(W,H,cs,(fl[0],fl[1]-60,120),seed+bank,amb=.05-.03*bank,kd=.36,rough=4.5,glow=lambda x,y,bank=bank:g(x,y)*(.85-.35*bank)); over(img,rgb,k)
    # rags of cloud torn off by the wind
    n=fbm(X/210+3,Y/20,4,17); q=(n>.63)&(Y<210)&(Y>14); img[q]=img[q]*.55+CLOUD[2]*.35
    return img
def far(img,X,Y,rng):
    """the drop: gardens and a village a long way down"""
    q=np.zeros((H,W),bool); q[:]=Y>300
    v=.10+.10*fbm(X/90,Y/22,4,40)+.1*np.clip((Y-300)/400,0,1); c=ramp('07070f','0a0b18','0e1226','131a33','1a2542','22304f','2c3d5c')[np.digitize(v,[.12,.15,.18,.21,.25,.3])]; img[q]=c[q]
    for i in range(900):
        cx,cy=((90,520,),(1230,560),(60,430),(1190,690),(640,698),(300,690),(960,700))[rng.integers(7)]; x,y=int(rng.normal(cx,95)),int(rng.normal(cy,26))
        if 0<=x<W-1 and 330<y<H-1: img[y,x]=WARM[rng.integers(2,6)]; 
        if 0<=x<W-1 and 330<y<H-1 and rng.random()<.18: img[y:y+2,x:x+2]=WARM[4]
    return img
def slates(img,poly,uf,vf,wid,base,shade,gloss,refl,light,seed):
    X,Y=grid(W,H); im=Image.new('L',(W,H)); ImageDraw.Draw(im).polygon(poly,fill=1); k=np.asarray(im)>0
    V=vf(X,Y); row=np.floor(V); fv=V-row; U=uf(X,Y)/wid+.5*(row%2)+.08*(hash2(row,row*0,seed)-.5); col=np.floor(U); fu=U-col
    # the lower edge of each slate is worn: rounded, chipped, never two alike
    a=hash2(row,col,seed+1); b=hash2(row,col,seed+2); c=hash2(row,col,seed+3)
    edge=.80+.10*(a-.5)-.16*np.abs(fu-.5)**2.2*4+.05*(vnoise(X/3.,Y/3.,seed)-.5); under=fv>edge
    r2=row+under; # below the edge the next row shows
    U2=uf(X,Y)/wid+.5*(r2%2)+.08*(hash2(r2,r2*0,seed)-.5); c2=np.floor(U2); f2=U2-c2; A=np.where(under,hash2(r2,c2,seed+1),a); B=np.where(under,hash2(r2,c2,seed+2),b); C=np.where(under,hash2(r2,c2,seed+3),c); FU=np.where(under,f2,fu)
    v=base+shade(X,Y)+.13*(A-.5)+.05*(vnoise(X/7,Y/4,seed+5)-.5)
    tilt=(B-.5); wet=np.clip(refl(X+tilt*70,Y)*(gloss*(.12+1.55*C*C)),0,1.4); v=v+wet
    lip=(~under)&(fv>edge-.13); v=np.where(lip,v+.07+.55*light(X,Y)*(.3+B),v)
    v=np.where(under&(fv<edge+.17),v-.24,v); v=np.where((FU<.035)|(FU>.965),v-.14,v)
    gone=(hash2(r2,c2,seed+9)>1.1); v=np.where(gone,.03+.05*(np.sin(Y*1.2)>0),v)
    v=v+.42*light(X,Y)*(.55+.7*A)
    idx=clean(np.digitize(v,[.10,.22,.36,.54,.78,1.05])); out=SLATE[idx]; m=(fbm(X/26,Y/12,3,seed+7)>.70)&(fv>edge-.3)&(idx<4); out[m]=ramp('0b1a14','11241d','1a3324','2b4a2c','4a6c38','8fa860','e0f0a0')[idx][m]
    img[k]=out[k]; return k
def roof(flash,light=None,warm=True,seed=5,parapet=True):
    """light(X,Y): how much of the strike's light falls there. Returns the picture and where you can stand"""
    light=light or (lambda X,Y:0*X); X,Y=grid(W,H); rng=np.random.default_rng(3); S=sky(flash,seed); img=S.copy(); far(img,X,Y,rng); lum=S@np.array([.3,.55,.15])/255
    # what the wet slates mirror: the sky above the ridge, smeared downward
    smear=lum[:RY+1].copy(); mir=np.zeros((H,W))
    col=np.stack([blur(smear,9)[int(max(0,RY-1-(y-RY)*.62))] for y in range(RY,H)]); mir[RY:]=col; mir=np.clip((mir-.20)*1.9,0,1.3)*np.clip(1.15-(Y-RY)/520,.25,1)
    refl=lambda x,y: mir[np.clip(y,0,H-1).astype(int),np.clip(x,0,W-1).astype(int)]
    hw=lambda Y:np.interp(Y,[RY,EY],[(RR-RL)/2,600]); mid=lambda Y:np.interp(Y,[RY,EY],[(RL+RR)/2,640])
    persp=lambda Y:np.interp(Y,[RY,EY],[1.0,1.55])
    VF=lambda X,Y:np.log1p(np.maximum(Y-RY,0)*(.55/(EY-RY)))/math.log(1.55)*17.
    # the two hips fall away left and right
    slates(img,[(RL,RY),(-60,410),(-60,760),(40,EY)],lambda X,Y:(X*.9+Y*.55),lambda X,Y:(Y+X*.62)/17.,30,.10,lambda X,Y:-.05+0*X,.25,refl,lambda X,Y:light(X,Y)*.25,71)
    slates(img,[(RR,RY),(1340,400),(1340,760),(1240,EY)],lambda X,Y:(X*.9-Y*.55),lambda X,Y:(Y-X*.55)/17.+60,30,.12,lambda X,Y:-.02+0*X,.35,refl,lambda X,Y:light(X,Y)*.4,73)
    face=slates(img,[(RL,RY),(RR,RY),(1240,EY),(40,EY)],lambda X,Y:(X-mid(Y))/persp(Y),VF,25,.25,lambda X,Y:.10*np.exp(-(Y-RY)/60)-.05*np.clip((Y-RY)/380,0,1),.85,refl,light,75)
    # things that stand on it, lit as solid bodies
    s=Sculpt(W,H); fl=max(flash,key=lambda f:f[3])
    for P in ([(RL,RY),(40,EY)],[(RR,RY),(1240,EY)]):   # hip tiles
        a,b=np.array(P,float)
        for t in np.linspace(0,1,24)[:-1]: p=a+(b-a)*t; q=a+(b-a)*(t+.050); s.tube([(p[0],p[1],6+4*t),(q[0],q[1],7.6+4.5*t)],0,SLATE,.8)
    for x in np.arange(RL-4,RR,30): s.tube([(x,RY,8),(x+31,RY,9.5)],2,SLATE,.8)
    for x in (RL,RR,): s.ball(x,RY-6,4,13,STONE); s.tube([(x,RY-14,5),(x,RY-44,1)],6,IRON,1.)
    # tower on the right, standing through the roof
    tx=1088; s.poly([(tx-74,60),(tx+74,60),(tx+80,442),(tx-80,442)],-20,STONE,74,1.,lambda X,Y,d:-2.6*(((Y+4*np.sin((X-tx)/80.))%21<1.6)|(((X-tx)/ (26+0*X)+.5*(np.floor(Y/21)%2))%1<.06))+1.6*hash2(np.floor(Y/21),np.floor((X-tx)/26+.5*(np.floor(Y/21)%2)),4))
    for y,r in ((62,9),(76,6),(438,9)): s.tube([(tx-80,y,r),(tx,y+7,r),(tx+80,y,r)],48,STONE,1.)
    s.poly([(tx,-150),(tx+100,62),(tx+52,76),(tx,80),(tx-52,76),(tx-100,62)],10,SLATE,90,.8,lambda X,Y,d:-3*((Y+6*np.abs((X-tx)/90.)**2*-1)%13<2)+1.6*hash2(np.floor(Y/13),np.floor((X-tx)/(6+np.maximum(Y+150,1)/16)),6))
    for x,y,w,h in ((356,176,66,150),(824,196,52,126)):   # chimneys
        br=lambda X,Y,d:-1.8*((Y%9<1.3)|(((X/17+.5*(np.floor(Y/9)%2))%1)<.08))+1.4*hash2(np.floor(Y/9),np.floor(X/17+.5*(np.floor(Y/9)%2)),8)
        s.poly([(x,y),(x+w,y),(x+w,y+h),(x,y+h)],0,BRICK,12,1.,br); s.poly([(x-7,y-10),(x+w+7,y-10),(x+w+7,y+5),(x-7,y+5)],22,STONE,6,1.)
        s.poly([(x-3,y+h-7),(x+w+5,y+h-9),(x+w+9,y+h+5),(x-9,y+h+5)],16,IRON,6,1.)
        for i in range(2): c=x+w*(.27+.46*i); s.tube([(c,y-10,8),(c,y-32-6*i,7)],10,BRICK,1.); s.tube([(c-6,y-34-6*i,3),(c+6,y-34-6*i,3)],16,BRICK,1.)
    if parapet:
        for x in np.arange(14,1270,58): s.poly([(x,EY-6),(x+38,EY-6),(x+38,EY+28),(x,EY+28)],14,STONE,7,1.,lambda X,Y,d:1.5*fbm(X/8,Y/8,3,5))
        s.poly([(0,EY+10),(1280,EY+10),(1280,EY+32),(0,EY+32)],6,STONE,6,1.); s.poly([(0,EY+30),(1280,EY+30),(1280,EY+62),(0,EY+62)],-8,STONE,10,.6,lambda X,Y,d:-2*((Y%16<1.5)|(((X/34+.5*(np.floor(Y/16)%2))%1)<.05)))
    LX=light(s.X,s.Y)
    rgb,k=s.light(('p',fl[0],fl[1]-40,330),rimk=.78,amb=.05,kd=.62,ks=.4,shadow=40,rimc='4a55a8',inner=lambda s,n:.5*LX*np.maximum(.4+n[...,1]*.6,0)); 
    sh=np.zeros((H,W),bool)
    for x0,x1,y in ((356,422,330),(824,876,326),(tx-80,tx+80,442)):   # hard shadows down the slope
        d=1 if (x0+x1)/2>fl[0] else -1; q=(Y>y-24)&(Y<y+120)&(X>x0+d*(Y-y)*.7)&(X<x1+d*(Y-y)*.7)&face; sh|=q
    img[sh]=img[sh]*.50
    for x0,x1,y in ((356,422,331),(824,876,327),(tx-84,tx+84,450)): q=(np.abs(X-(x0+x1)/2)<(x1-x0)/2+12)&(np.abs(Y-y)<7); img[q]=img[q]*.35
    over(img,rgb,k)
    # windows: the wizard is in
    if warm:
        for x,y,w,h in ((tx-14,150,26,50),(tx-30,300,18,34)):
            a=np.arange(0,1); q=(np.abs(X-x-w/2)<w/2)&(Y>y)&(Y<y+h)|(np.hypot(X-x-w/2,Y-y)<w/2)
            o=(np.abs(X-x-w/2)<w/2+3)&(Y>y)&(Y<y+h+3)|(np.hypot(X-x-w/2,Y-y)<w/2+3); img[o]=OUT; img[q]=WARM[4]; img[q&(Y>y+h*.55)]=WARM[3]; img[q&((np.abs(X-x-w/2)<1)|(np.abs(Y-y-h*.4)<1))]=OUT
        P=[(884,392),(966,392),(988,440),(894,440)]; im=Image.new('L',(W,H)); D=ImageDraw.Draw(im); D.polygon([(876,386),(971,386),(998,449),(888,449)],fill=1); D.polygon(P,fill=2); z=np.asarray(im); img[z==1]=IRON[1]; img[(z==1)&(Y<389)]=IRON[4]; q=z==2
        img[q]=WARM[3]; img[q&(np.hypot(X-940,(Y-430)*1.3)<40)]=WARM[4]; img[q&(np.hypot(X-936,(Y-434)*1.3)<20)]=WARM[5]
        im=Image.new('L',(W,H)); D=ImageDraw.Draw(im); D.polygon([(922,440),(936,412),(950,402),(947,418),(962,440)],fill=1); D.ellipse([908,433,980,446],fill=1); img[q&(np.asarray(im)>0)]=WARM[1]
        for a in (911,939): img[q&(np.abs(X-a-(Y-392)*.27)<1.4)]=IRON[1]
        img[q&(np.abs(Y-414)<1.4)]=IRON[1]
    return img,face
def rain(img,n=330,lit=.5,seed=4):
    rng=np.random.default_rng(seed); o=img.copy()
    for i in range(n):
        x,y=rng.uniform(0,W+60),rng.uniform(-20,H); l=int(rng.uniform(9,30)); a=rng.uniform(.10,.30)+.25*lit*rng.random()
        for j in range(l):
            u,v=int(x-j*.28),int(y+j)
            if 0<=u<W and 0<=v<H: o[v,u]=o[v,u]*(1-a)+hexc('b9cfe0')*a
    return o
def splashes(img,face,n=70,seed=6):
    rng=np.random.default_rng(seed); X=0
    for i in range(n):
        x,y=int(rng.uniform(60,1220)),int(rng.uniform(RY+30,EY-14)); r=int(rng.integers(2,6))
        if not face[y,x]: continue
        for t in np.linspace(0,math.tau,20):
            if rng.random()<.6: u,v=int(x+r*math.cos(t)),int(y+r*.45*math.sin(t)); img[v,u]=img[v,u]*.5+hexc('9fb8c8')*.5
        img[y-3:y-1,x]=hexc('c4d4dc')
    return img
if __name__=='__main__':
    im,f=roof([(600,100,120,1.0),(180,70,70,.5)]); q=draw_bolt(im.copy(),bolt((520,30),(716,330),np.random.default_rng(8),.2,w=5,branch=.5),.8,wide=16); X,Y=grid(W,H); z=(Y<236)&~((X>346)&(X<432)&(Y>128)); im[z]=q[z]; im=splashes(im,f); save(rain(im),'t_roof.png')

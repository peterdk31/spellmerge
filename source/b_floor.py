from kit import *
W,H=1600,960; c=Can(W,H); xx,yy=c.xx,c.yy
FOOT=372; SOUTH=840
# --- chequer of marble, each square wider than a player
T=104; ix,iy=np.floor((xx+30)/T),np.floor((yy-FOOT+40)/T); odd=np.mod(ix+iy,2)>0
r=np.mod(np.sin(ix*12.9+iy*78.2)*43758.5,1)
A=ramp('#14131f','#1a1929','#222034','#2d2a42'); B=ramp('#2f2c42','#3a3650','#464159','#565069')
vn=np.abs(noise(H,W,90,3,3)-.5)*7+ (noise(H,W,14,4)-.5)*.25
v=np.clip((1.7+r*.9-np.clip(1-vn*2.2,0,1)*-1.0).astype(int),0,3)
c.put(yy>=0,np.where(odd[...,None],B[v],A[v]))
fx,fy=np.mod(xx+30,T),np.mod(yy-FOOT+40,T); c.put((fx<2)|(fy<2),hx('#100e19')); c.c[((fy>=2)&(fy<3.2))|((fx>=2)&(fx<3.2)),:3]*=1.18
# --- the dust, lying since nobody knows when; and his way through it
cx=lambda x:602+np.sin(x/230.+.4)*46+np.sin(x/90.)*7
t=yy-cx(xx); edge=(noise(H,W,22,31,3)-.5)*26; way=np.abs(t)+edge
branch=np.hypot(np.maximum(0,np.abs(xx-(1060+ (yy-FOOT)*.12))-62),0)+edge; br=(branch<8)&(yy<640)
clean=nd.median_filter(((way<74)|br).astype('uint8'),21)>0
dn=noise(H,W,55,41,4); d2=noise(H,W,4,42)
DU=ramp('#37333f','#413c49','#4a4452','#554e5b')
dl=np.clip((dn*4.6-.4+(d2-.5)*.7).astype(int),0,3)
dust=~clean; thin=dust&(dn<.40); 
c.put(dust,c.c[...,:3]*.30+DU[dl]*.70); c.put(thin,c.c[...,:3]*.9+3)
# ridge of dust pushed up along both sides
sd=np.where(clean,-nd.distance_transform_edt(clean),nd.distance_transform_edt(~clean))
c.put((sd>0)&(sd<4),DU[3]*1.16); c.put((sd>=4)&(sd<8)&(yy>cx(xx)),DU[0]*.9); c.put((sd<=0)&(sd>-4)&(yy<cx(xx)+20),hx('#13111c'))
# streaks the hem left
st=(np.mod(t+np.sin(xx/140.)*6,17)<1.6)&(noise(H,W,70,51,2)>.52)&(np.abs(t)<62); c.c[st,:3]=c.c[st,:3]*.7+DU[1]*.3
# slipper prints, in the dust beside the way: he turned round once for something, and gave it up
def print_(x,y,a,flip):
    w=Win(c,x-70,y-70,x+70,y+70); X,Y=w.xx-x,w.yy-y; u=X*np.cos(a)+Y*np.sin(a); q=(-X*np.sin(a)+Y*np.cos(a))*flip
    s=smin([np.hypot((u-10)/1.75,(q+2))-13,np.hypot((u+30)/1.2,q)-10,capsule(u,q,18,-2,44,8,9,2.5)],3)
    o=Win(b,x-70,y-70,x+70,y+70) if 0 else None
    w.c[(s<0),:3]*=.62; w.c[(s<0)&(np.mod(u,9)<1.5),:3]*=1.25; w.c[(s>=0)&(s<2.5)&(w.yy>y),:3]*=1.28
for x,y,a,f in((250,770,-.25,1),(330,716,-.3,-1),(1210,770,-2.9,1),(1290,730,-2.75,-1),(1370,775,-2.95,1)): print_(x,y,a,f)
# --- what fell, lying flat
def key(x,y,a):
    w=Win(c,x-130,y-130,x+130,y+130); X,Y=w.xx-x,w.yy-y; u=X*np.cos(a)+Y*np.sin(a); q=-X*np.sin(a)+Y*np.cos(a)
    lobes=np.min([np.abs(np.hypot(u+82+dx,q+dy)-15)-5 for dx,dy in((0,-16),(0,16),(22,0))],axis=0)
    s=np.min([lobes,capsule(u,q,-62,0,86,0,6.5,6.5),np.maximum(np.abs(u-62)-7,np.abs(q-18)-16),np.maximum(np.abs(u-82)-6,np.abs(q-22)-20),np.hypot(u+50,q)-11],axis=0)
    solid(w,s,BRASS*.86,R=5)
def specs(x,y,a):
    w=Win(c,x-130,y-110,x+130,y+110); X,Y=w.xx-x,w.yy-y; u=X*np.cos(a)+Y*np.sin(a); q=-X*np.sin(a)+Y*np.cos(a)
    for sx in(-1,1):
        g=np.hypot(u-sx*42,q)<31; w.c[g,:3]=w.c[g,:3]*.8+np.array(hx('#7fa5b8'))*.18; w.put(g&(np.abs(u-sx*42+q*.8+12)<4),hx('#8fa3b6'))
    ck=(np.abs(u+42-np.abs(np.mod(q+40,18)-9)*.8)<1)&(np.hypot(u+42,q)<30); w.put(ck,hx('#c9d6e0'))
    s=np.min([np.abs(np.hypot(u-42,q)-33)-3,np.abs(np.hypot(u+42,q)-33)-3,capsule(u,q,-10,-6,10,-6,3,3),capsule(u,q,74,-4,104,-62,3,3),capsule(u,q,-74,-4,-88,-70,3,3)],axis=0); solid(w,s,SILV*.85,R=3,shadow=(3,5))
def watch(x,y):
    w=Win(c,x-70,y-90,x+190,y+80); X,Y=w.xx-x,w.yy-y; rr=np.hypot(X,Y)
    for i in range(17):
        px,py=58+i*7-26*(i>9)*(i-9)/8,-40+22*np.sin(i/2.4); solid(w,np.abs(circ(w.xx,w.yy,x+px-20,y+py-6,5.5 if i%2 else 3.6,3.6))-1.3,BRASS*.8,R=2,shadow=(2,3),out=False)
    solid(w,np.minimum(rr-46,np.hypot(X-34,Y+38)-9),BRASS*.86,R=9); w.put(rr<35,PAPER[2]*.92); w.put((rr<35)&(rr>33),INK)
    a=np.arctan2(Y,X); w.put((rr<31)&(rr>25)&(np.abs(np.mod(a/(np.pi/6)+.5,1)-.5)<.09),INK)
    for ang,L in((-1.1,24),(.35,15)): w.put(capsule(X,Y,0,0,np.cos(ang)*L,np.sin(ang)*L,1.6,.8)<0,INK)
    w.put((np.abs(X-Y*.4+7+np.abs(np.mod(Y,12)-6)*.7)<.8)&(rr<34),hx('#f6ecd0'))
def letter(x,y,a,open_=False):
    w=Win(c,x-70,y-60,x+70,y+60); s,u,q=rect(w,x,y,96,62,a,2); solid(w,s,PAPER*.72,R=2,shadow=(3,4),extra=-.12)
    f=np.abs(q+31-(48-np.abs(u))*.72)<1.2; w.put(f&(s<-1)&(q<6),PAPER[0]); solid(w,np.hypot(u,q-2)-8+np.sin(np.arctan2(q-2,u)*7),RUST,R=4,shadow=(1,2),out=False)
def spoon(x,y,a):
    w=Win(c,x-120,y-120,x+120,y+120); X,Y=w.xx-x,w.yy-y; u=X*np.cos(a)+Y*np.sin(a); q=-X*np.sin(a)+Y*np.cos(a)
    solid(w,smin([(np.hypot((u+66)/1.5,q)-20),capsule(u,q,-30,0,90,0,4,6)],3),SILV*.8,R=5); b=np.hypot((u+66)/1.5,q)<14; w.c[b,:3]*=.72; w.put(b&(np.hypot((u+60)/1.5,q-6)<5),SILV[3])
def button(x,y,rm,R=15):
    w=Win(c,x-30,y-30,x+30,y+30); X,Y=w.xx-x,w.yy-y; solid(w,np.hypot(X,Y)-R,rm,R=4)
    for dx in(-4,4):
        for dy in(-4,4): w.put(np.hypot(X-dx,Y-dy)<2,INK)
def sock(x,y):
    w=Win(c,x-90,y-70,x+90,y+80); s=smin([capsule(w.xx,w.yy,x-54,y-26,x+4,y-12,20,18),capsule(w.xx,w.yy,x+4,y-10,x+34,y+30,19,15)],5)
    solid(w,s,ROBE*1.35,R=9); st=(s<-1)&(np.mod((w.xx*.95+w.yy*.35),26)<9); w.c[st,:3]=w.c[st,:3]*.45+np.array(hx('#a3742c'))*.5
    w.put(circ(w.xx,w.yy,x+34,y+34,8,6)<0,INK)
key(470,770,.22); specs(860,476,.16); watch(1130,785); letter(300,470,-.3); letter(360,506,.22); letter(720,790,.5); spoon(1390,560,2.2)
button(600,470,RUST*.8); button(930,760,SILV*.7,12); button(214,560,BRASS*.7,13); sock(770,712) if 0 else sock(620,800)
# --- the corridor behind the arches
K=Can(W,H); k=yy<FOOT; WL=ramp('#0d0b16','#16122299'[:7],'#211a2e','#302338')
g=np.exp(-((xx-960)/250.)**2-((yy-190)/190.)**2)
WARM=ramp('#0c0a14','#1a1222','#33202c','#5b3530','#8a5434','#b87a3e')
gg=g*5.6+(noise(H,W,40,61,2)-.5)*.9; pan=(np.mod(xx,120)<3)|(np.abs(yy-300)<2)
K.put(k,WARM[np.clip(gg.astype(int),0,5)]); K.dark(k&pan,.7); K.put((yy>=338)&k,WARM[np.clip((gg*.8).astype(int),0,5)]*.8)
# him: up to the chest, for the arch cuts him there
def him(K,x):
    w=Win(K,x-190,0,x+220,FOOT); X,Y=w.xx-x,w.yy
    fy=358
    for sx,ty in((-66,fy-2),(46,fy-9)):   # slippers with curled toes
        s=smin([np.hypot((X-sx)/2.1,(Y-ty+8))-13,capsule(X,Y,sx-24,ty-6,sx-46,ty-14,7,5),capsule(X,Y,sx-46,ty-14,sx-40,ty-30,5,3.5)],4); solid(w,s,RUST,R=8,shadow=None); solid(w,np.hypot(X-sx+39,Y-ty+33)-5,BRASS,R=4,shadow=None)
    pts=[(x-52,-20),(x+58,-20),(x+84,120),(x+128,300),(x+142,344),(x+110,352),(x+70,338),(x+30,352),(x-14,340),(x-52,351),(x-86,338),(x-74,200),(x-60,80)]
    s=poly(w.xx,w.yy,pts); m=s<0
    fold=np.sin((X+ (Y-60)*-.10)/ (7+Y/26.))*.5+np.sin((X-(Y*.22))/31.)*.45-(X+20)/190.
    w.put((s>=0)&(s<2),INK); w.put(m,tone(fold*.62+.36+(-s<5)*(X<0)*.5,ROBE,(.0,.33,.66,.98)))
    rim=m&(X<-10)&(nd.gaussian_filter(s,2)>-9); w.put(rim,hx('#a8683c')); w.put(m&(X<-10)&(s>-4),hx('#e6a552'))
    hem=m&(s>-13)&(Y>300); w.c[hem,:3]=w.c[hem,:3]*.5+np.array(hx('#6b6070'))*.42
    # beard, down to his belt
    b=poly(w.xx,w.yy,[(x-62,-10),(x+4,-10),(x-6,90),(x-26,172),(x-46,206),(x-52,160),(x-66,80)]); bs=np.sin((X+Y*.18)/4.2)*.35+.55-(X+30)/90.
    w.put((b>=0)&(b<2),INK); w.put(b<0,tone(bs,ramp('#6d6478','#a398a4','#d9c9b8','#f6e6c4'),(.2,.5,.85)))
    # arm and sleeve, the candle out before him
    sl=poly(w.xx,w.yy,[(x+22,60),(x-30,96),(x-104,142),(x-112,164),(x-92,232),(x-66,236),(x-30,190),(x+34,150)]); ff=np.sin((X*.5+Y)/9.)*.4+.4-(Y-130)/260.
    w.put((sl>=0)&(sl<2),INK); w.put(sl<0,tone(ff+(sl>-5)*(X<-60)*.6,ROBE*1.12,(.05,.36,.7,1.0))); w.put((sl<0)&(sl>-4)&(X<-86),hx('#e6a552'))
    hnd=smin([np.hypot(X+124,Y-156)-11]+[capsule(X,Y,-122,150+i*6,-141,152+i*6,3.6,3) for i in range(4)],2); solid(w,hnd,ramp('#5a3530','#9a6248','#d99a74','#f5cfa8','#ffe9c8'),R=6,shadow=None)
    solid(w,np.minimum(circ(w.xx,w.yy,x-146,146,31,7),np.abs(np.hypot(X+112,Y-152)-8)-2.4),BRASS,R=5,shadow=None)
    candle(w,x-146,143,36,7,W_IV,True,3)
him(K,1085)
# --- the wall with its arches
WX=Can(W,H)
PAPA=ramp('#1b1a2c','#232138','#2c2944','#373354')
base=noise(H,W,50,71,3)
wl=yy<FOOT-54
dm=np.abs(np.mod(xx,54)-27)/27+np.abs(np.mod(yy,76)-38)/38; motif=(np.abs(dm-.62)<.07)|(dm<.2)
WX.put(yy<FOOT,PAPA[np.clip((1+base*1.7-.3).astype(int),0,3)]); WX.put(wl&motif,PAPA[3]*1.08)
# older papers under it, where it peels
o1=noise(H,W,120,72,3)+(noise(H,W,16,73)-.5)*.12
G1=ramp('#26352f','#30443a'); G2=ramp('#4a1f28','#5a2830')
p1=(o1>.60)&wl; p2=(o1>.655)&wl; p3=(o1>.70)&wl
WX.put(p1,G1[(np.mod(xx,22)<11).astype(int)]); WX.put(p2,G2[(np.mod(xx+yy,26)<13).astype(int)]); WX.put(p3,np.where((np.mod(yy,12)<2)[...,None],hx('#1a1218'),hx('#3a2a2c')))
for p,col in((p1,'#5d5880'),(p2,'#56705f'),(p3,'#8a4a4c')):
    e=nd.binary_dilation(p)&~p&wl; WX.put(e,hx(col)); WX.dark(p&nd.shift(~p,(5,3),order=0,cval=0),.6)
# skirting as high as a player
sk=(yy>=FOOT-54)&(yy<FOOT); pr=(yy-FOOT+54); prof=np.select([pr<4,pr<9,pr<13,pr<40,pr<44],[3,2,0,2,3],1); WX.put(sk,(WD*.62)[prof]); grain=noise(H,W,3,81)[::1]; WX.dark(sk&(nd.gaussian_filter1d(noise(H,W,3,82),9,axis=1)>.56),.86)
AR=[(330,104),(1060,150),(1480,104)]; 
hol=np.zeros((H,W),bool)
for ax,aw in AR:
    s=np.minimum(np.maximum(np.abs(xx-ax)-aw,110-yy),np.hypot(xx-ax,(yy-110)*1.0)-aw); s=np.where(yy>110,np.abs(xx-ax)-aw,s)
    s=np.where(yy>=FOOT,99,s); hol|=s<0
    fr=(s>=0)&(s<22)&(yy<FOOT); f=lab(bevel(np.maximum(-s,s-22),9),None,None,1); WX.put(fr,tone(f,STN:=ramp('#1c1a2a','#2e2b40','#454159','#645f78','#8d889c'),(.1,.4,.75,.92)))
    jo=fr&(yy>110)&(np.mod(yy,38)<2); WX.put(jo,hx('#14121f')); WX.put((np.abs(s)<1.2)&(yy<FOOT),INK)
WX.c[hol]=0
def portrait(x,y,w_,h_,seed,look):
    w=Win(WX,x-w_,y-h_,x+w_,y+h_); f=np.maximum(np.abs(w.xx-x)-w_/2,np.abs(w.yy-y)-h_/2)
    solid(w,np.maximum(f,-(f+18)),BRASS*.8,R=8,shadow=(5,8)); ins=f<-18; w.put(ins,hx('#1d1a2e')); w.put(ins&(noise(w.h,w.w,18,seed,2)>.52),hx('#241f38'))
    X,Y=w.xx-x,w.yy-y
    for rm,p in((ROBE[2],[(-12,-h_*.34),(20,-h_*.46),(32,-h_*.36),(18,-h_*.36),(24,-32),(-46,-32)]),(ROBE[2],[(-46,2),(12,2),(34,h_),(-66,h_)]),(ROBE[1],[(-64,-34),(40,-34),(36,-26),(-60,-26)]),):
        w.put(ins&(poly(w.xx,w.yy,[(x+a,y+b) for a,b in p])<0),rm)
    w.put(ins&(circ(w.xx,w.yy,x-13,y-14,17,17)<0)&(Y>-27),hx('#a07a68')); w.put(ins&(poly(w.xx,w.yy,[(x-31,y-8),(x+4,y-8),(x-2,y+48),(x-13,y+72),(x-25,y+46)])<0),hx('#b9b2c0')); 
    for sx in(-20,-6): w.put(ins&(np.abs(Y+15)<1)&(np.abs(X-sx)<4),INK)
    # the staff he held, painted over in a hurry; it looks out all the same
    q=np.random.default_rng(seed); sx=w_*.27
    for i in range(9):
        yy0=-h_*.36+i*h_*.095; o=capsule(X,Y,sx-15+q.uniform(-4,4),yy0,sx+15+q.uniform(-4,4),yy0+q.uniform(-7,7),7,7)
        w.put(ins&(o<0),hx('#0f0d18')); w.put(ins&(np.abs(o+3)<.8),hx('#2a263a'))
    for e in(-7,7):
        w.put(ins&(circ(w.xx,w.yy,x+sx+e,y-h_*.2,5,4)<0),hx('#f2c230')); w.put(ins&(np.hypot(X-sx-e-look,Y+h_*.2)<1.8),INK)
portrait(560,206,150,214,3,1.5); portrait(748,206,150,214,8,-1); portrait(1310,200,120,196,5,-1.5)
c.paste(K,0,0); 
sh=nd.shift(WX.c[...,3]>0,(0,9),order=0)&(WX.c[...,3]==0)&(yy<FOOT); c.dark(sh,.55)
c.paste(WX,0,0)
fl=(yy>=FOOT)&(yy<FOOT+9)&(WX.c[np.minimum(yy.astype(int)*0+FOOT-2,H-1),xx.astype(int),3]>0); c.dark(fl,.5)
# --- his light lies through the arch on the floor
for k,(w0,ln,mul,ad) in enumerate(((118,212,(1.16,1.04,.92),(8,3,0)),(100,186,(1.10,1.03,.95),(8,4,0)),(78,150,(1.10,1.05,.95),(9,5,1)))):
    L=(((xx-(960-(yy-FOOT)*.42))/(w0+(yy-FOOT)*.5))**2+((yy-FOOT)/ln)**2+(noise(H,W,9,90+k)-.5)*.03<1)&(yy>=FOOT)
    c.c[L,:3]=c.c[L,:3]*np.array(mul)+np.array(ad)
# --- south lip
c.c[yy>=SOUTH]=0; lip=(yy>=SOUTH)&(yy<SOUTH+40); pr=yy-SOUTH; c.put(lip,ramp('#1c1a2a','#2e2b40','#454159','#645f78')[np.select([pr<3,pr<12,pr<15,pr<34],[3,1,0,1],0)])
q=np.random.default_rng(9)
for i in range(60):   # cobwebs and dust hanging off the edge
    x=q.uniform(0,W); L_=q.uniform(8,60); w=Win(c,x-5,SOUTH-3,x+6,SOUTH+80); w.put((np.abs(w.xx-x-np.sin(w.yy/9)*2)<1.1)&(w.yy<SOUTH+L_),DU[3])
c.save('b_floor.png')

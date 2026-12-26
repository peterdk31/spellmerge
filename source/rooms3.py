import sys
from kit import *
W,H=1600,960; FOOT=372; SOUTH=840
def uq(xx,yy,x,y,a): X,Y=xx-x,yy-y; return X*np.cos(a)+Y*np.sin(a),-X*np.sin(a)+Y*np.cos(a)
def lip(c,rm):
    c.c[c.yy>=SOUTH]=0; pr=c.yy-SOUTH; c.put((pr>=0)&(pr<40),rm[np.select([pr<3,pr<12,pr<15,pr<34],[3,1,0,1],0)])
def fork(c,x,y,a,rm=SILV*.85):
    w=Win(c,x-130,y-130,x+130,y+130); u,q=uq(w.xx,w.yy,x,y,a)
    s=np.min([capsule(u,q,-20,0,110,0,4.5,7)]+[capsule(u,q,-52,k,-104,k,3.4,2) for k in(-15,-5,5,15)]+[capsule(u,q,-52,-15,-52,15,4,4),capsule(u,q,-52,0,-20,0,10,4)],axis=0); solid(w,s,rm,R=5)
def plate(c,x,y,r,brk=False):
    w=Win(c,x-r-10,y-r-10,x+r+12,y+r+14); d=np.hypot(w.xx-x,w.yy-y); s=d-r
    if brk: a=np.arctan2(w.yy-y,w.xx-x); s=np.maximum(s,18+6*np.sin(d*.5)-np.abs(w.yy-y-(w.xx-x)*.5)*3+0*a) if 0 else np.maximum(s,(w.xx-x)*.8-(w.yy-y)*.5-r*.2+5*np.sin(w.yy*.5))
    solid(w,s,CHINA*.62,R=6); m=(s<-3); w.put(m&(np.abs(d-r*.62)<1.5),CHINA[0]*.7); w.put(m&(np.abs(d-r*.86)<2)&(np.mod(np.arctan2(w.yy-y,w.xx-x)*9,2)<1.2),ROBE[4]*.8)
def kitchen():
    c=Can(W,H); xx,yy=c.xx,c.yy
    T=72; row=np.floor((yy-FOOT)/T); X=xx+np.mod(row,2)*36; r=np.mod(np.sin(np.floor(X/T)*12.9+row*78.2)*43758.5,1)
    TC=ramp('#2a1b20','#352126','#40272a','#4b2f2f'); v=np.clip((r*2.2+noise(H,W,60,1,3)*2.4-.4).astype(int),0,3); c.put(yy>=0,TC[v]); f=(np.mod(X,T)<3)|(np.mod(yy-FOOT,T)<3); c.put(f,hx('#1a1118')); c.c[(np.mod(yy-FOOT,T)>=3)&(np.mod(yy-FOOT,T)<4.2),:3]*=1.2
    # flour, spilt once
    fl=smin([circ(xx,yy,1330,730,130,60),circ(xx,yy,1250,760,70,40),circ(xx,yy,1440,700,70,40)],10)+(noise(H,W,24,9,3)-.5)*40; c.put(fl<0,ramp('#4d4450','#5b515c','#6a5f68')[np.clip((noise(H,W,20,3,2)*3.6-.3).astype(int),0,2)])
    # wall of glazed tiles
    wl=yy<FOOT; t=38; r2=np.mod(np.sin(np.floor(xx/t)*7.1+np.floor(yy/t)*31.7)*4375.5,1); GL=ramp('#1d2433','#242e40','#2c384c','#374760'); c.put(wl,GL[np.clip((r2*2.4+noise(H,W,80,4,2)*2-.4).astype(int),0,3)]); c.put(wl&((np.mod(xx,t)<2)|(np.mod(yy,t)<2)),hx('#141826')); c.put(wl&(np.mod(yy,t)>=2)&(np.mod(yy,t)<3.4)&(r2>.4),hx('#4a5d78'))
    cu=np.hypot(np.mod(xx,t)-19,np.mod(yy,t)-17); c.put(wl&(r2>.80)&(np.abs(cu-7)<1.6),hx('#55698a')); c.put(wl&(r2>.80)&(np.abs(np.mod(xx,t)-26)<1.4)&(np.mod(yy,t)>17)&(np.mod(yy,t)<33),hx('#55698a'))
    c.put(wl&(yy>FOOT-26),ramp('#1c1a2a','#2e2b40','#454159')[np.select([yy>FOOT-4,yy>FOOT-22],[0,1],2)])
    # the hearth: a cave with a fire that never goes out
    hx0,hw=560,190; a=np.where(yy>150,np.abs(xx-hx0)-hw,np.hypot(xx-hx0,(yy-150)*1.25)-hw); wl2=wl
    fr=(a>=0)&(a<44)&wl; solid(c,np.where(wl,np.maximum(-a,a-44),99),ramp('#1c1a2a','#2e2b40','#454159','#645f78','#8d889c'),R=8,shadow=None); an=np.arctan2(yy-150,xx-hx0); c.put(fr&np.where(yy>150,np.mod(yy,44)<2.5,np.mod(an*5.2,1)<.035),hx('#14121f'))
    ins=(a<0)&wl; g=np.exp(-((xx-hx0)/150.)**2-((yy-350)/170.)**2); c.put(ins,ramp('#140d14','#241318','#3f1c1c','#6a2c20','#a04a26')[np.clip((g*4.6+(noise(H,W,26,8,2)-.5)).astype(int),0,4)])
    c.put(ins&((np.mod(yy,34)<2)|(np.mod(xx+np.floor(yy/34)*30,60)<2)),hx('#120b12'))
    for i,(x,h) in enumerate(((445,58),(480,82),(520,64),(600,74),(640,92),(675,60))): 
        w=Win(c,x-40,FOOT-140,x+40,FOOT); flame(w,x,FOOT-10,h/24)
    for x,y,x1,y1 in((430,364,560,346),(690,364,560,344),(470,368,660,362)): solid(c,np.maximum(capsule(xx,yy,x,y,x1,y1,13,11),yy-FOOT),WD,R=9,shadow=None)
    # the pot, boiling since before the shore was found; what is in it looks out
    c.put((np.abs(xx-hx0)<4)&(yy<130)&(np.mod(yy,14)<10)&(a<0),hx('#5c586e'))
    IR=ramp('#12111b','#1f1d2b','#322f42','#4c485e','#77728a')
    pot=np.maximum(circ(xx,yy,hx0,222,136,104),170-yy); solid(c,pot,IR,R=40,th=(.1,.42,.76,.95),shadow=None)
    c.put((circ(xx,yy,hx0,172,122,26)<0),hx('#0f0d14'))
    GR=ramp('#20301f','#38502a','#5b7a36','#8fae4c','#d3e08a')
    solid(c,np.maximum(smin([circ(xx,yy,hx0,170,118,24),circ(xx,yy,hx0-50,150,34,24),circ(xx,yy,hx0+44,146,40,28),circ(xx,yy,hx0,138,34,28)],8),yy-190),GR,R=12,shadow=None)
    for x,y,rr in((hx0-86,150,9),(hx0+94,152,11),(hx0-20,120,7)): solid(c,np.hypot(xx-x,yy-y)-rr,GR*1.1,R=7,shadow=None)
    for s in(-1,1):
        x=hx0+s*26; e=circ(xx,yy,x,150,17,14); c.put(e<2,INK); c.put(e<0,hx('#f4e2b0')); c.put((np.hypot((xx-x-4)/1.,(yy-153)/1.6)<4.5),INK); c.put((e<0)&(yy<143),GR[1])
    lid=smin([circ(xx,yy,hx0+18,98,128,22),capsule(xx,yy,hx0+20,78,hx0+20,62,9,12)],4); th_=lid; solid(c,lid,IR*1.1,R=16,shadow=(0,10))
    # what boiled over: down the pot, over the hearth, out across the tiles
    ds=[capsule(xx,yy,hx0+x,185,hx0+x,y,rr*.7,rr) for x,y,rr in((-70,300,10),(-52,268,7),(-22,330,9),(58,290,8),(80,250,7))]; solid(c,smin(ds,5),GR,R=7)
    n=(noise(H,W,30,6,3)-.5)*22; r0=smin([capsule(xx,yy,540,FOOT+4,500,450,46,38),capsule(xx,yy,500,450,600,540,36,44),capsule(xx,yy,600,540,760,560,42,58),capsule(xx,yy,760,560,850,640,38,22),capsule(xx,yy,600,540,540,640,26,16)],12)+n; r0=np.maximum(r0,FOOT-6-yy)
    wax(c,r0,GR*.52,R=6,H=4,shadow=(2,4),th=(0,.4,.88,.96)); wax(c,r0+14+n*.6,GR*.62,R=5,H=3,shadow=(1,2),th=(0,.42,.9,.97))
    # the sink, right of it, and the cliff of plates
    sx=1130; solid(c,np.where(wl,rect(c,sx,300,520,150)[0],99),ramp('#23273a','#363c52','#50586e','#747d92','#a5adbd'),R=10,shadow=(6,8)); c.put(rect(c,sx,240,470,22)[0]<0,hx('#141826'))
    fr2=rect(c,sx,316,470,84)[0]; c.put((np.abs(fr2+4)<2),hx('#23273a')); c.put((np.abs(fr2+7)<1),hx('#8b95aa')); st_=wl&(np.abs(xx-sx)<255)&(yy>262)&(yy<370); c.dark(st_&(nd.gaussian_filter1d(noise(H,W,9,44),30,axis=0)>.56),.86)
    for x,y in((960,262),(1010,262),(1090,262),(1300,262)): solid(c,np.minimum(capsule(xx,yy,x,250,x,y+24+(x%50)*.7,8,5),capsule(xx,yy,x-14,252,x+16,252,5,5)),GR*.8,R=5,shadow=(1,3))
    p=[(1120,262),(1132,290),(1122,318),(1140,340),(1134,366)]; c.put(np.min([capsule(xx,yy,*a_,*b_,1.4,1.4) for a_,b_ in zip(p,p[1:])],axis=0)<0,hx('#1b1f2f'))
    for k,(x,R_) in enumerate(((940,58),(990,70),(1040,52),(1085,64),(1160,56))): solid(c,np.maximum(np.hypot(xx-x,yy-236)-R_,yy-246),CHINA*(.6+.08*(k%3)),R=6,shadow=(3,0)); c.put((np.abs(np.hypot(xx-x,yy-236)-R_*.72)<1.5)&(yy<244),ROBE[4]*.8)
    solid(c,np.min([capsule(xx,yy,1330,232,1330,120,9,9),capsule(xx,yy,1330,120,1262,104,9,9),capsule(xx,yy,1262,104,1244,140,9,11)],axis=0),BRASS,R=8); solid(c,np.minimum(capsule(xx,yy,1306,206,1354,206,5,5),np.hypot(xx-1330,yy-206)-10),BRASS,R=5)
    solid(c,np.minimum(np.hypot(xx-1243,(yy-196)/1.2)-10,capsule(xx,yy,1243,170,1243,190,1,9)),ramp('#1f7080','#4fd6dc','#6fe0e4','#c4f6f2'),R=7,shadow=None)
    # lying about
    fork(c,420,770,-.3); plate(c,980,748,52,True); plate(c,1040,790,30,True); 
    egg=smin([circ(xx,yy,240,560,62,34),circ(xx,yy,290,585,38,22),circ(xx,yy,196,580,30,18)],8); solid(c,egg,CHINA*.6,R=5,shadow=(1,3)); solid(c,circ(xx,yy,246,556,24,15),BRASS*.9,R=10,shadow=(2,3))
    for x,y in((1180,520),(1216,548),(1160,560),(880,470),(330,480)): solid(c,np.hypot(xx-x,yy-y)-8,GR*.8,R=7)
    lip(c,ramp('#1c1a2a','#2e2b40','#454159','#645f78')); c.save('k_floor.png')
def stack(name,n,seed,lean,junk):
    h=n*15+130; c=Can(230,h); r=np.random.default_rng(seed); y=h-16; x=112
    for i in range(n):
        R=r.uniform(56,84)*(1-.012*i); x+=lean+r.uniform(-3.5,3.5); t=r.uniform(11,17)
        if r.random()<.22:
            s=np.maximum(circ(c.xx,c.yy,x,y-26,R*.6,28),(y-26)-c.yy); solid(c,s,[ROBE*1.4,RUST,ramp('#17302c','#24483f','#3a6655','#5c8a70','#8fb592')][i%3],R=16,shadow=None); solid(c,circ(c.xx,c.yy,x,y-26,R*.62,7),CHINA*.9,R=4,shadow=None); y-=27
        else:
            s=smin([np.maximum(circ(c.xx,c.yy,x,y-t,R,t),(y-t)-c.yy)],1); solid(c,s,CHINA*(.93-.1*(i%3)),R=8,shadow=None,th=(.1,.45,.8,.96)); solid(c,circ(c.xx,c.yy,x,y-t,R,6),CHINA*.98,R=3,shadow=None); c.put((np.abs(c.yy-y+t-3)<1.2)&(np.abs(c.xx-x)<R*.8)&(np.mod(c.xx,9)<5),ROBE[4]); y-=t*.82
        if r.random()<.35: gx=x+r.uniform(-R*.7,R*.7); solid(c,capsule(c.xx,c.yy,gx,y,gx+r.uniform(-4,4),y+r.uniform(18,44),5,4),ramp('#20301f','#38502a','#5b7a36','#8fae4c','#d3e08a')*.8,R=4,shadow=None)
    if junk: solid(c,np.minimum(capsule(c.xx,c.yy,x-10,y,x+34,y-70,4,5),circ(c.xx,c.yy,x+42,y-82,13,20)),SILV,R=6,shadow=None)
    solid(c,smin([capsule(c.xx,c.yy,x-46,y-3,x-16,y-12,5,5),circ(c.xx,c.yy,x-50,y-8,7,6),circ(c.xx,c.yy,x-48,y,7,6)],3),PAPER,R=5,shadow=None)
    c.outline(); c.save(name+'.png')
KR=ramp('#3a2620','#5c3f2f','#7f5a3f','#a07750','#c39a6a'); TIS=ramp('#57526a','#7d7890','#a5a1b4','#cbc8d4','#ecebf0')
def label(c,x,y,w_=52,seed=0):
    c.put(rect(c,x,y,w_,30)[0]<0,PAPER[3]*.9)
    for i in range(3): c.put((np.abs(c.yy-(y-8+i*7))<1)&(np.abs(c.xx-x+4)<w_/2-10-i*4),INK)
    c.put(rect(c,x+w_/2-9,y-8,11,11,0,0)[0]<0,RUST[3])
def parcel(c,x,y,w_,h_,seed=0,open_=False,shadow=(5,6),rm=None):
    rm=KR*(.62+.13*(seed%3)) if rm is None else rm; w=Win(c,x-w_/2-8,y-h_/2-8,x+w_/2+14,y+h_/2+14)
    if min(w.w,w.h)<4: return
    s=rect(w,x,y,w_,h_,0,2)[0]; solid(w,s,rm,R=5,shadow=shadow); n=nd.gaussian_filter1d(noise(w.h,w.w,3,seed+5),6,axis=1); w.dark((s<-4)&(n>.58),.93)
    tx=x+w_*(.18 if seed%2 else -.2); w.put((s<0)&(np.abs(w.xx-tx)<2),PAPER[2]*.8); w.put((s<0)&(np.abs(w.yy-y+h_*.05)<2),PAPER[2]*.8); solid(w,np.minimum(circ(w.xx,w.yy,tx-7,y-h_*.05-3,7,5),circ(w.xx,w.yy,tx+7,y-h_*.05-3,7,5)),PAPER*.8,R=4,shadow=None,out=False)
    if w_>90 and h_>34: label(w,x+(w_*-.22 if seed%2 else w_*.22),y+h_*.1,50,seed)
def newstaff(c,x,y,rm,head,h=130,smug=True):
    solid(c,capsule(c.xx,c.yy,x,y,x,y-h+30,6,6),BRASS*.95,R=6,shadow=None); 
    X,Y=c.xx-x,c.yy-(y-h)
    if head=='star': a=np.arctan2(Y,X); s=np.hypot(X,Y)-(24+9*np.cos(a*5+np.pi/2))
    elif head=='moon': s=np.maximum(np.hypot(X,Y)-31,16-np.hypot(X-13,Y-8)*.86) if 0 else np.maximum(np.hypot(X,Y)-31,21-np.hypot(X-2,Y+20))
    else: s=np.hypot(X,Y)-26
    solid(c,s,rm,R=10,shadow=None); 
    for e in(-8,8):
        q=circ(c.xx,c.yy,x+e,y-h+5,6.5,5.5); c.put(q<0,hx('#f4f1ea')); c.put((q<0)&(Y<3.6),rm[1]); c.put(np.hypot(X-e-2,Y-7)<2,INK)
def post():
    c=Can(W,H); xx,yy=c.xx,c.yy; r=np.random.default_rng(8)
    PL=ramp('#231c26','#2c2330','#362b38','#413543'); row=np.floor((yy-FOOT)/58); off=np.mod(row*233,420); k=np.floor((xx+off)/420); b=np.mod(np.sin(k*17.3+row*51.7)*43758.5,1)
    gr=nd.gaussian_filter1d(noise(H,W,4,2,2),14,axis=1); c.put(yy>=0,PL[np.clip((b*1.9+gr*3.2-.7).astype(int),0,3)]); c.put((np.mod(yy-FOOT,58)<2.6)|(np.mod(xx+off,420)<2.6),hx('#131019')); c.c[(np.mod(yy-FOOT,58)>=2.6)&(np.mod(yy-FOOT,58)<4),:3]*=1.2
    # the wall is parcels, up to where nobody can see
    c.put(yy<FOOT,hx('#120f18')); y=FOOT-2; i=0
    while y>-60:
        h_=r.choice([54,68,82,44]); x=-40-r.uniform(0,80)
        while x<W+60:
            w_=r.uniform(120,330); parcel(c,x+w_/2,y-h_/2,w_-5,h_-3,i,shadow=(3,4)); x+=w_; i+=1
        y-=h_
    c.dark((yy<FOOT)&(yy>FOOT-8),.55); c.dark(yy<FOOT,.86)
    # three boxes in the wall stand open, and the new ones look out
    for x,w_,rm,hd,h in((520,118,BRASS,'star',132),(905,110,ramp('#1f3f55','#2f6f8a','#4fa6bd','#8fd6de','#dcf6f4'),'moon',140),(1290,118,RUST*1.15,'ball',126)):
        w=Win(c,x-90,120,x+90,FOOT+30); s=rect(w,x,262,w_,214,0,2)[0]; solid(w,s,KR*.95,R=6); w.put(s<-9,hx('#1b131c')); newstaff(w,x,FOOT-8,rm,hd,h)
        solid(w,np.maximum(smin([circ(w.xx,w.yy,x+k*17,344+4*np.sin(k*2.1),17,17) for k in range(-3,4)],5),np.abs(w.xx-x)-w_/2+9),TIS*.88,R=9,shadow=None); solid(w,rect(w,x-w_/2-13,262,20,206,-.05,2)[0],KR*.8,R=4); label(w,x,152,56)
    # letters, an avalanche of them from the slot nobody empties
    for q in range(74):
        x=130+abs(r.normal(0,1))*150*(1 if q%7 else 2); y0=FOOT+8+abs(r.normal(0,1))*62; a=r.uniform(-.8,.8); w=Win(c,x-60,y0-50,x+60,y0+50); s,u,v=rect(w,x,y0,74,46,a,2); solid(w,s,PAPER*r.uniform(.55,.78),R=2,shadow=(2,3)); w.put((np.abs(v+23-(37-np.abs(u))*.7)<1)&(s<-1)&(v<5),PAPER[0]*.9); w.put(np.hypot(u,v-2)<5,RUST[r.integers(1,4)])
    # tissue paper, in drifts
    for x,y0,sx in((1190,470,1.),(1440,640,1.2),(330,700,.9)):
        n=(noise(H,W,26,int(x),2)-.5)*34; t=smin([circ(xx,yy,x+k*44*sx,y0+14*np.sin(k*1.7),44,26) for k in(-1,0,1)],10)+n; hgt=noise(H,W,20,int(x)+3,3)*46; m=t<0; c.dark(nd.shift(m,(5,4),order=0)&~m,.6); c.put(m,tone(lab(hgt,None,None,1.),TIS*.62,(.25,.5,.72,.93))); c.put((t>=0)&(t<1.4),INK)
    # the box in the middle: straw, and in the straw four shapes. You know them
    bx,by,bw,bh=800,690,470,150; solid(c,rect(c,bx,by,bw,bh,0,2)[0],KR*.8,R=7,shadow=(8,10)); inn=rect(c,bx,by,bw-26,bh-26,0,2)[0]; c.put(inn<0,hx('#231820'))
    st=np.zeros((H,W),bool); STW=ramp('#4a3621','#6b5029','#8c6d36','#a98a4a')
    for q in range(950):
        x,y0=r.uniform(bx-bw/2+18,bx+bw/2-18),r.uniform(by-bh/2+18,by+bh/2-18); a=r.uniform(0,3.14); L=r.uniform(8,18); w=Win(c,x-20,y0-20,x+20,y0+20); s=capsule(w.xx,w.yy,x-np.cos(a)*L/2,y0-np.sin(a)*L/2,x+np.cos(a)*L/2,y0+np.sin(a)*L/2,1.1,1.1); w.put((s<0),STW[r.integers(0,4)]*1.25)
    c.put((inn>=0)&(inn<2),INK)
    for i,x in enumerate((640,746,852,958)):
        X,Y=xx-x,yy-(by-24); sh=capsule(xx,yy,x,by-14,x,by+50,6,5)
        if i==0: hd=np.abs(np.hypot(X,Y)-17)-5.5
        elif i==1: a=np.arctan2(Y,X); hd=np.hypot(X,Y)-(17+8*np.cos(a*5+1.57))
        elif i==2: hd=np.maximum(np.hypot(X,Y)-25,17-np.hypot(X-1,Y+17))
        else: hd=np.minimum(np.abs(np.hypot(X,Y+2)-19)-5+np.maximum(0,-Y-10)*3,capsule(xx,yy,x-18,by-26,x-10,by-44,5,2)); hd=np.minimum(hd,capsule(xx,yy,x+18,by-26,x+10,by-44,5,2))
        s=np.minimum(sh,hd); c.put(s<3.5,hx('#c79a4c')); c.put(s<0,hx('#140d16')); c.put((s<0)&nd.shift(s>=0,(3,2),order=0),hx('#2c1f28'))
    label(c,bx+190,by+bh/2-6,58)
    # string
    for a0 in range(3):
        p=[(300+a0*430+t*9,560+a0*90+26*np.sin(t*.55+a0)+t*1.2) for t in range(17)]; d=np.min([capsule(xx,yy,*q0,*q1,1.7,1.7) for q0,q1 in zip(p,p[1:])],axis=0); solid(c,d,PAPER*.75,R=2,shadow=(1,3),out=False)
    lip(c,ramp('#241720','#3f2a2e','#65423a','#8f6348')); c.save('p_floor.png')
def crate(name,w_,h_,seed,st=None):
    c=Can(w_+40,h_+150); x,y=(w_+40)/2,h_/2+130
    if st: newstaff(c,x+10,y-h_/2+30,*st,h=118); solid(c,smin([circ(c.xx,c.yy,x+k*22,y-h_/2,20,16) for k in range(-int(w_/50),int(w_/50)+1)],5),TIS,R=9,shadow=None)
    parcel(c,x,y,w_,h_,seed,shadow=None,rm=KR); c.outline(); c.save(name+'.png')
def door():
    c=Can(W,H); xx,yy=c.xx,c.yy; r=np.random.default_rng(6)
    F=430; LW=ramp('#132b2c','#173234','#1b3a3c','#214344'); st=np.mod(np.floor(xx/96),2); c.put(yy>=0,LW[np.clip((noise(H,W,34,1,3)*3.4-.4).astype(int),0,3)])
    SL=ramp('#23293a','#2c3349','#374059','#4b556e','#8e9ab2')
    tf=np.random.default_rng(3)
    for q in range(520):
        x,y=tf.uniform(0,W),tf.uniform(F+8,SOUTH-4); w=Win(c,x-12,y-16,x+12,y+4)
        if min(w.w,w.h)<4: continue
        for k in(-1,0,1): w.put(capsule(w.xx,w.yy,x+k*3,y,x+k*6,y-9-3*(k==0),1.6,.6)<0,LW[2+(q+k)%2]*(1.0+.25*(q%2)))
    # path of slates to the step
    pa=np.abs(xx-800-(noise(H,W,60,2,2)-.5)*0)<230; row=np.floor(yy/66); X=xx+np.mod(row,2)*58; b=np.mod(np.sin(np.floor(X/116)*12.9+row*78.2)*43758.5,1); m=pa&(yy>F); c.put(m,SL[np.clip((b*1.4+noise(H,W,40,3,3)*2.2-.2).astype(int),0,3)]); c.put(m&((np.mod(X,116)<3)|(np.mod(yy,66)<3)),hx('#161a28')); e=(yy>F)&(np.abs(np.abs(xx-800)-236)<8); c.put(e,SL[3]); c.put((yy>F)&(np.abs(np.abs(xx-800)-245)<2),INK)
    # wall
    wl=yy<F; row=np.floor(yy/62); X=xx+np.mod(row,2)*66; b=np.mod(np.sin(np.floor(X/132)*9.7+row*41.3)*43758.5,1); c.put(wl,SL[np.clip((b*1.6+noise(H,W,50,5,3)*1.8-.4).astype(int),0,3)]); c.put(wl&((np.mod(X,132)<3)|(np.mod(yy,62)<3)),hx('#141826')); c.c[wl&(np.mod(yy,62)>=3)&(np.mod(yy,62)<4.6),:3]*=1.25
    # two steps, each as high as a player's eyes
    for i,(hw,y0,y1) in enumerate(((330,F-34,F+34),(290,F-70,F-20))):
        s=rect(c,800,(y0+y1)/2,hw*2,y1-y0,0,3)[0]; solid(c,s,SL,R=6,shadow=(0,10)); c.put((s<-2)&(yy<y0+22),SL[4]*.86); c.put((s<-2)&(yy>=y0+22)&(yy<y0+25),INK)
        wn=(s<-2)&(yy<y0+22)&(np.abs(xx-800+20*np.sin(yy/7.))<90); c.c[wn,:3]*=.86
    D=F-70
    # the door: up out of the picture
    solid(c,np.where(yy<D,np.maximum(230-np.abs(xx-800),np.abs(xx-800)-276),99),SL*1.1,R=10,shadow=None)
    DO=ramp('#1c1027','#2a1838','#3a224b','#4d3062','#6b4a82'); d=(np.abs(xx-800)<230)&(yy<D); pl=np.floor((xx-570)/57.5); g=nd.gaussian_filter1d(noise(H,W,4,9,2),18,axis=0); c.put(d,DO[np.clip((g*3.4-.5+np.mod(pl*.37,1)*.8).astype(int),0,3)]); c.put(d&(np.mod(xx-570,57.5)<3),hx('#120a1a')); c.c[d&(np.mod(xx-570,57.5)>=3)&(np.mod(xx-570,57.5)<5),:3]*=1.3
    for y0 in(60,): 
        solid(c,np.where(d,capsule(xx,yy,572,y0,760,y0,15,6),99),ramp('#14141e','#252635','#3b3d50','#5a5d74','#8b8fa8'),R=8)
        for x in(600,650,700): solid(c,np.hypot(xx-x,yy-y0)-6,SILV*.7,R=5,shadow=None)
    solid(c,np.abs(np.hypot(xx-985,yy-120)-30)-7,BRASS,R=7); solid(c,np.hypot(xx-985,yy-90)-13,BRASS,R=8)
    solid(c,np.where(d,rect(c,800,D-13,440,26,0,2)[0],99),BRASS*.8,R=5,shadow=None)
    # the cat flap, warm inside
    fx,fy=720,D-94; o=np.where(yy<fy,np.hypot(xx-fx,yy-fy)-60,np.abs(xx-fx)-60); o=np.where(yy<D-28,o,99); solid(c,np.maximum(-o,o-13)*1.,BRASS*.95,R=6,shadow=(3,5)) if 0 else None
    solid(c,np.where(yy<D-14,np.where(yy<fy,np.hypot(xx-fx,yy-fy)-74,np.maximum(np.abs(xx-fx)-74,yy-(D-18))),99),BRASS,R=7); inn=np.where(yy<fy,np.hypot(xx-fx,yy-fy)-60,np.maximum(np.abs(xx-fx)-60,yy-(D-28))); gg=np.exp(-((xx-fx-6)/60.)**2-((yy-D+50)/80.)**2)
    c.put(inn<0,ramp('#4a2418','#8a4a22','#cf8434','#ffc766','#fff3c0')[np.clip((gg*4.4+.4).astype(int),0,4)]); c.put((inn>=0)&(inn<2),INK)
    # the flap itself, swung up and in; somebody looks out under it, then does not
    fl=np.where(inn<-2,yy-(fy-14+6*np.sin((xx-fx)/40.)),99); solid(c,np.where(inn<-1,fl,99),DO*1.2,R=6,shadow=(0,8)); 
    for x,h,rm in((fx-18,64,0),(fx+22,52,1)):   # crutch and cane, black against the light
        solid(c,np.where(inn<0,np.minimum(capsule(xx,yy,x,D-30,x,D-30-h,4,4),capsule(xx,yy,x-14,D-30-h,x+14,D-30-h,6,6) if rm==0 else np.abs(np.hypot(xx-x-9,yy-(D-30-h))-10)-3.6+np.maximum(0,yy-(D-28-h))),99),ramp('#120a12','#120a12','#1c0f18'),R=3,th=(.3,.8),shadow=None,out=False)
        for q in(-4,4): c.put(np.hypot(xx-x-q-(0 if rm==0 else 8),yy-(D-30-h))<2.2,hx('#fff3c0'))
    # the light it throws down the steps
    L=(np.abs(xx-fx-(yy-D)*.12)<62+(yy-D)*.55)&(yy>D)&(yy<D+260); f=np.clip(1-(yy-D)/260,0,1); q=np.ceil(f*4)/4; c.c[L,:3]=c.c[L,:3]*(1+q[L][:,None]*np.array([.75,.4,.05]))+q[L][:,None]*np.array([38,20,4])
    # doormat: his name for it is worn off
    s,u,v=rect(c,800,560,420,120,.02,4); solid(c,s+(noise(H,W,5,4)-.5)*7,ramp('#4a362a','#6d5439','#8d7049','#a98a5c'),R=6,th=(.1,.5,.93),shadow=(4,6)); n=noise(H,W,3.5,12); c.dark((s<-5)&(n<.42),.88); c.put((np.abs(s+16)<3)&(n>.3),hx('#2b1a28'))
    from PIL import ImageDraw,ImageFont
    im=Image.new('1',(94,16)); ImageDraw.Draw(im).text((2,2),'GO AWAY',fill=1); t=np.array(im.resize((94*5,16*5),0)); ys,xs=np.nonzero(t); x0,x1,y0,y1=xs.min(),xs.max(),ys.min(),ys.max(); t=t[y0:y1+1,x0:x1+1]; M=np.zeros((H,W),bool); py,px=560-t.shape[0]//2,800-t.shape[1]//2; M[py:py+t.shape[0],px:px+t.shape[1]]=t; wr=np.exp(-((xx-770)/70.)**2)*.45; c.put(M&(n>.2+wr)&(s<0),hx('#1a0e1a'))
    lip(c,SL); c.save('d_floor.png')
def boots(name):
    c=Can(230,260)
    for x,l in((70,0),(150,8)):
        s=smin([capsule(c.xx,c.yy,x+8,60-l,x+4,196,32,28),capsule(c.xx,c.yy,x,214,x-34,222,26,20)],8); solid(c,s,ramp('#17131f','#2a2130','#443347','#65506a','#93809a'),R=18,shadow=(4,2) if l else None); solid(c,circ(c.xx,c.yy,x+8,46-l,36,13),ramp('#2a2130','#443347','#65506a','#93809a','#b8a8bc'),R=5,shadow=None); c.put(circ(c.xx,c.yy,x+8,46-l,28,7)<0,INK); solid(c,capsule(c.xx,c.yy,x-46,240,x+26,240,7,7),WD,R=5,shadow=None)
    c.outline(); c.save(name+'.png')
if __name__=='__main__':
    from multiprocessing import Pool
    P=Pool(4); J=[P.apply_async(f) for f in(kitchen,post,door)]+[P.apply_async(stack,a) for a in(('lk_stack1',15,3,1.0,True),('lk_stack2',22,7,-1.1,False),('lk_stack3',9,12,.5,False))]+[P.apply_async(crate,a) for a in(('lp_crate1',210,120,1,None),('lp_crate2',130,150,4,(BRASS,'ball')),('lp_crate3',250,86,3,None))]+[P.apply_async(boots,('ld_boots',))]
    [j.get() for j in J]

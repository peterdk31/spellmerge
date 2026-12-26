from kit import *
W_BR=ramp('#241820','#392530','#523839','#6e4d42','#8d6a50')
W,H=1600,960
c=Can(W,H); xx,yy=c.xx,c.yy; rng=np.random.default_rng(4)
FOOT=372; SOUTH=840
WOOD=ramp('#1d1420','#291a26','#33202b','#3d2730','#4a3036')
# --- herringbone parquet
def herring():
    L,Wd=96,24
    u=(xx+yy*1.0)/np.sqrt(2)*1.; v=(xx-yy)/np.sqrt(2)
    a=np.floor(u/Wd); b=np.floor(v/Wd); n=int(L/Wd)
    k=np.mod(a-b,2*n)
    hor=k<n
    # board id + local coords
    idx=np.where(hor,a-k,a); idy=np.where(hor,b,b-(2*n-1-k))
    lu=np.where(hor,u-idx*Wd,v-idy*Wd); lv=np.where(hor,v-b*Wd,u-a*Wd)
    idh=(idx*127.1+idy*311.7+hor*74.7); r=np.mod(np.sin(idh)*43758.5453,1)
    return lu,lv,r,hor,L,Wd
lu,lv,r,hor,L,Wd=herring()
grain=noise(H,W,5,9,2)
v=.34+.30*r+.10*hor+(nd.gaussian_filter1d(noise(H,W,3,2),1,axis=1)-.5)*.16
v+=(noise(H,W,220,3,2)-.5)*.5
i=np.clip((v*4.2).astype(int),0,4); fl=WOOD[i]
gap=(lv<1.3)|(lu<1.3); fl[gap]=hx('#150f1a')
c.put(yy>=0,fl)
hl=((lv>=1.3)&(lv<2.4))&(r>.45); c.c[hl,:3]*=1.13
# --- carpet: a runner along the hall, oxblood with gold, worn through where he walked
wav=np.sin(xx/170.)*5+np.sin(xx/61.)*1.6
t=yy-(588+wav); RH=142
RED=ramp('#2a0f1b','#3b1220','#4b1725','#59202b')
m=np.abs(t)<RH
n1=noise(H,W,3.2,21); n2=noise(H,W,70,22,3)
lv2=1.0+ (n1-.5)*1.1+(n2-.5)*1.6
c.dark(((np.abs(t-6)<RH)&~m),.55)
cr=RED[np.clip((lv2+.4).astype(int),0,3)]
c.put(m,cr)
G=ramp('#4d3420','#7a5628','#99713a')
g=(np.abs(np.abs(t)-(RH-15))<4.2)|(np.abs(np.abs(t)-(RH-28))<1.3)
c.put(g,G[np.clip((n1*2.6).astype(int),0,2)])
# pattern: a lozenge with a curl (a staff's crook) every 128 px, woven dim
px=np.mod(xx+20,136)-68
loz=np.abs(np.abs(px)/52+np.abs(t)/78-1)<.035; c.put(loz&m,hx('#6b3a2b'))
th=np.arctan2(t,px); rr=np.hypot(px,t); sp=np.abs(np.mod(rr-th/(2*np.pi)*13+100,13)-6.5)<1.9
c.put(sp&(rr<27)&m&(rr>3),hx('#6b3a2b'))
# worn track
tr=588+np.sin(xx/210.+1)*34
wear=np.exp(-((yy-tr)/42.)**2)*1.15+(noise(H,W,26,31,3)-.5)*1.25
w1=(wear>.62)&(np.abs(t)<RH-34); w2=(wear>.98)&(np.abs(t)<RH-34)
warp=np.mod(yy,4)<2
c.put(w1,np.where(warp[...,None],hx('#54343a'),hx('#452530')))
hole=w2&nd.binary_opening(w2,np.ones((5,5))); c.put(hole,(fl*.82)); e=hole&~nd.binary_erosion(hole); c.put(e,hx('#1d0d16'))
fr=nd.binary_dilation(hole,np.ones((1,7)))&~hole&(np.mod(yy,5)<1); c.put(fr,hx('#6e4a48'))
# --- wall behind the wax
wall=yy<FOOT
STN=ramp('#17131f','#1f1a2a','#282235','#322b42','#40384f')
row=np.floor(yy/46); bx=np.mod(xx+row*47,94); by=np.mod(yy,46); br=np.mod(np.sin(row*91.7+np.floor((xx+row*47)/94)*37.3)*4375.5,1)
vv=.2+br*.45+(noise(H,W,40,5,3)-.5)*.7; c.put(wall,STN[np.clip((vv*5).astype(int),0,4)])
c.put(wall&((bx<2)|(by<2)),hx('#110e18'))
# tall niches with old portraits drowned to the chin
def frame(x,y,w,h,seed):
    f=np.maximum(np.abs(xx-x)-w/2,np.abs(yy-y)-h/2)
    c.put(f<0,hx('#14121f')); l=lab(bevel(np.maximum(f,-(f+14)),7),None,None,1)
    GO=ramp('#3d2719','#6e4a22','#a5752e','#d6a945','#f3d98a'); c.put((f<-1)&(f>-14),tone(l,GO,(.2,.5,.8,.95),0)); 
    ins=f<-15; c.put(ins,hx('#1a1a30')); 
    # him, in the dark of the paint: hat, brim, beard; the eyes shut
    hat=poly(xx,yy,[(x-30,y-20),(x-12,y-h*.36),(x+18,y-h*.45),(x+34,y-h*.33),(x+14,y-h*.36),(x+24,y-20)]); c.put(ins&(hat<0),hx('#2f2a4d'))
    c.put(ins&(circ(xx,yy,x-2,y-18,46,7)<0),hx('#252142')); c.put(ins&(circ(xx,yy,x-3,y+2,18,20)<0)&(yy>y-12),hx('#8f7f86'))
    c.put(ins&(poly(xx,yy,[(x-19,y+4),(x+14,y+4),(x+8,y+70),(x-3,y+100),(x-13,y+70)])<0),hx('#a9a4b4'))
    c.put(ins&(poly(xx,yy,[(x-22,y+18),(x+18,y+18),(x+56,y+h),(x-60,y+h)])<0)&(c.c[...,0]<60),hx('#2f2a4d'))
    for s in(-1,1): c.put(ins&(np.abs(yy-y-1)<1)&(np.abs(xx-(x-3+s*8))<4),INK)
frame(560,228,124,216,1); frame(1392,224,136,224,2)
# --- the ledge the candles stand on, and four hundred years of wax down from it
LED=196
led=(np.abs(xx-560)>70)&(np.abs(xx-1392)>76)&(yy>LED)&(yy<LED+20); c.put(led&(yy<LED+20),tone(1-(yy-LED)/20+0*xx,STN*1.3,(.15,.4,.7,.95),0)); 
# --- on the floor: thin runs, ring on ring, oldest farthest
def lobes(cx,cy,rad,n,sx,sy,seed,k=9):
    q=np.random.default_rng(seed); ds=[circ(xx,yy,cx,cy,rad*1.05*sx,rad*sy)]
    for j in range(n):
        a=q.uniform(0,2*np.pi); d=q.uniform(.75,1.5)*rad; r2=rad*q.uniform(.10,.30)
        ds.append(capsule(xx,yy,cx,cy,cx+np.cos(a)*d*sx,cy+np.sin(a)*d*sy,r2*1.1,r2))
    return smin(ds,k)
nz=(noise(H,W,34,77,3)-.5)*15
RINGS=[W_BR*.8,W_BR*.95,W_VI*.72,W_BR,W_OC*.62,W_RD*.8,W_OC*.70,W_BR*1.1,W_OC*.78]
def pool(cx,cy,rad,sx,sy,seed,skip=0,step=11):
    base=lobes(cx,cy,rad,17,sx,sy,seed)+nz
    for j,rmp in enumerate(RINGS[skip:]):
        q=np.random.default_rng(seed+j); own=(noise(H,W,60,seed*9+j,2)-.5)*26
        s=base+j*step+own*min(1,j/2)
        if cy<FOOT+90: s=np.maximum(s,FOOT-30-yy)
        if (s<0).sum()<300: break
        wax(c,s,rmp,R=5,H=4,shadow=(2,3),sk=.66,th=(0.02,.42,.86,.95),sm=.9)
pool(110,FOOT+22,92,2.2,.72,11)
pool(790,FOOT+14,64,2.4,.7,24,1)
pool(1140,FOOT+70,150,1.5,.62,35)
pool(1570,FOOT+30,80,1.5,.8,47)
pool(470,742,104,1.5,.8,52)

layers=[(W_BR,196,310,FOOT+20,90,(4,12),9),(W_VI*.8,196,250,FOOT+2,38,(3,8),6),(W_BR*1.15,196,240,FOOT+6,60,(3,9),6),(W_RD*.92,196,226,350,34,(3,6),5),(W_OC*.92,196,222,350,70,(3,8),5),(W_IV*.93,196,206,330,120,(2.2,6),4)]
seg=[(-20,474),(646,930),(1190,1300),(1484,1640)]
for rmp,top,lo,hi,n,rr,k in layers:
    for a,b in seg:
        q=max(3,int(n*(b-a)/1100)); cl=rng.uniform(a,b,max(2,q//6)); ds=[]
        for j in range(q):
            x=np.clip(rng.choice(cl)+rng.normal(0,20),a,b); rad=rng.uniform(*rr); yb=lo+(hi-lo)*rng.beta(1.3,1.7)*np.exp(-abs(x-cl).min()/60)
            ds.append(capsule(xx,yy,x,top,x+rng.uniform(-1,1),yb,rad*.55,rad))
        ds.append(np.maximum(np.maximum(a-4-xx,xx-b-4),np.maximum(top-6-yy,yy-(top+7+4*np.sin(xx/13+a)))))
        wax(c,smin(ds,k),rmp,R=6,th=(-.05,.3,.68,.9))
# --- the south lip, wax hanging over it
body=yy<SOUTH; c.c[~body]=0
wood=(yy>=SOUTH)&(yy<SOUTH+34); c.put(wood,tone(.9-(yy-SOUTH)/40+(noise(H,W,60,8,2)-.5)*.5,STN*.9,(.15,.35,.6,.95),0))
c.put((yy>=SOUTH)&(yy<SOUTH+3),hx('#5a4a55'))
for rmp,lo,hi,n in((W_BR,SOUTH+30,SOUTH+112,70),(W_OC,SOUTH+18,SOUTH+80,44),(W_IV*.9,SOUTH+12,SOUTH+60,34)):
    ds=[]; cl=rng.uniform(60,1540,7)
    for j in range(n):
        x=rng.choice(cl)+rng.normal(0,30); rad=rng.uniform(2.5,7); ds.append(capsule(xx,yy,x,SOUTH-14,x,rng.uniform(lo,hi),rad,rad*.3))
    wax(c,smin(ds,5),rmp*.8,R=6)
c.save('a_floor.png')

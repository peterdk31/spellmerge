from kit import *
def stick(name,lit,h=30,r=9,seed=1,lean=0):
    c=Can(150,190); x,y=66,164
    solid(c,circ(c.xx,c.yy,x,y,46,15),BRASS*.92,R=8,shadow=None); solid(c,circ(c.xx,c.yy,x,y-4,36,9),BRASS*.8,R=4,shadow=None)
    solid(c,np.abs(circ(c.xx,c.yy,x+55,y-6,14,13))-3.4,BRASS*.92,R=4,shadow=None)
    rng=np.random.default_rng(seed); q=[circ(c.xx,c.yy,x,y-7,24,8)]+[capsule(c.xx,c.yy,x,y-8,x+rng.uniform(-40,40),y+rng.uniform(0,11),5,3) for _ in range(5)]; wax(c,smin(q,4),W_IV*.9,R=5,shadow=(2,3))
    solid(c,rect(c,x,y-18,2*r+8,20)[0],BRASS,R=6,shadow=None); candle(c,x,y-24,h,r,W_IV,lit,seed); c.outline(); c.save(name+('_lit' if lit else '_out')+'.png')
def books():
    c=Can(210,250); y=236; q=np.random.default_rng(3)
    for i,(w,h,rm) in enumerate(((170,34,RUST*.8),(150,28,ROBE*1.3),(164,40,ramp('#17302c','#24483f','#3a6655','#5c8a70','#8fb592')),(120,24,W_OC*.8),(138,34,RUST*.95))):
        x=105+q.uniform(-10,10); s=rect(c,x,y-h/2,w,h,0,4)[0]; solid(c,s,rm,R=7,shadow=None)
        pg=(np.abs(c.yy-(y-h/2))<h/2-6)&(c.xx>x+w/2-20)&(c.xx<x+w/2-1); c.put(pg,PAPER[2]*.9); c.put(pg&(np.mod(c.yy,3)<1),PAPER[1])
        for bx in(-w/2+18,w/2-34): c.put((np.abs(c.xx-x-bx)<2.5)&(s<-1),BRASS[3])
        c.put((np.abs(c.xx-x+8)<w*.17)&(np.abs(c.yy-(y-h/2))<1.2),BRASS[2]); y-=h-1
    c.outline(); c.save('books.png')
def cup():
    c=Can(210,150); X,Y=c.xx,c.yy
    # lying on its side, its mouth to the left, something living in it
    solid(c,np.abs(circ(X,Y,136,56,30,24))-6,CHINA*.85,R=6,shadow=None)
    s=poly(X,Y,[(46,22),(70,18),(130,34),(158,58),(162,92),(134,116),(72,134),(46,132)]); solid(c,s,CHINA*.88,R=26,th=(.12,.5,.8,.97),shadow=None)
    band=(s<-2)&(np.abs(X-86-6*np.sin(Y/18))<4); c.put(band,ROBE[4]); 
    m=circ(X,Y,50,77,22,57); solid(c,m,CHINA*.95,R=5,shadow=None); c.put(m<-6,hx('#17111d')); 
    for e in(-7,7): c.put(circ(X,Y,52+e,82,5,6)<0,hx('#e08ad8')); c.put(np.hypot(X-50-e,Y-83)<2,INK)
    ck=np.abs(X-112-np.abs(np.mod(Y,22)-11)*.6-(Y-60)*.2)<1; c.put(ck&(s<-1)&(Y<104),hx('#5a5870')); c.outline(); c.save('cup.png')
def slipper():
    c=Can(250,150); X,Y=c.xx,c.yy; RU=RUST
    sole=smin([capsule(X,Y,40,126,190,130,10,10)],3); solid(c,sole,WD,R=6,shadow=None)
    s=smin([capsule(X,Y,52,104,120,96,22,30),capsule(X,Y,120,98,190,108,28,20),capsule(X,Y,190,106,222,84,17,10),capsule(X,Y,222,84,214,54,10,6),capsule(X,Y,214,54,200,56,6,5)],8); solid(c,s,RU,R=20,th=(0,.42,.74,.95),shadow=None)
    o=circ(X,Y,78,82,44,17); solid(c,o,RU*1.15,R=5,shadow=None); c.put(o<-6,hx('#150e18')); solid(c,np.hypot(X-196,Y-60)-9,BRASS,R=7,shadow=None)
    for e in(-8,8): c.put(circ(X,Y,82+e,84,5,5)<0,hx('#ffa23c')); c.put(np.hypot(X-83-e,Y-85)<2,INK)
    st=(s<-3)&(np.abs(np.hypot(X-160,Y-96)-15-3*np.sin(np.arctan2(Y-96,X-160)*5))<1.6); c.put(st,BRASS[3]); c.outline(); c.save('slipper.png')
for l in(0,1): stick('stickA',l,56,10,1); stick('stickB',l,26,11,4); stick('stickC',l,84,9,9)
books(); cup(); slipper()

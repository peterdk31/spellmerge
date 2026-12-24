from cast import *
SX,SY=436,170; GX,GY=436,296
def slab(p,cx,cy,w,h,lights,seed,amb=(.10,.10,.22),fade=0):
    """A broken piece of floor hanging in the dark, seen from a little below: its edge and its torn root"""
    t=Thing(cx-w-6,cy-14,2*w+12,h+40); X,Y=t.X-cx,t.Y-cy; nz=fbm(X*.05+seed,Y*.05,seed,4); half=w*(1-.04*np.sin(X*.2))
    top=(abs(X)<half)&(Y<10)&(Y>-6*np.sqrt(np.clip(1-(X/w)**2,0,1))+ (nz-.5)*3)
    face=(abs(X)<half)&(Y>=2+ (nz-.5)*2)&(Y<13+(nz-.5)*5); prof=h*(1-(abs(X)/w)**1.6)*(.6+.8*vnoise(X*.11,X*0,seed+3)); root=(abs(X)<half*.96)&(Y>=9)&(Y<9+prof)
    fac=np.floor(nz*7)/7; n=nrm((np.floor(fbm(X*.08,Y*.12,seed+5,3)*6)/6-.5)*3.2+X/w*.5,.45+(fac-.5)*2.2,np.full(X.shape,.55)); t.put(root,P['stone'][1]*(.65+.5*fac[...,None]),n,1)
    bk=np.floor(X/17+seed); t.put(face,P['stone'][2]*(.62+.25*hash2(bk,bk*0,seed)[...,None]),nrm((hash2(bk,bk,seed)-.5)*.5,-.15,np.full(X.shape,.8)),2); t.a[face&((X/17+seed)%1<.06)]*=.35
    t.put(top,P['stone'][2]*(.85+.3*(nz>.5))[...,None],nrm(X*0,-.8,np.full(X.shape,.5)),3); put(p,t,lights,amb,fade=hexc('1a1638'),fadek=fade,steps=7)
def castle(p,cx,cy,s):
    """Home: the wizard's castle on its rock, dark, one window lit and somebody in it"""
    X,Y=(p.X-cx)/s,(p.Y-cy)/s; m=np.zeros(X.shape,bool); roof=m.copy()
    for x,w,t,r in [(-30,7,-22,16),(-16,9,-38,20),(4,13,-58,30),(24,8,-34,18),(37,6,-16,14)]:
        m|=(abs(X-x)<w)&(Y>t)&(Y<14); m|=(abs(X-x)<w+1.6)&(Y>t)&(Y<t+4)&((X-x)%4<2.6); k=(abs(X-x)<(w+2.5)*(1-(t-Y)/r))&(Y<=t)&(Y>t-r); roof|=k
    m|=(abs(X-3)<40)&(Y>-6)&(Y<14); rk=(abs(X-3)<46*(1-np.clip((Y-12)/44,0,1)**.8)*(.8+.35*vnoise(Y*.2,Y*0,3)))&(Y>=12)&(Y<56)
    p.glow(cx+4*s,cy-40*s,86*s,(1,.72,.38),.42,8)
    c=hexc('2a2752'); al=m|roof|rk; ou=dil(dil(al))&~al
    p.c[ou]=hexc('5a5490'); p.c[rk]=(hexc('221f45')*(.7+.7*fbm(X*.12,Y*.12,4,3)[...,None]))[rk]; br=hash2(np.floor(Y/3),np.floor(X/5+.5*(np.floor(Y/3)%2)),4); p.c[m]=(c*(.85+.3*(br>.75)[...,None]))[m]; p.c[m&(np.roll(~m,-1,1))]=hexc('4b4680'); p.c[roof]=hexc('1d1a3a'); p.c[roof&np.roll(~roof,1,1)]=hexc('4b4680')
    win=((np.hypot(X-4,Y+44)<6.6)|((abs(X-4)<6.6)&(Y>-44)&(Y<-30))); fr=dil(dil(win)); p.c[fr]=P['wood'][0]; p.c[win]=hexc('ffd070'); p.c[win&(np.hypot(X-4,Y+42)<5)]=hexc('fff0b0')
    # the wizard's shape in it: hat, head, shoulders
    wz=inpoly(X,Y,[(0,-39.6),(4.6,-48),(6.4,-47.4),(7.4,-39.6)])|((((X-3.8)/6)**2+((Y+39.3)/1.1)**2)<1)|(np.hypot(X-3.8,Y+37)<2.4)|inpoly(X,Y,[(-1.4,-29.6),(0,-34.6),(7.6,-34.6),(9.2,-29.6)]); p.c[wz&win]=OUT
    for x,y in [(-16,-26),(24,-22),(-30,-10),(37,-6),(12,0),(-8,2)]: k=(abs(X-x)<1.3)&(abs(Y-y)<2.2); p.c[k]=hexc('7a5a3a')
def scene():
    p=Pic(); X,Y=p.X,p.Y; d=np.hypot(X-SX,(Y-SY)*1.05)
    f=fbm(X*.011+3,Y*.016,2,5); f2=fbm(X*.02+f*3,Y*.03+f*2,9,4)
    v=band(np.clip((f2-.34)*1.7,0,1)*(.45+.75*np.clip(1-Y/400,0,1)),9,.9)[...,None]; p.c[:]=hexc('0d0b1d')*(1-v)+hexc('3a2f78')*v
    motes(p,420,3,(.75,.78,1),size=(.5,.5,1)); p.c[:]+=np.array([.5,.24,.45])*band(np.clip(1-d/290,0,1)**2,10,.95)[...,None]*.6
    # the great rune rings of the deep, faint
    for r,k in((150,.20),(176,.13),(232,.10)):
        a=np.arctan2(Y-SY,X-SX); q=(abs(d-r)<.6)|((abs(d-r-6)<2.6)&(np.sin(a*r*.34)>.72)&(np.sin(a*r*.11+1)>-.3)); p.add((.62,.55,1),q*k*1.6)
    castle(p,452,72,.98)
    li=[(SX,SY,60,(1.15,.68,.75),2.4,150),(452,30,90,(1,.8,.5),.5,130)]
    for x,y,w,h,sd,fd in [(566,104,20,20,3,.45),(604,160,28,26,5,.3),(340,128,17,18,8,.45),(298,186,25,24,11,.3),(530,70,11,12,14,.5),(372,92,10,11,17,.55)]: slab(p,x,y,w,h,li,sd,fade=fd)
    slab(p,300,268,50,46,li,21,fade=.1); slab(p,590,262,46,46,li,25,fade=.1)
    far=[(SX,SY,60,(1.2,.68,.7),2.3,170)]
    for x,y,s,n in [(268,238,1.5,'fork'),(300,232,1.6,'bone_husk'),(332,242,1.45,'torch'),(560,232,1.5,'bone_scepter'),(594,226,1.6,'cudgel'),(624,238,1.4,'splinter')]:
        q=math.hypot(SX-x,SY-y); stray(p,n,x,y,s,far,((SX-x)/q,0),amb=(.12,.11,.24),rot=.05*math.sin(x))
    # the spell: a black hole wound in fire, ice and storm
    p.glow(SX,SY,175,(1,.42,.4),.6,10); fireball(p,SX,SY,60,13,cols=[(.16,P['void'][0]),(.24,P['void'][1]),(.34,P['void'][2]),(.42,P['void'][1])],tongues=1.2)
    fireball(p,SX,SY,46,5,tongues=1.1)
    a=np.arctan2(Y-SY,X-SX); hole=d<17+1.2*np.sin(a*5); p.over(P['spark'][2],d<20.5+1.4*np.sin(a*7)); p.c[hole]=hexc('0a0714'); p.c[hole&(d>14.8)]=P['void'][0]
    for k in range(15):
        b=k*2*math.pi/15+.2; rr=64+7*math.sin(k*2.4); shard(p,SX+rr*math.cos(b),SY+rr*.92*math.sin(b),b+1.9,9+3*math.sin(k*1.7),2.9)
    for sd,(ex,ey) in enumerate([(300,226),(594,214),(350,112),(556,118),(332,236)]): b=math.atan2(ey-SY,ex-SX); bolt(p,(SX+24*math.cos(b),SY+24*math.sin(b)),(ex,ey),sd*5+3,.85,fork=2)
    for k,(path,c) in enumerate(CARDS[:4]): b=[-2.72,-.5,2.72,.42][k]; card(p,SX+104*math.cos(b),SY+66*math.sin(b),[-.3,.25,.2,-.25][k],.8,path,c)
    # the four, back to back, seen from behind and below
    ls=[(SX,SY,44,(1.25,.75,.68),3.0,110),(300,340,90,(.4,.45,1),.45,200)]
    slab(p,GX+2,GY+18,104,60,ls,33,(.12,.12,.26))
    S=[('curl',368,292,-2.3,4.5,1,'round','raised',(-.7,-.3),-.12),('star',512,292,-.86,4.5,4,'narrow','furious',(.8,-.2),.12),('moon',414,308,-1.8,4.5,3,'heavy','neutral',(-.3,-.9),-.04),('crystal',464,308,-1.33,4.5,2,'wide','worried',(.2,-1),.04)]
    for h,x,y,an,s,r,st,mo,lk,tn in S: t=staff(h,x,y-28,an,s,r,flip=-1 if x<GX else 1); put(p,t,ls,(.16,.15,.3)); face(p,t,look=lk,mood=mo,style=st,turn=tn)
    # the crowd nearest, big and dark at the bottom
    for x,y,s,n,ro in [(262,322,2.8,'spitter',.05),(326,338,2.4,'rime_crook',.06),(548,336,2.5,'crypt_mite',-.05),(610,314,3.0,'bone_husk',-.1),(398,354,1.7,'splinter',.03),(486,356,1.7,'fork',0)]:
        q=math.hypot(SX-x,SY-y); stray(p,n,x,y,s,[(SX,SY,20,(1.2,.65,.62),2.6,170)],((SX-x)/q,-.6),rot=ro,amb=(.08,.08,.19))
    motes(p,130,5,(1,.7,.7),x=(270,620),y=(60,330),fn=lambda x,y:np.clip(1.2-math.hypot(x-SX,y-SY)/190,0,1)); p.over(OUT,band(smooth(290,60,X)*.6,9,.9)); return p
if __name__=='__main__': scene().save('B_%d.png'%R)

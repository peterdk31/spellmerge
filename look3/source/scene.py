import sys; from roof import *; import giant,storm,cock
HEAD=np.asarray(Image.open('/home/user/spellmerge/content/wizard/staffs/curl/head@2x.png').convert('RGBA')).astype(float)
def player(img,x,y,frame=15,row=0,look=1,light=0.,flip=False):
    """a player at its real size: 48x48 as the game draws it, over its shadow"""
    f=HEAD[row*96:row*96+96,frame*96:frame*96+96].copy()
    X,Y=grid(W,H); q=np.hypot((X-x)/17,(Y-y-22)/6)<1; img[q]=img[q]*.4
    a=f[...,3]>128; rgb=f[...,:3]*(1+.35*light)
    over(img,rgb,a,x-48,y-48)
    for dx in (-15,-5): 
        ex,ey=x+dx,y-9; img[(np.hypot((X-ex)/5.2,(Y-ey)/7.2)<1)]=OUT; q=np.hypot((X-ex)/4.2,(Y-ey)/6.2)<1; img[q]=BONE[5]; img[q&(X>ex+2.6)]=BONE[3]; img[np.hypot((X-ex-1.6*look),(Y-ey+.8)/1.35)<2.3]=OUT; img[ey-3,ex+look]=255
        img[ey-11:ey-9,ex-4:ex+5]=OUT
    return img
def shadow(img,k,foot,x0,y0,sx,sy,where,dark=.42):
    """the hard shadow a strike's light throws up the slope"""
    ys,xs=np.where(k); t=foot[1]-(ys+y0); X=(foot[0]+(xs+x0-foot[0])*.9+t*sx).astype(int); Y=(foot[1]-t*sy).astype(int); z=np.zeros((H,W),bool); q=(X>=0)&(X<W)&(Y>=0)&(Y<H)&(t>-4); z[Y[q],X[q]]=1
    im=np.asarray(Image.fromarray((z*255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3)))>0; img[im&where]*=dark; return img
def smoke(img,x,y,seed,n=16,spread=70,up=60,key=(0,0,0)):
    rng=np.random.default_rng(seed); cs=[]
    for i in range(n): t=rng.random(); d=rng.choice([-1,1]); cs.append((x+d*(14+t*spread),y-rng.random()*up*(t+.15)-4,0,(1-t*.6)*13+3,.8))
    rgb,k,_=puffs(W,H,cs,(x,y-30,60),seed,rampc=ramp('2a2c48','3a3f60','56607f','7c8a9c','a9b8ac','d6e8b8','f8ffe0'),amb=.22,kd=.85,rough=4,falloff=80); r=fbm(*(g/13. for g in grid(W,H)),3,seed)>.47; k&=r; img[k]=img[k]*.25+rgb[k]*.75; return img
def slate_sparks(img,x,y,face,seed,n=46,R=330):
    rng=np.random.default_rng(seed); bs=[]
    for i in range(n):
        a=rng.uniform(0,math.tau); r=R*rng.random()**1.5+26; px,py=x+math.cos(a)*r,y+math.sin(a)*r*.42
        if 0<px<W-1 and RY+8<py<EY-6 and face[int(py),int(px)]: d=rng.uniform(16,52)*(1-r/(R*1.4)); bs+=bolt((px,py),(px+math.copysign(d,math.cos(a)),py+rng.uniform(-3,3)),rng,.22,4,1.6,.2,1)
    return draw_bolt(img,bs,.45,wide=7)
def chips(img,x,y,seed,n=26):
    rng=np.random.default_rng(seed); X,Y=grid(W,H)
    for i in range(n):
        a=rng.uniform(math.pi*1.08,math.pi*1.92); r=rng.uniform(40,210); cx,cy=x+math.cos(a)*r*1.35,y+math.sin(a)*r*.62; s=rng.uniform(3,8)*(1-r/330); t=rng.uniform(0,3); P=[(cx+s*math.cos(t+b)*(1.3 if j%2 else 1),cy+s*math.sin(t+b)*.8) for j,b in enumerate((0,1.4,3.0,4.6))]
        im=Image.new('L',(W,H)); d=ImageDraw.Draw(im); d.polygon(P,fill=1,outline=2); m=np.asarray(im); img[m==1]=SLATE[4 if rng.random()<.6 else 5]; img[m==2]=OUT
    return img
MOD=dict(A=giant,B=storm,C=cock)
def scene(who,state,out):
    ch=state=='charged'; fx,fy=(640,520); m=MOD[who]; rgb,k,i=m.draw(state)
    ox,oy=int(fx-i['foot'][0]),int(fy-i['foot'][1]); at=lambda p:(ox+p[0],oy+p[1]); tip,tip2,l,r_,ft=[at(i[n]) for n in ('tip','tip2','l','r','foot')]
    X,Y=grid(W,H)
    if ch:
        L=lambda X,Y:np.clip(1.4*np.exp(-(np.hypot(X-fx+30,(Y-fy)*2.1)/200)**2)+.42*np.exp(-(np.hypot(X-fx+120,(Y-fy)*1.3)/600)**2),0,1.5); img,face=roof([(tip[0]-110,70,135,1.0),(1010,150,60,.35)],L)
    else: img,face=roof([(240,92,105,.9),(900,60,60,.3)])
    face=face&~((X>874)&(X<1000)&(Y>384)&(Y<451))
    if ch: img=draw_bolt(img,bolt((tip[0]-190,-10),(tip[0]-8,tip[1]+10),np.random.default_rng(5),.2,w=2.4,branch=.3),.35,edge=hexc('5a6fc0'),halo=hexc('3a4aa0'),wide=10)
    shadow(img,k,(fx,fy),ox,oy,.70,.30,face,.36 if ch else .42)
    q=(np.hypot((X-fx)/44,(Y-fy)/10)<1)&face; img[q]*=.45 if not ch else .8
    splashes(img,face)
    if ch:
        img=slate_sparks(img,fx,fy,face,9); chips(img,fx,fy,4,20); smoke(img,fx,fy,8,34,96,50)
        sd={'A':14,'B':21,'C':33}[who]; main=bolt((tip[0]+110,-14),tip,np.random.default_rng(sd),.20,w=10,branch=.20); mp=main[0][0]; img=draw_bolt(img,sum([bolt(tuple(mp[int(len(mp)*(.22+.2*j))]),(tip[0]+dx,tip[1]+dy),np.random.default_rng(50+j),.22,6,3.2,.5,1) for j,(dx,dy) in enumerate(((-250,30),(300,20)))],[]),.7,wide=14)
    over(img,rgb,k,ox,oy)
    if ch:
        r=np.random.default_rng(12); ex=[]
        if who=='A':
            for j in range(3): ex+=bolt((tip[0]+4,tip[1]+8+j*20),(tip2[0]-4,tip2[1]+6+j*20),r,.20,6,3.4-j*.7,.3)
        if who=='C':
            t=[at(p) for p in i['tail']]
            for a,b in ((tip,t[0]),(t[0],t[1]),(t[1],t[2])): ex+=bolt((a[0]+4,a[1]+4),b,r,.2,6,2.8,.35)
        for a,b in ((l,(fx-150,fy+6)),(r_,(fx+170,fy-10))): ex+=bolt((a[0]*.8+fx*.2 if who!='B' else a[0],a[1]),b,r,.2,6,3.6,.5,1)
        img=draw_bolt(img,ex,.7,wide=11); img=draw_bolt(img,main,1.,wide=24); g=np.exp(-(np.hypot(X-tip[0],Y-tip[1])/44)**2)[...,None]; img=img+g*hexc('b8d880')*.45
    player(img,fx-260,fy-30,15,0,1,.6 if ch else 0); img=rain(img,360,1. if ch else .4); save(img,out); return img
if __name__=='__main__':
    scene(sys.argv[1],sys.argv[2],f't_{sys.argv[1]}_{sys.argv[2]}.png')

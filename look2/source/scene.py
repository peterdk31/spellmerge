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
def scene(who,state,out):
    ch=state=='charged'; fx,fy=(600,574)
    if who=='A': rgb,k,s=giant.draw(1 if ch else 0); ox,oy=fx-173,fy-494; tip=(ox+106,oy+9); 
    if who=='B': rgb,k=storm.draw(state); ox,oy=fx-280,fy-600; tip=(ox+276,oy+166)
    if who=='C': rgb,k,s,(hx,hy)=cock.draw(1 if ch else 0); ox,oy=fx-276,fy-506; tip=(ox+int(hx)+19,oy+int(hy)-74)
    if ch:
        L=lambda X,Y:np.clip(1.45*np.exp(-(np.hypot(X-fx,(Y-fy)*2.1)/250)**2)+.42*np.exp(-(np.hypot(X-fx+120,(Y-fy)*1.3)/620)**2),0,1.5)
        img,face=roof([(tip[0]-70,40,140,1.0),(1010,150,60,.35)],L)
    else:
        L=lambda X,Y:.10*np.exp(-(np.hypot(X-fx,(Y-fy)*2.)/150)**2)*(who=='A')
        img,face=roof([(240,92,105,.9),(900,60,60,.3)],L)
    face=face&~((face*0+grid(W,H)[0]>874)&(grid(W,H)[0]<1000)&(grid(W,H)[1]>384)&(grid(W,H)[1]<451))
    if ch:
        rng=np.random.default_rng(77); img=draw_bolt(img,bolt((tip[0]-150,-10),(tip[0]-6,tip[1]+30),np.random.default_rng(5),.2,w=2,branch=.3),.35,edge=hexc('5a6fc0'),halo=hexc('3a4aa0'),wide=10)   # after-image
        shadow(img,k,(fx,fy),ox,oy,.70,.30,face,.36)
        img=slate_sparks(img,fx,fy,face,9); 
    else: shadow(img,k,(fx,fy),ox,oy,.62,.34,face)
    X,Y=grid(W,H); q=(np.hypot((X-fx)/(60 if who!='A' else 70),(Y-fy)/13)<1)&face; img[q]*=.4 if not ch else .8
    splashes(img,face)
    # broken slates where the foot is driven in
    if who!='B': chips(img,fx,fy+4,3,0)
    if ch: chips(img,fx,fy,4)
    if ch: smoke(img,fx,fy,8,40,130,74)
    if ch: img=draw_bolt(img,sum([bolt((tip[0]+100,-10),(tip[0]+dx,tip[1]+dy),np.random.default_rng(50+i),.22,6,3.4,.5,1) for i,(dx,dy) in enumerate(((-330,60),(360,80)))],[]),.8,wide=14)
    over(img,rgb,k,ox,oy)
    if ch:
        sd={'A':14,'B':21,'C':33}[who]; main=bolt((tip[0]+120,-14),tip,np.random.default_rng(sd),.20,w=11,branch=.22); main0=len(main); 
        ex=[]
        if who=='A':
            T2=(ox+246,oy+56); r=np.random.default_rng(3)
            for i in range(3): ex+=bolt((tip[0]+2,tip[1]+6+i*26),(T2[0]-2-i*6,T2[1]+4+i*22),r,.24,6,3.6-i*.7,.4)
            ex+=bolt((ox+76,oy+205),(ox-60,oy+420),r,.24,6,3,.5)+bolt((ox+252,oy+215),(ox+400,oy+440),r,.24,6,3,.5)
        if who=='B':
            r=np.random.default_rng(6); 
            for a,b in (((ox+104,oy+322),(ox+18,fy-14)),((ox+112,oy+330),(ox+86,fy+4)),((ox+458,oy+322),(ox+560,fy-26)),((ox+448,oy+330),(ox+478,fy+2))): ex+=bolt(a,b,r,.20,6,5,.5)
        if who=='C':
            r=np.random.default_rng(12); ex+=bolt((ox+288,oy+300),(ox+262,oy+384),r,.34,6,3.4,.3,1)+bolt((ox+258,oy+376),(ox+286,oy+486),r,.30,6,3.4,.4,1)+bolt((ox+270,oy+330),(ox+130,fy-10),r,.2,6,4,.5,1)+bolt((ox+286,oy+318),(ox+430,fy-6),r,.2,6,4,.5,1); m=(ox+int(hx)-44,oy+int(hy)-2); P=[(565,30),(520,12),(562,82)]
            for i,(a,b) in enumerate((((ox+385,oy+34),(ox+452,oy+50)),((ox+455,oy+54),(ox+470,oy+92)),((ox+474,oy+96),(ox+478,oy+170)),((tip[0]+12,tip[1]+4),(ox+366,oy+30)))): ex+=bolt(a,b,r,.24,5,3.2,.4)
        img=draw_bolt(img,ex,.7,wide=12); img=draw_bolt(img,main[:main0],1.,wide=26)
        g=np.exp(-(np.hypot(X-tip[0],Y-tip[1])/60)**2)[...,None]; img=img+g*hexc('b8d880')*.45
    player(img,fx-330,fy-64,15,0,1,.6 if ch else 0)
    img=rain(img,360,1. if ch else .4); save(img,out); return img
if __name__=='__main__':
    scene(sys.argv[1],sys.argv[2],f't_{sys.argv[1]}_{sys.argv[2]}.png')

from eng import *
HEAD=Image.open(REPO+'/content/wizard/staffs/curl/head@2x.png').convert('RGBA')
KING={n:Image.open(f'king/favourite.king.{n}.png').convert('RGBA') for n in ('still','undone','cast')}
SLV=dict(mat='Void',lo=.40,hi=.84)
GOWN=dict(mat='Void',lo=.42,hi=.86,wob=.07)
def player(p,at,row=0,frame=14,look=1,mood='flat',turn=0.):
    p.shadow((at[0],at[1]+13),9,3); p.paste(HEAD.crop((frame*96,row*96,frame*96+96,row*96+96)),at,turn=turn)
    x,y=at[0]-4,at[1]-9
    for d in (-3.1,3.1):
        p.ball((x+d,y),2.9,3.7,colour='14121f'); p.ball((x+d,y),2.3,3.1,colour='f4f1ea'); p.ball((x+d+look*.9,y+.3),1.1,1.3,colour='14121f')
        b={'flat':0,'mad':1.6,'up':-1}[mood]*np.sign(-d); p.line([(x+d-2.6,y-5.2-(b if d<0 else -b)*(.5) ),(x+d+2.6,y-5.2+(b if d<0 else -b)*(.5))],1.1)
def eyes(p,c,r,look=(0,0),white='f4f1ea',mood=0,gap=1.25,lid=0.,brow='Wood',iris=None,wide=1.):
    for d in (-1,1):
        x,y=c[0]+d*r*gap,c[1]; p.ball((x,y),r+.9,r*wide+.9,colour='14121f'); p.ball((x,y),r,r*wide,colour=white)
        if iris: p.ball((x+look[0]*r*.4,y+look[1]*r*.4),r*.62,r*.62,colour=iris)
        p.ball((x+look[0]*r*.42,y+look[1]*r*.42),r*.38,r*.42,colour='14121f'); p.ball((x+look[0]*r*.42-r*.14,y+look[1]*r*.42-r*.18),r*.13,r*.13,colour='f4f1ea')
        if lid: p.ball((x,y),r+.9,r*wide+.9,brow,where=lambda u,v:v<-1+2*lid,seam=False)
        if mood is not None: p.limb([(x-d*r*1.1,y-r*wide-1.5+mood*r*.5),(x+d*r*1.0,y-r*wide-1.5-mood*r*.35)],[r*.34,r*.26],brow)
TIPS=('sun','ice','fork','moon','leaf','eye')
def staff(p,foot,kind,turn=0.,k=1.,awake=0,tag=False,length=104,new=True,look=(0,0),group=True):
    """one of the wizard's new staffs; `awake` 1 opens its eyes, 2 angry"""
    p.push(foot,turn,k)
    if group: p.begin()
    h=-length; W='Wood'
    p.limb([(0,0),(-2.5,h*.35),(2,h*.7),(0,h)],[3.2,3.8,4,4.6],W,grain=1)
    p.limb([(-.5,-3),(0,1)],[4.2,3],'Spark'); p.limb([(-1.4,h*.42),(.6,h*.56)],[5.2,5.2],'Fire' if kind in('ice','leaf') else 'Mana')
    for t in (.40,.58): p.limb([(-5.4,h*t+1),(5.4,h*t-1)],[1.5,1.5],'Spark')
    c=(0,h-13)
    if kind=='sun':
        for i in range(9): a=i*math.tau/9-1.57; p.mass([(c[0]+math.cos(a-.24)*13,c[1]+math.sin(a-.24)*13),(c[0]+math.cos(a+.12)*25,c[1]+math.sin(a+.12)*25),(c[0]+math.cos(a+.24)*13,c[1]+math.sin(a+.24)*13)],'Fire',rim=2,smooth=False)
        p.ball(c,15,15,'Spark')
    elif kind=='ice':
        for i in range(5): a=-1.57+(i-2)*.62; l=(17,24,31,24,17)[i]; p.mass([(c[0]+math.cos(a-.28)*7,c[1]+4+math.sin(a-.28)*7),(c[0]+math.cos(a-.09)*l,c[1]+4+math.sin(a-.09)*l*.86),(c[0]+math.cos(a+.05)*(l+4),c[1]+4+math.sin(a+.05)*(l+4)),(c[0]+math.cos(a+.28)*7,c[1]+4+math.sin(a+.28)*7)],'Ice',rim=3,smooth=False)
        p.ball((0,c[1]+4),13,12,'Ice')
    elif kind=='fork':
        for d in (-1,1): p.limb([(0,h+2),(d*15,h-8),(d*14,h-25),(d*9,h-36)],[5,5,4,1.4],'Oil')
        p.ball((0,h-17),10.6,10.6,'Arc')
    elif kind=='moon':
        p.limb([(c[0]+math.cos(a)*16,c[1]-3+math.sin(a)*17) for a in np.linspace(.9,5.6,9)],[1.5,5,7,8,8,7,5,1.5],'Bone'); p.ball((3,c[1]-3),9.6,9.6,'Void')
    elif kind=='leaf':
        for d in (-1,1): p.mass([(0,h),(d*20,h-10),(d*25,h-30),(d*8,h-22)],'Leaf',rim=3)
        p.mass([(-12,h-4),(-13,h-22),(0,h-42),(13,h-22),(12,h-4),(0,h+3)],'Leaf',rim=5)
    elif kind=='eye': p.ball(c,17,15,'Water'); p.limb([(-17,c[1]),(0,c[1]+15),(17,c[1])],[2,3,2],'Spark')
    e={'sun':(0,c[1]),'ice':(0,c[1]+4),'fork':(0,h-17),'moon':(3,c[1]-3),'leaf':(0,h-16),'eye':c}[kind]
    if awake: eyes(p,e,4.6,look,mood=.9 if awake==2 else -.3)
    else:
        for d in (-1,1): p.limb([(e[0]+d*5.6-3.4,e[1]),(e[0]+d*5.6,e[1]+1.6),(e[0]+d*5.6+3.4,e[1])],[.9,.9,.9],None,colour='14121f')
    if tag:
        p.limb([(4,h+4),(13,h+12)],[.8,.8],None,colour='d4d0e0'); p.mass([(9,h+13),(15,h+9),(26,h+20),(20,h+27)],'Bone',rim=1,smooth=False,lean=.2); p.line([(14,h+15),(20,h+21)],1.1,'Fire0')
    if group: p.end()
    p.pop()
def hand(p,at,turn=0.,k=1.,pose='fist',flip=1):
    """man's hand; its wrist at the origin, reaching to the right"""
    p.push(at,turn,k,flip)
    if pose=='fist':
        p.ball((3,0),6.6,7,'Skin')
        for i in range(4): p.limb([(1,-5.6+i*3.7),(8.4,-6+i*3.7)],[2.4,2.4],'Skin')
    elif pose=='open':
        for i in range(4): p.limb([(4,-3+i*2.4),(16-abs(i-1.3)*1.6,-7+i*4.6)],[2.7,2.0],'Skin')
        p.limb([(1,-3),(6,-11)],[2.7,2.1],'Skin'); p.ball((3,0),7,6.6,'Skin')
    elif pose=='point':
        p.limb([(4,-3),(18,-4)],[2.6,2.0],'Skin'); p.ball((3,0),6.8,6.6,'Skin')
        for i in range(3): p.limb([(3,0+i*2.8),(7.6,0+i*2.8)],[2.1,2.1],'Skin')
    p.pop()
def hat(p,c,turn=0.,k=1.,quill=True):
    """a tall felt hat that sits too low: the brim covers his eyes. (0,0) is the middle of the brim"""
    p.push(c,turn,k)
    p.mass([(-29,-2),(-22,-26),(-14,-45),(-20,-60),(-36,-63),(-47,-55),(-40,-70),(-19,-74),(2,-62),(16,-40),(29,-2)],rim=8,lean=.9,**GOWN)
    p.line([(-13,-45),(-4,-49),(5,-46)],1.4,'Void0'); p.line([(-17,-24),(2,-29),(17,-24)],1.4,'Void0'); p.line([(-2,-58),(-14,-61)],1.2,'Void0')
    if quill:
        p.limb([(20,-8),(31,-30),(47,-46)],[1.2,1,.8],'Bone'); p.mass([(28,-22),(33,-41),(53,-55),(48,-40),(36,-26)],'Bone',rim=2,lean=.5); p.line([(30,-26),(48,-49)],.8,'Bone0')
    p.limb([(-28,-8),(0,-4),(28,-8)],[4.2,4.8,4.2],'Oil'); p.box(-6,-11,7,1,'Spark',rim=2); p.box(-2.6,-7.6,3.6,-2.4,'Oil',rim=.5)
    p.limb([(-58,8),(-34,1),(0,3),(34,1),(59,5)],[2.4,6,7.6,6,2.4],**SLV)
    p.pop()
def head(p,c,mode='hat',look=(0,0),turn=0.,mouth=0,angry=0,beard=1.):
    """c: the middle of the face"""
    p.push(c,turn)
    for d in (-1,1): p.ball((d*21,2),4.6,7,'Skin')
    p.mass([(-20,-16),(0,-25 if mode=='bald' else -18),(20,-16),(21,4),(12,18),(-12,18),(-21,4)],'Skin',rim=7,lean=.7)
    if mode!='hat':
        eyes(p,(0,-3),6.2,look,mood=None,gap=1.3)
        for d in (-1,1):
            a=angry; p.limb([(d*2,-13+a*4),(d*11,-15-a*1),(d*20,-10-a*3)],[3,4.4,2],'Bone')
    if mode=='bald':
        for d in (-1,1): p.mass([(d*17,-12),(d*28,-20),(d*33,-6),(d*30,6),(d*21,10)],'Bone',rim=4)
        p.limb([(-1,-24),(-4,-34),(3,-40)],[1.6,1.3,.8],'Bone'); p.limb([(2,-24),(6,-32),(12,-34)],[1.4,1.2,.8],'Bone')
    # the beard, with the moustache over it, and a big nose
    p.mass([(-22,3),(-27,24),(-21,46*beard),(-12,66*beard),(-3,90*beard),(4,74*beard),(14,64*beard),(23,44*beard),(27,22),(22,3),(10,9),(-10,9)],'Bone',rim=7,lean=.8,lo=.36,hi=.84)
    for x,l in ((-15,42),(-7,62),(2,76),(10,56),(18,36)): p.line([(x,20),(x*.8+2,(l*.6+8)*beard),(x*.45,l*beard)],1.1,'Bone0')
    p.line([(-20,58),(-9,63)],0,'Bone0') if False else None
    if mouth: p.ball((0,16),7*mouth,6*mouth,colour='3d2a2e')
    for d in (-1,1): p.mass([(0,8),(d*14,7),(d*28,17),(d*34,14),(d*29,25),(d*12,20),(0,15)],'Bone',rim=4,lean=.6)
    p.ball((0,4),8,7.4,'Skin')
    p.pop()
def arm(p,sh,hd,bend=(0,14),k=1.):
    m=((sh[0]+hd[0])/2+bend[0],(sh[1]+hd[1])/2+bend[1]); p.limb([sh,m,hd],[10*k,12*k,15*k],**SLV)
    d=np.array(hd,float)-m; d/=np.linalg.norm(d)+1e-6; n=np.array([-d[1],d[0]])*13.6*k; h=np.array(hd,float); p.limb([h-n,h+d*2.4,h+n],[2.6*k,3.6*k,2.6*k],'Bone')
def wizard(p,foot,left=(-46,-62),right=(52,-70),lp='fist',rp='fist',lt=1.6,rt=0.,mode='hat',look=(0,0),lean=0.,held=None,angry=0,mouth=0,hatturn=0.,behind=None,singed=False,turn=0.,step=0,lb=(-8,10),rb=(8,12),shadow=True,extra=None,k=.86):
    """the man himself, about 190 units tall in his hat: dressing gown, striped nightshirt, slippers"""
    if shadow: p.shadow((foot[0],foot[1]-1),50*k,11*k)
    p.push(foot,turn,k); p.begin()
    if behind: behind(p)
    ls,rs=(-24+lean*.8,-112),(26+lean*.8,-112)
    for d in (-1,1): x=d*18+step*d*6; p.mass([(x-13,2),(x-12,-9),(x-3,-13),(x+9,-10),(x+15*1,-3),(x+13,3)],'Skin' if False else 'Fire',rim=4); p.ball((x+4,-9),5.4,4.6,'Bone')
    p.mass([(-15+lean,-116),(15+lean,-116),(22,-60),(28,-8),(0,-5),(-26,-8),(-20,-60)],'Bone',rim=6,lean=.5,smooth=False)
    for i in range(-2,3): p.line([(i*5+lean*.8,-100),(i*7,-50),(i*9.4,-6)],2.2,'Ice0' if False else 'Mana2')
    hem=6*step
    p.mass([(-14+lean,-121),(-31+lean,-114),(-37+lean*.5,-70),(-47-hem,-30),(-54-hem,-6),(-33,-3),(-16,-5),(-13,-40),(-17+lean*.4,-72)],rim=9,lean=.8,**GOWN)
    p.mass([(14+lean,-121),(33+lean,-114),(38+lean*.5,-70),(46+hem,-30),(52+hem,-6),(33,-3),(17,-5),(15,-40),(18+lean*.4,-72)],rim=9,lean=.8,**GOWN)
    for a,b,c in (((-31,-62),(-37,-34),(-41,-8)),((-23,-56),(-26,-30),(-27,-6)),((30,-62),(36,-34),(40,-8)),((23,-54),(26,-30),(27,-6))): p.line([a,b,c],1.5,'Void0')
    for a in ([(-14+lean,-119),(-17+lean*.4,-72),(-13,-40),(-16,-6)],[(14+lean,-119),(18+lean*.4,-72),(15,-40),(17,-6)]): p.limb(a,[3.4,3.4,3.2,3.6],'Spark')
    p.box(24,-34,38,-19,'Fire',rim=2); p.line([(24,-31),(27,-31)],1,'Bone2'); p.line([(35,-23),(39,-23)],1,'Bone2')     # a patch
    if singed:
        for x,y,r in ((-44,-14,8),(40,-10,7),(-34,-88,5)): p.ball((x,y),r,r*.8,'Oil')
    p.limb([(-37+lean*.4,-66),(0,-61),(38+lean*.4,-66)],[3.6,4.2,3.6],'Oil'); p.limb([(3,-62),(9,-46),(6,-32)],[2.4,2.2,2.2],'Oil'); p.limb([(-3,-62),(-8,-50),(-7,-40)],[2.4,2.2,2.2],'Oil')
    for q in ((6,-29),(-7,-37)): p.ball(q,3.6,4.4,'Spark')
    if extra: extra(p)
    head(p,(lean*1.3,-134),mode,look,lean*.004,mouth,angry)
    if mode!='bald': hat(p,(lean*1.45,-149 if mode=='hat' else -160),hatturn+lean*.006)
    if held and held.get('under'): held['draw'](p)
    arm(p,ls,left,lb); hand(p,left,lt,1.05,lp)
    if held and not held.get('under'): held['draw'](p)
    arm(p,rs,right,rb); hand(p,right,rt,1.05,rp)
    p.end(); p.pop()
def wizard_back(p,foot,k=1.,lookside=0,hatturn=0.,arm_r=None,stool=True):
    """sitting with his back to you"""
    p.push(foot,0,k); p.begin()
    if stool:
        for x in (-26,26): p.limb([(x,-28),(x*1.15,2)],[4,3.4],'Wood')
        p.mass([(-36,-34),(36,-34),(38,-25),(-38,-25)],'Wood',rim=2,smooth=False)
    p.mass([(-20,-106),(20,-106),(38,-92),(44,-56),(50,-22),(54,2),(20,6),(-20,6),(-54,2),(-50,-22),(-44,-56),(-38,-92)],rim=11,lean=.9,**GOWN)
    for a in ([(-24,-60),(-30,-30),(-34,2)],[(0,-70),(2,-30),(0,4)],[(25,-60),(30,-30),(36,2)],[(-12,-50),(-15,-20),(-15,4)]): p.line(a,1.6,'Void0')
    p.limb([(-43,-52),(0,-47),(44,-52)],[3.6,4.2,3.6],'Oil')
    for d in (-1,1): p.limb([(d*36,-90),(d*52,-70),(d*40,-52)] if not(arm_r and d>0) else arm_r,[10,13,15],**SLV)
    for d in (-1,1): p.mass([(d*14,-124),(d*27,-126),(d*31,-110),(d*24,-100),(d*12,-104)],'Bone',rim=4)
    p.ball((0,-116),20,16,'Skin'); p.mass([(-20,-124),(20,-124),(22,-110),(10,-101),(-10,-101),(-22,-110)],'Bone',rim=5)
    hat(p,(lookside*4,-126),hatturn,1.,True); p.end(); p.pop()
# ---- the room
def candle(p,at,k=1.,lit=True,power=.9,r=95):
    x,y=at; p.shadow((x,y+1),13*k,4*k); p.push(at,0,k); p.begin(); p.ball((0,-1),12,4,'Bone'); p.mass([(-8,-1),(-7,-30),(7,-31),(8,-1)],'Bone',rim=4,smooth=False); p.limb([(-6,-29),(-7,-18)],[2.2,2],'Bone'); p.limb([(5,-30),(6,-12)],[2.2,2.4],'Bone'); p.limb([(0,-31),(0,-35)],[.8,.8],None,colour='14121f')
    p.end(); p.pop()
    if lit: flame(p,(x,y-34*k),k); p.light((x,y-20*k),r,'ffa23c',power)
    else: p.smoke((x+2,y-46*k),6*k,5,int(x),'Stone',.6)
def flame(p,at,k=1.,lean=0.):
    x,y=at
    for z,c in ((1,'e0592f'),(.66,'ffa23c'),(.34,'fff3a6')):
        P=p.px(curve([(x-4.4*z*k,y-2*k),(x-3*z*k,y-8*z*k),(x+lean*z,y-18*z*k),(x+3.4*z*k,y-8*z*k),(x+4.4*z*k,y-2*k),(x,y+2*k)],True)); im=Image.new('L',(p.W,p.H)); ImageDraw.Draw(im).polygon([tuple(map(float,q)) for q in P],fill=1); m=np.asarray(im)>0; p.img[m]=hx(c)
        if z==1: p.add(m,'ffa23c',.8,7)
def room(p,desk=True,stand=5,carpet=True,holeat=(320,248),holer=36,bed=True,shelves=True,dark=False,seed=1):
    """the wizard's room, 640 x 360 units: about 20 x 11 cells"""
    rng=np.random.default_rng(seed); x=p.X/p.S+p.c[0]; y=p.Y/p.S+p.c[1]
    # boards
    row=np.floor(y/17).astype(int); off=(row*97%150); col=np.floor((x+off)/150).astype(int); h=((row*73856093)^(col*19349663))%7
    W=PAL['Wood']; O=PAL['Oil']; base=np.where((h%3==0)[...,None],W[0]*1.18,np.where((h%3==1)[...,None],W[0]*1.35,(W[0]*.55+O[1]*.7)))
    gr=np.sin(y*2.2+np.sin(x*.05+h)*2.4+h)*np.sin(x*.021+h*2)>.72; base=np.where(gr[...,None],base*.86,base)
    base=np.where(((y%17)<1)[...,None]|(((x+off)%150)<1)[...,None],OUT*1.1,base); p.img[:]=base
    if carpet:
        c=np.array([320,250]); qx=np.abs(x-c[0]); qy=np.abs(y-c[1]); def_r=26; hw,hh=196,100
        d=np.hypot(np.maximum(qx-hw+def_r,0),np.maximum(qy-hh+def_r,0))-def_r+np.minimum(np.maximum(qx-hw+def_r,qy-hh+def_r),0); m=d<0
        F=PAL['Fire'][0]; wv=((np.floor(x*1)+np.floor(y*1)*3)%4==0); red=np.where(wv[...,None],F*.62,F*.74); p.img=np.where(m[...,None],red,p.img)
        for a,b,cc in ((-1.4,0,OUT),(-7,-5,PAL['Spark'][0]*.95),(-13,-12,PAL['Spark'][0]*.8)): q=(d>a)&(d<b); p.img[q]=cc
        dia=(np.abs(((x-320+22)%44)-22)+np.abs(((y-250+22)%44)-22)); q=(d<-20)&(dia<4.4); p.img[q]=PAL['Spark'][0]*.72; q=(d<-20)&(np.abs(dia-20)<.7); p.img[q]=F*.95
        fr=(qx<hw+7)&(qx>hw)&(qy<hh-8)&((np.floor(y)%4)<2); p.img[fr]=PAL['Bone'][0]*.8
    if holeat:
        hx_,hy=holeat; a=np.arctan2(y-hy,x-hx_); r=np.hypot(x-hx_,(y-hy)); R=holer*(1+.07*np.sin(a*5+1)+.05*np.sin(a*9+2)); 
        p.img[r<R+5]=W[1]*.62; p.img[(r<R+5)&(np.sin(a*26)>.7)]=W[0]*.6; p.img[r<R]=OUT*.55; inn=(r<R)&(np.hypot(x-hx_,y-hy-9)>R*.98); p.img[inn]=PAL['Stone'][0]*1.15; p.img[inn&((y-hy+R)%7<1)]=OUT
        st=(r<R*.8)&(((np.floor(x*2).astype(int)*7919+np.floor(y*2).astype(int)*104729)%997)<3); p.img[st]=PAL['Ice'][1]*.8
    # the wall
    wl=y<56; b=(np.floor(y/9)).astype(int); bx=(x+(b%2)*11)%22; S=PAL['Stone']; q=S[0]*1.12; w=np.broadcast_to(q,p.img.shape).copy(); hh=((b*31)^(np.floor((x+(b%2)*11)/22).astype(int)*17))%5; w[hh==0]=S[0]*1.3; w[(y%9<1)|(bx<1)]=OUT*1.1; w[(y>49)]=S[1]*.8; w[(y>49)&(y<50.4)]=S[2]*.8; w[y>55]=OUT; p.img[wl]=w[wl]
    for wx in (60,215,425,580):
        q=(np.abs(x-wx)<20)&(y<44)&(y>-1); p.img[q]=S[1]*.75; q=(np.abs(x-wx)<16.5)&(y<40); p.img[q]=PAL['Mana'][0]*1.1; q&=(((x-wx+y)%23)<5); p.img[q]=PAL['Mana'][1]*.75; q=(np.abs(x-wx)<16.5)&(y<40)&((np.abs(x-wx)<1)|(np.abs(y-20)<1)); p.img[q]=OUT*1.2
    for bx0 in (140,320,500): 
        P=[(bx0-12,-2),(bx0+12,-2),(bx0+12,30),(bx0,40),(bx0-12,30)]; p.mass(P,'Fire',rim=2,smooth=False,lean=.2,lo=.7,hi=1.2); p.limb([(bx0-12,30),(bx0,40),(bx0+12,30)],[1.4,1.4],'Spark',smooth=False)
    if shelves:
        for sx in (34,96):
            p.shadow((sx,86),32,5); p.begin(); p.box(sx-28,16,sx+28,86,'Wood',rim=2)
            for j in range(3):
                yy=22+j*21; p.mass([(sx-25,yy),(sx+25,yy),(sx+25,yy+16),(sx-25,yy+16)],'Oil',rim=.1,smooth=False,lo=9,hi=10,wob=0); xx=sx-24
                while xx<sx+20: ww=rng.uniform(3.4,6); hh2=rng.uniform(11,16); p.box(xx,yy+16-hh2,xx+ww,yy+16,rng.choice(['Fire','Water','Void','Bone','Leaf','Oil']),rim=1); xx+=ww+.3
            p.end()
    if bed:
        p.shadow((590,128),30,5); p.begin(); p.box(562,58,618,74,'Wood',rim=2); p.mass([(565,70),(615,70),(615,124),(565,124)],'Fire',rim=5,smooth=False); p.box(565,86,615,92,'Spark',rim=1); p.mass([(569,68),(611,68),(612,82),(568,82)],'Bone',rim=4,smooth=False); p.box(562,120,618,130,'Wood',rim=2); p.end()
    if stand is not None:
        x0=166; p.shadow((x0+34,96),46,5)
        for i in range(stand): staff(p,(x0+6+i*14,86),TIPS[i%6],(i-2)*.05,.52,tag=True)
        p.begin(); p.box(x0-10,72,x0+78,78,'Wood',rim=1.4); p.box(x0-12,84,x0+80,94,'Wood',rim=2); p.end()
        sg=(x0+34,89.5)
    if desk: desk_(p,(374,96))
def desk_(p,at):
    x,y=at; p.shadow((x,y+2),58,6); p.begin()
    for d in (-46,46): p.box(x+d-5,y-22,x+d+5,y,'Wood',rim=2)
    p.box(x-56,y-38,x+56,y-20,'Wood',rim=2); p.box(x-58,y-42,x+58,y-34,'Wood',rim=2,lo=-1,hi=.5)
    p.mass([(x-20,y-43),(x+8,y-45),(x+12,y-36),(x-18,y-35)],'Bone',rim=1,smooth=False)
    for i in range(3): p.line([(x-14,y-42+i*2),(x+4,y-43+i*2)],.6,'Bone0')
    for i,m in enumerate(('Fire','Water','Oil')): p.box(x+28+i*7,y-58+i*2,x+34+i*7,y-38,m,rim=1)
    p.ball((x-40,y-43),6,6,'Mana'); p.limb([(x-39,y-47),(x-31,y-64)],[1,.8],'Bone'); p.end()
def bar(im,name,full,note='',W=520):
    d=ImageDraw.Draw(im); x=(im.width-W)//2; d.rectangle([x,0,x+W,46],fill=(15,14,24)); d.rectangle([x,0,x+W,2],fill=(224,89,47)); f=FR(16); w=d.textlength(name,f); d.text(((im.width-w)/2,6),name,font=f,fill=(244,241,234)); d.rectangle([x+14,29,x+W-14,36],fill=(43,40,64)); d.rectangle([x+14,29,x+14+int((W-28)*full),36],fill=(224,89,47)); d.text((x+14,9),'BOSS',font=FR(9),fill=(163,159,184)); d.text((x+W-50,8),f'{int(full*100)}%',font=FR(12),fill=(244,241,234)); return im
def say(im,at,text,size=15,tail=None,fill=(244,241,234)):
    d=ImageDraw.Draw(im); f=FB(size); ls=text.split('\n'); w=max(d.textlength(t,f) for t in ls); h=len(ls)*(size+5); x,y=at; x=min(max(6,x-w/2),im.width-w-20); d.rectangle([x-9,y-7,x+w+9,y+h+5],fill=(20,18,31)); d.rectangle([x-7,y-5,x+w+7,y+h+3],fill=fill)
    if tail:
        tx,ty=tail; bx=min(max(x+8,tx),x+w-8); up=ty<y; e=y-7 if up else y+h+5; g=2 if up else -2; d.polygon([(bx-8,e+g),(bx+8,e+g),(tx,ty)],fill=(20,18,31)); d.polygon([(bx-4,e+2*g),(bx+4,e+2*g),(tx,ty+(5 if up else -5))],fill=fill)
    for i,t in enumerate(ls): d.text((x,y+i*(size+5)-1),t,font=f,fill=(20,18,31))
    return im

BIG=dict(mat='Void',lo=.42,hi=.86,wob=0)
def ghand(p,at,turn=0.,k=1.,pose='flat',flip=1,group=True):
    """a giant's hand, about 110 units wide; the wrist at the origin, the fingers downwards (+y)"""
    p.push(at,turn,k,flip)
    if group: p.begin()
    F=[(-31,34,-46,82,9),(-11,40,-15,98,10),(10,40,16,97,10),(30,35,44,80,8.6)]
    if pose=='flat':
        p.limb([(-34,14),(-58,28),(-66,50)],[12,10.6,9],'Skin'); p.ball((-66.6,55),5.4,5.6,'Bone')
        for a,b,c,d,r in F: p.limb([(a,b),((a+c)/2+(c-a)*.12,(b+d)/2),(c,d)],[r+2,r+.8,r],'Skin'); p.ball((c+(c-a)*.04,d+4),r*.6,r*.56,'Bone'); p.line([(a+(c-a)*.5-r*.6,b+(d-b)*.5),(a+(c-a)*.5+r*.6,b+(d-b)*.5)],1.2,'Skin0')
        p.mass([(-30,-10),(30,-10),(41,16),(38,42),(0,50),(-36,42),(-42,18)],'Skin',rim=14,lean=.7,wob=.05)
        for a,b,c,d,r in F: p.line([(a*.5,8),(a*.8,b-6)],1.4,'Skin0'); p.line([(a-6,b+2),(a,b-3),(a+6,b+2)],1.4,'Skin0')
    elif pose=='fist':
        p.mass([(-32,-10),(32,-10),(46,14),(46,44),(24,60),(-24,60),(-46,44),(-46,14)],'Skin',rim=16,lean=.7,wob=.05)
        for i in range(4): p.limb([(-33+i*22,34),(-34+i*22.6,56)],[12.4,11],'Skin'); p.line([(-39+i*22,32),(-33+i*22,28),(-27+i*22,32)],1.4,'Skin0')
        p.limb([(-44,22),(-34,56),(-4,64)],[11,11,9.6],'Skin'); p.ball((2,65),5.6,5,'Bone')
    elif pose=='pen':     # holds a staff between thumb and two fingers; the staff passes (0,62)
        for a,b,c,d,r in F[2:]: p.limb([(a,b-6),(a+16,b+14),(a+2,b+24)],[r+2,r+1,r],'Skin')
        p.mass([(-30,-10),(30,-10),(40,16),(34,40),(0,46),(-34,40),(-40,18)],'Skin',rim=14,lean=.7,wob=.05)
    elif pose=='penfront':
        p.limb([(-34,14),(-30,44),(-6,64)],[12,11,9],'Skin'); p.ball((-1,67),5.4,4.6,'Bone')
        p.limb([(-6,34),(6,52),(8,72)],[11,10.4,9],'Skin'); p.ball((9,76),5.2,5,'Bone')
    elif pose=='flick':
        for a,b,c,d,r in F[2:]: p.limb([(a,b-4),(a+4,b+20),(a-6,b+22)],[r+2,r+1,r],'Skin')
        p.limb([(-12,38),(-12,72),(-6,104)],[11.6,10.6,9.6],'Skin'); p.ball((-5,109),5.6,5.4,'Bone')
        p.mass([(-30,-10),(30,-10),(41,16),(36,42),(0,48),(-36,42),(-42,18)],'Skin',rim=14,lean=.7,wob=.05)
        p.limb([(-34,14),(-46,40),(-28,60)],[12,11,9.6],'Skin'); p.ball((-23,62),5,5,'Bone')
        for a,b,c,d,r in F: p.line([(a*.5,8),(a*.8,b-8)],1.4,'Skin0')
    if group: p.end()
    p.pop()
def sleeve(p,sh,wr,bend,r=(46,50,58)):
    m=((sh[0]+wr[0])/2+bend[0],(sh[1]+wr[1])/2+bend[1]); p.begin(); p.limb([sh,m,wr],list(r),**SLV); d=np.array(wr,float)-m; d/=np.linalg.norm(d); n=np.array([-d[1],d[0]])*(r[-1]-3); w=np.array(wr,float); p.limb([w-n,w+d*9,w+n],[7,10,7],'Bone')
    for t in (-.45,.1,.55): a=np.array(sh,float)+n*t; b=w+n*t-d*14; p.line([a,(a+b)/2+np.array(bend)*.6,b],2,'Void0')
    p.end()
def giant(p,face=(320,86),left=(150,190),right=(490,180),lpose='flat',rpose='flat',lt=0.,rt=0.,mode='lift',look=(0,.8),angry=0,mouth=0,held=None,hatturn=0.,beard=.72,hands=True,k=2.05,drop=True):
    """down on his knees, looking for what moved: hat, beard, two sleeves and two hands over the room's top edge"""
    fx,fy=face
    m=(p.X/p.S+p.c[0]); q=(p.Y/p.S+p.c[1]); sh=np.clip(1-np.hypot((m-fx)/300,(q-fy-10)/150),0,1); p.img=np.clip(p.img+p.glow,0,255); p.glow[:]=0; p.img*=(1-.5*drop*np.minimum(sh*2.4,1))[...,None]
    p.begin(); p.mass([(fx-190,-60),(fx+190,-60),(fx+205,-10),(fx+150,54),(fx+70,84),(fx-70,84),(fx-150,54),(fx-205,-10)],rim=40,lean=.8,**BIG)
    for d in (-1,1): p.limb([(fx+d*40,-30),(fx+d*52,30),(fx+d*34,86)],[9,9,8],'Spark')
    p.end()
    if hands: sleeve(p,(fx-168,-14),(left[0]-math.sin(lt)*-6,left[1]-4),(-26,-16)); sleeve(p,(fx+168,-14),(right[0],right[1]-4),(26,-16))
    p.begin(); p.push((fx,fy),0,k); head(p,(0,0),mode,look,0,mouth,angry,beard); p.pop()
    if mode!='bald': hat(p,(fx,fy-(15 if mode=='hat' else 26)*k),hatturn,k*1.05)
    p.end()
    if hands:
        ghand(p,left,lt,1.,lpose)
        if held: ghand(p,right,rt,1.,'pen',-1); held(p); ghand(p,right,rt,1.,'penfront',-1)
        else: ghand(p,right,rt,1.,rpose,-1)
def shadowman(p,feet,length,width=1.,sway=0.,draw=None,alpha=.86,eyescale=1.,edge='4a1450',look=(0,.6),eyes_=True,tint='0c0a16',glow=1.,eyeat=(134,14)):
    """his shadow, flat on the floor and pointing down the room: his own outline, laid over"""
    q=Pic(300,320,1.,-150,-262); (draw or (lambda z:wizard(z,(0,0),shadow=False,k=1.)))(q); M=q.a; H=250.
    x=p.X/p.S+p.c[0]; y=p.Y/p.S+p.c[1]; v=(y-feet[1])/length; w=width*(1+.55*np.clip(v,0,2)); u=(x-feet[0]-sway*np.clip(v,0,9)**1.4)/w
    sx=(u+150).astype(int); sy=(262-v*200).astype(int); ok=(sx>=0)&(sx<300)&(sy>=0)&(sy<320)&(v>=-.05); m=np.zeros(x.shape,bool); m[ok]=M[sy[ok],sx[ok]]
    m=nd.binary_closing(m,iterations=2)
    p.img[m]=p.img[m]*(1-alpha)+hx(tint)*alpha; e=nd.binary_dilation(m,iterations=max(1,round(p.S*.8)))&~m; p.img[e]=p.img[e]*.3+hx(edge)*.7; ed=m&~nd.binary_erosion(m,iterations=max(1,round(p.S))); p.img[ed]=hx('a0309a')*.8; p.add(ed,'a0309a',.28*glow,5)
    if eyes_:
        vv=eyeat[0]/200; W=width*(1+.55*vv); cx=feet[0]+sway*vv**1.4; cy=feet[1]+vv*length
        for d in (-1,1): shadoweye(p,(cx+d*eyeat[1]*W,cy),9*W*eyescale,look,-d)
    return m
def shadoweye(p,c,r,look=(0,0),side=0,colour='e08ad8'):
    P=p.px([c])[0]; k=p.k(); u=(p.X-P[0])/(r*k); v=(p.Y-P[1])/(r*.66*k); m=(u*u+v*v<=1)&(v+0*u>-.55+side*u*.5); p.img[m]=hx('f4f1ea'); q=(u*u+v*v<=1)&(v+0*u>-.55+side*u*.5)&(u*u+v*v>.62); p.img[q]=hx(colour); p.add(m,colour,.75,min(7,r*.35)); a=np.hypot(u-look[0]*.4,(v-look[1]*.3)*.66)<.33; p.img[a&m]=hx('14121f'); p.glow[a&m]=0
def impact(p,c,r,seed,n=30,mat='Bone'):
    rng=np.random.default_rng(seed)
    for i in range(13):
        a=i*math.tau/13+rng.uniform(-.15,.15); l=r*rng.uniform(.6,1.05); q=[(c[0]+math.cos(a+rng.uniform(-.12,.12))*l*t,c[1]+math.sin(a+rng.uniform(-.12,.12))*l*t) for t in (.3,.6,.85,1)]; p.line(q,1.5,OUT,False)
    p.smoke(c,r*.95,26,seed,'Bone',.55,.8,.24); p.sparks(c,r*1.35,n,'Spark',seed+1)
def finish(p,seed=3,n=120,amb='a894bc',lights=((258,72),(470,72),(70,310),(570,310)),power=.75,extra=()):
    p.ambient(amb)
    for c in lights: p.light(c,130,'ffa23c',power)
    for c,r,col,w in extra: p.light(c,r,col,w)
    p.shade()

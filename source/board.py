import sys,json; sys.path.insert(0,'/tmp/claude-0/s/653360917100/scratchpad/sb')
from art import *
from PIL import ImageFilter, ImageDraw
D='/tmp/claude-0/s/653360917100/scratchpad/'; R='/home/user/spellmerge/'
W,H=1280,720
def L(p): return Image.open(p).convert('RGBA')
plate={k+n:L(D+f'sb/room_{k}_{n}.png') for k in 'abc' for n in('four','none')}
EY=L(D+'sb/eyes.png'); BR=L(D+'sb/brows.png'); HEAD=L(R+'content/wizard/staffs/curl/head@2x.png')
OPEN=L(D+'ref/king_open@2x.png'); SHUT=L(D+'ref/king_shut@2x.png'); KEEP=L(R+'content/props/runekeeper/smoulder@2x.png')
FJ=json.load(open(R+'art/ui/fonts/text.json')); FS=L(R+'art/ui/fonts/text.png')
AT=[(330,330),(300,285),(395,362),(350,250)]
CAM=dict(a=(500,214),b=(400,270),c=(432,290))
def scr(k,p): return (640+(p[0]-CAM[k][0])*2,360+(p[1]-CAM[k][1])*2)
def text(im,s,x,y,size=12,col=(244,241,234),a=1.0,centre=True):
    f=min(FJ['faces'],key=lambda f:abs(f['size']-size)); g=f['glyphs']; ch=FJ['chars']; pad=FJ['pad']; hh=f['cell_height']
    w=sum(g[ch.index(c)][3]+f['gap'] for c in s); X=x-w/2 if centre else x
    for c in s:
        gx,gy,cw,adv=g[ch.index(c)]
        for row,colr in ((1,(20,18,31)),(0,col)):
            m=FS.crop((gx,f['top']+gy+row*hh_row(f),gx+cw,f['top']+gy+row*hh_row(f)+hh)).split()[3].point(lambda v:int(v*a))
            im.paste(Image.new('RGBA',m.size,tuple(colr)+(255,)),(int(X)-pad,int(y)),m)
        X+=adv+f['gap']
def hh_row(f): return f['cell_height']
def arr(im): return np.asarray(im.convert('RGB')).astype(float)
def back(a): return Image.fromarray(np.clip(a,0,255).astype(np.uint8),'RGB').convert('RGBA')
yy,xx=np.mgrid[0:H,0:W].astype(float)
def glow(x,y,r,p=1.6,sx=1.0): return np.clip(1-np.hypot((xx-x)/sx,yy-y)/r,0,1)**p
def light(im,amb,lamps):
    """amb (r,g,b) + lamps [(x,y,r,(rgb))]"""
    m=np.ones((H,W,3))*np.array(amb)
    for x,y,r,c in lamps: m+=glow(x,y,r)[...,None]*np.array(c)
    return back(arr(im)*m)
def dark(im,mask,a,col=(10,5,16)):
    m=mask[...,None]*a; return back(arr(im)*(1-m)+np.array(col)*m)
def alpha(im): return np.asarray(im.split()[3]).astype(float)/255
def put(im,o,x,y): im.alpha_composite(o,(max(0,int(x)),max(0,int(y))),(max(0,-int(x)),max(0,-int(y)))) if x<W and y<H else None
def canvas(): return Image.new('RGBA',(W,H),(0,0,0,0))
def eyes(im,x,y,col,row=0,k=1,brow=None):
    e=big(EY.crop((col*32,row*16,col*32+20,row*16+16)),k); put(im,e,x-10*k,y-7*k)
    if brow is not None:
        b=big(BR.crop((brow*32,0,brow*32+20,16)),k); put(im,b,x-10*k,y-13*k)
def epx(im):
    a=np.asarray(im).astype(np.int64); v=(a[...,0]<<24)|(a[...,1]<<16)|(a[...,2]<<8)|a[...,3]; v=np.where(a[...,3]<128,0,v)
    q=np.pad(v,1,mode='edge'); P=q[1:-1,1:-1];A=q[:-2,1:-1];B=q[1:-1,2:];C=q[1:-1,:-2];Dd=q[2:,1:-1]
    o=np.repeat(np.repeat(P,2,0),2,1)
    o[::2,::2]=np.where((C==A)&(C!=Dd)&(A!=B),A,P); o[::2,1::2]=np.where((A==B)&(A!=C)&(B!=Dd),B,P)
    o[1::2,::2]=np.where((Dd==C)&(Dd!=B)&(C!=A),C,P); o[1::2,1::2]=np.where((B==Dd)&(B!=A)&(Dd!=C),B,P)
    return Image.fromarray(np.stack([(o>>24)&255,(o>>16)&255,(o>>8)&255,o&255],-1).astype(np.uint8),'RGBA')
def big(im,k):
    w,h=im.size
    while im.width<w*k: im=epx(im)
    return im if im.width==w*k else im.resize((w*k,h*k),Image.LANCZOS)
def staff(seat,frame,k,rot=0):
    fr=HEAD.crop((frame*96,seat*96,frame*96+96,seat*96+96)); fr=big(fr,k)
    return fr.rotate(rot,Image.NEAREST) if rot else fr
def lookup(im,k,seats=(0,1,2,3),col=2,brow=4,row=0):
    for s in seats:
        x,y=scr(k,AT[s]); eyes(im,x+0,y-37,col,row,1,brow)
def without(k,seats):
    im=plate[k+'four'].copy()
    for s in seats:
        x,y=map(int,scr(k,AT[s])); b=(x-34,y-62,x+34,y+66); im.paste(plate[k+'none'].crop(b),(b[0],b[1]))
    return im
def chevrons(im,k,seats=(0,1,2,3)):
    for s in seats:
        x,y=map(int,scr(k,AT[s])); b=(x-14,y+24,x+16,y+64); im.paste(plate[k+'none'].crop(b),(b[0],b[1]))
    return im
def king(rot,img=OPEN,k=1.0,tone=1.0):
    im=img.resize((int(220*k),int(440*k)),Image.NEAREST if k>=1 else Image.LANCZOS)
    im=im.rotate(rot,Image.NEAREST if k>=1 else Image.BICUBIC,expand=True)
    a=np.asarray(im).astype(float); a[...,:3]*=tone if np.ndim(tone)==0 else np.array(tone); return Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA')
def handpic(at,turn,k,to,pose,between=None,mirror=False,tone=(1,.95,.9)):
    sh=Sheet(W,H)
    if mirror: hand(sh,(W-at[0],at[1]),turn,k,(W-to[0],to[1]),pose,between)
    else: hand(sh,at,turn,k,to,pose,between)
    im=img(sh)
    if mirror: im=im.transpose(Image.FLIP_LEFT_RIGHT)
    a=np.asarray(im).astype(float); a[...,:3]*=np.array(tone); return Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA')
def shade(o,dx,dy,blur,k=1.0):
    al=Image.fromarray((alpha(o)*255).astype(np.uint8)); 
    if k!=1: al=al.resize((int(W*k),int(H*k)))
    c=Image.new('L',(W,H),0); c.paste(al,(int(dx),int(dy))); return np.asarray(c.filter(ImageFilter.GaussianBlur(blur))).astype(float)/255
def dust(im,x,y,n,rx,ry,seed=1,col=(214,190,160),a=.7):
    d=np.random.default_rng(seed); o=canvas(); dr=ImageDraw.Draw(o)
    for i in range(n):
        t=d.random()*6.28; r=d.random()**.5; s=int(d.integers(1,4)); px,py=x+np.cos(t)*rx*r,y+np.sin(t)*ry*r
        dr.rectangle([px,py,px+s,py+s],fill=col+(int(255*a*(1-r*.7)),))
    im.alpha_composite(o)
WARM=(1.0,.72,.42)
def vig(im,a=.55): return back(arr(im)*(1-a*np.clip((np.hypot((xx-640)/760,(yy-360)/470)-.45)/.75,0,1)**1.3)[...,None]) if False else back(arr(im)*(1-a*np.clip((np.hypot((xx-640)/760,(yy-360)/470)-.45)/.75,0,1)**1.3)[...,None])

LIE=(604,306) # world, where it lies
def lying(im,k,rot=96,img_=OPEN,tone=1.0,d=(0,0),sh=.5):
    o=king(rot,img_,1.0,tone); x,y=scr(k,LIE); x+=d[0];y+=d[1]
    c=canvas(); put(c,o,x-o.width/2,y-o.height/2)
    im=dark(im,shade(c,4,9,4),sh); im.alpha_composite(c); return im,c
def p1():
    im=chevrons(plate['afour'].copy(),'a')
    im,_=lying(im,'a',tone=(.98,.93,.9)); 
    x,y=scr('a',LIE); dust(im,x,y+20,240,250,70,3)
    im=light(im,(.72,.66,.70),[(890,130,520,(.5,.36,.2)),(x,y,420,(.3,.22,.14))])
    for s,c in ((0,5),(1,5),(2,2),(3,5)):
        X,Y=scr('a',AT[s]); eyes(im,X,Y-37,c,0,1,None)
    return vig(im)
def p2():
    im=chevrons(plate['bfour'].copy(),'b'); im,_=lying(im,'b',tone=(.95,.9,.9),d=(0,0))
    im=light(im,(.62,.55,.62),[(1130,60,760,(.75,.5,.28))])
    h=handpic((560,300),.78,1.8,(1156,84,60),FEEL)
    im=dark(im,shade(h,0,0,7),.80)
    lookup(im,'b',col=2,brow=4)
    return vig(im,.45)
def p3():
    im=chevrons(plate['bfour'].copy(),'b'); im,_=lying(im,'b',tone=(.9,.84,.86),d=(0,0))
    im=light(im,(.56,.48,.56),[(1130,60,700,(.7,.46,.26))])
    h=handpic((560,262),.80,1.62,(1156,84,30),FEEL)
    im=dark(im,shade(h,-26,46,9),.78)
    lookup(im,'b',(0,1,2,3),2,4)
    im.alpha_composite(h)
    for (x,y) in ((160,330),(265,480),(395,555),(530,540)): dust(im,x,y+8,46,46,16,int(x),a=.8)
    return vig(im,.42)
def p4():
    im=chevrons(plate['bfour'].copy(),'b'); im,_=lying(im,'b',96,tone=(1.0,.96,.92))
    im=light(im,(.6,.52,.58),[(1130,60,700,(.6,.4,.24)),(860,560,420,(.45,.34,.18))])
    h=handpic((1046,262),.10,1.12,(1156,84,30),FEEL)
    im=dark(im,shade(h,-22,34,8),.7); lookup(im,'b',(0,1,2,3),5,None)
    im.alpha_composite(h); return vig(im,.42)
def held(im_,seat,x,y,k,col=1,brow=4,rot=0,frame=12,down=.5):
    """hangs from (x,y) by the top of its curl"""
    st_=staff(seat,frame,k,rot); put(im_,st_,x-st_.width/2+6*k,y-st_.height/2+24*k-4); eyes(im_,x+1*k,y+15*k,col,0,k,brow)
def p5():
    im=chevrons(without('b',(0,)),'b',(1,2,3)); im,_=lying(im,'b',88,tone=(.85,.8,.84),d=(0,0))
    im=light(im,(.50,.42,.52),[(1130,60,680,(.6,.4,.24)),(500,400,330,(.5,.36,.22))])
    pz=pinch(); at=(585,235); k=1.35; tip=T((-66,58),at,.72,k)
    st=canvas(); held(st,0,tip[0],tip[1],2,2,4)
    def bt(sh):
        a=np.asarray(st).astype(float); m=a[...,3]>0; sh.pixels[m]=a[m]
    h=handpic(at,.72,k,(1156,84,30),pz,bt)
    im=dark(im,shade(h,-20,66,9),.78); lookup(im,'b',(1,2,3),2,4)
    im.alpha_composite(h); dust(im,tip[0],tip[1]+150,70,60,14,8,a=.8)
    return vig(im,.45)
def world(n='four'):
    o=np.zeros((1088,1728,3))+np.array((14,11,20))
    for k in 'bca':
        x,y=int(CAM[k][0]*2-640),int(CAM[k][1]*2-360); a=arr(plate[k+n]); h=a.shape
        x0,y0=max(x,0),max(y,0); o[y0:min(y+720,1088),x0:min(x+1280,1728)]=a[y0-y:min(y+720,1088)-y,x0-x:min(x+1280,1728)-x]
    return back2(o)
def back2(o): return Image.fromarray(o.clip(0,255).astype(np.uint8),'RGB').convert('RGBA')
PW={n:L(D+f'sb/room_w_{n}.png') for n in('four','none')}
def ws(p): return (640+(p[0]-440)*1.6,360+(p[1]-250)*1.6)
def clean(im):
    x,y=map(int,ws((548,300))); p=im.crop((x-18,y-150,x+92,y-60)); m=Image.new('L',(110,90),0); ImageDraw.Draw(m).ellipse([10,8,100,82],fill=255); im.paste(p,(x-46,y-42),m.filter(ImageFilter.GaussianBlur(6)))
def high(seats=(1,2,3),showking=True):
    im=PW['four'].copy()
    for s_ in range(4):
        x,y=map(int,ws(AT[s_])); b=(x-28,y-52,x+28,y+56) if s_ not in seats else (x-12,y+18,x+14,y+54); im.paste(PW['none'].crop(b),b[:2])
    clean(im)
    for s_ in seats:
        x,y=ws(AT[s_]); e=EY.crop((32,0,52,16)); im.alpha_composite(e.resize((17,14),Image.LANCZOS),(int(x-8),int(y-36))); im.alpha_composite(BR.crop((128,0,148,16)).resize((17,14),Image.LANCZOS),(int(x-8),int(y-41)))
    if showking:
        o=king(96,OPEN,.8); x,y=ws(LIE); im.alpha_composite(o,(int(x-o.width/2),int(y-o.height/2)))
    return im
def robe_wall(sh,edge,seed=0):
    """His robe, a wall of it, from `edge(y)` to the right"""
    x,y=sh.xx,sh.yy; e=edge(y); d=e-x; ins=d<0
    u=(x-e); fold=np.sin(u/34+np.sin(y/190)*1.1)*.5+np.sin(u/83+y/400+1)*.45-u/900
    sh.put((d>=0)&(d<3),INK); sh.put(ins,shades(fold*.62+.34+(d>-7)*.5,NIGHT,(-.12,.24,.68,1.05)))
    return ins
def p6():
    im=high(); im=back(arr(im)*np.array((.62,.52,.62))); 
    im=back(np.asarray(im.convert('RGB').filter(ImageFilter.GaussianBlur(.6))).astype(float))
    im=light(im,(.52,.46,.60),[(470,470,430,(.55,.42,.3)),(960,40,620,(.35,.22,.12))])
    sh=Sheet(W,H); robe_wall(sh,lambda y:930+34*np.sin(y/150)-(y-300)*.22)
    # his beard hangs in from the top
    b=polygon(sh.xx,sh.yy,[(1010,-10),(1230,-10),(1205,150),(1160,300),(1112,415),(1080,300),(1035,150)])
    sh.put((b>=0)&(b<3),INK); sh.put(b<0,shades(np.sin((sh.xx+np.sin(sh.yy/60)*14)/8.5)*.36+np.sin(sh.xx/31+sh.yy/140)*.2+.55-(sh.xx-1110)/300,BEARD,(.2,.5,.9)))
    r=img(sh); im=dark(im,shade(r,-46,20,24),.6); im.alpha_composite(r)
    pz=pinch(); at=(560,215); k=1.6; tip=T((-66,58),at,.62,k); st=canvas(); held(st,0,tip[0],tip[1],4,7,4,-7)
    def bt(s):
        a=np.asarray(st).astype(float); m=a[...,3]>0; s.pixels[m]=a[m]
    h=handpic(at,.62,k,(1330,-190),pz,bt)
    im=dark(im,shade(h,150,60,26),.30); im.alpha_composite(h)
    im=back(arr(im)*(1-.0)+glow(430,330,360,2)[...,None]*np.array((46,30,14)))
    return vig(im,.6)
def face(openness=1.0):
    sh=Sheet(W,H); x0=770; xx_,yy_=sh.xx-x0,sh.yy
    # shoulders
    d=polygon(sh.xx,yy_,[(300,720),(360,560),(520,430),(660,380),(900,380),(1050,430),(1200,560),(1290,720)]); u=xx_
    sh.put((d>=0)&(d<4),INK); sh.put(d<0,shades(np.sin(u/33+yy_/230)*.4+np.sin(u/90)*.35+.12-u/900+(d>-9)*.4*(u<0),NIGHT,(-.1,.28,.7,1.1)))
    # head
    hd=union([oval(sh.xx,yy_,x0,250,168,190),oval(sh.xx,yy_,x0,330,150,120)],10)
    h=rounded(hd,120,95)
    def bump(x,y,rx,ry,a): return a*np.exp(-((xx_-x)/rx)**2-((yy_-y)/ry)**2)
    h=h+bump(-70,205,64,17,26)+bump(70,205,64,17,26) # brow ridge
    h+=bump(-68,262,42,24,-20)+bump(68,262,42,24,-20) # sockets
    h+=bump(-96,322,42,30,26)+bump(96,322,42,30,26)
    nose=np.clip(1-np.abs(capsule(sh.xx,yy_,x0,225,x0-6,340,0,0))/30,0,1); h+=nose**.8*46+bump(-6,344,24,17,30)
    li=lit(h,2.2); warm=np.clip(-(xx_)/420,-.3,.35)
    sh.put(hd<0,shades(li*.72+.27+warm*.42,SKIN,(.30,.58,.84,1.02),7)); sh.put((hd>=0)&(hd<3),INK)
    face_=hd<-2
    for (a,b) in (((-150,296),(-108,276)),((-152,310),(-104,298)),((150,296),(108,276)),((152,310),(104,298)),((-60,166),(-20,172)),((60,166),(20,172)),((-90,184),(-30,188)),((90,184),(30,188)),((-46,352),(-92,398)),((46,352),(92,398)),((-14,206),(-8,228)),((14,206),(8,228))):
        c=capsule(sh.xx,yy_,x0+a[0],a[1],x0+b[0],b[1],2.3,.8); sh.times(face_&(c<0),.66)
    # eyes: quiet, level, open a little, looking at what he holds
    for s in (-1,1):
        cx=x0+s*68; op=17*openness
        e=np.maximum(np.hypot((sh.xx-cx)/45,(yy_-264)/op)-1,0)
        lens=(np.abs(yy_-264)<op*np.sqrt(np.clip(1-((sh.xx-cx)/45)**2,0,1)))
        sh.put(lens,hx("#efe6ee")); ix,iy=cx-19,270
        iris=np.hypot(sh.xx-ix,yy_-iy); sh.put(lens&(iris<17),hx("#3d3560")); sh.put(lens&(iris<14),hx("#6d62a0")); sh.put(lens&(iris<14)&(yy_>iy+4),hx("#8f86c4")); sh.put(lens&(iris<7),INK); sh.put(lens&(np.hypot(sh.xx-ix+5,yy_-iy+6)<3.4),hx("#fff3c8"))
        sh.times(lens&(yy_<264-op*.35),.72)
        top=np.abs(yy_-(264-op*np.sqrt(np.clip(1-((sh.xx-cx)/47)**2,0,1))))<3.2; sh.put(top&(np.abs(sh.xx-cx)<48),INK)
        bot=np.abs(yy_-(264+op*np.sqrt(np.clip(1-((sh.xx-cx)/45)**2,0,1))))<1.3; sh.put(bot&(np.abs(sh.xx-cx)<44),SKIN[0])
        # bag and lid fold
        for r,dy in ((52,22),(46,30)): 
            c=np.abs(np.hypot((sh.xx-cx)/r,(yy_-262)/(op+dy))-1)*30<1.2; sh.times(c&(yy_>272)&face_,.72)
        c=np.abs(np.hypot((sh.xx-cx)/54,(yy_-262)/(op+15))-1)*30<1.6; sh.times(c&(yy_<252)&face_,.6)
        # brows, long white and untidy; the left one is up
        lift=-16 if s<0 else 0
        for i in range(13):
            t=i/12; bx=cx+s*(-46+t*104); by=214+lift-14*np.sin(t*2.6)+t*t*22
            c=capsule(sh.xx,yy_,bx,by,bx+s*26,by-6+t*24,7.2-3*t,1.6); sh.put(c<1.6,BEARD[0] if i%3 else INK*np.ones(3)); 
        for i in range(13):
            t=i/12; bx=cx+s*(-46+t*104); by=214+lift-14*np.sin(t*2.6)+t*t*22
            c=capsule(sh.xx,yy_,bx,by,bx+s*26,by-6+t*24,7.2-3*t,1.6); sh.put(c<0,BEARD[2 if (i%2) else 3])
    # beard and moustache
    b=union([polygon(sh.xx,yy_,[(x0-160,270),(x0-150,330),(x0-90,392),(x0,402),(x0+90,392),(x0+150,330),(x0+160,270),(x0+178,400),(x0+150,560),(x0+110,760),(x0-110,760),(x0-152,560),(x0-178,400)])],1)
    flow=np.sin((xx_*(1-(yy_-380)/2600)+np.sin(yy_/70)*9)/9.5)*.34+np.sin(xx_/37+yy_/160)*.24
    sh.put((b>=0)&(b<3),INK); sh.put(b<0,shades(flow+.56-xx_/520,BEARD,(.18,.5,.86)))
    for s in (-1,1):
        m=union([capsule(sh.xx,yy_,x0+s*8,378,x0+s*78,398,17,15),capsule(sh.xx,yy_,x0+s*78,398,x0+s*138,470,15,3)],5)
        sh.put((m>=0)&(m<2.6),BEARD[0]); sh.put(m<0,shades(np.sin((yy_*1.0-s*xx_*.42)/5.2)*.3+.72-xx_/600,BEARD,(.2,.46,.8)))
    mouth=capsule(sh.xx,yy_,x0-22,405,x0+20,404,4,3); sh.put(mouth<0,SKIN[0])
    # hat
    c=polygon(sh.xx,yy_,[(x0-172,150),(x0-140,40),(x0-110,-20),(x0+120,-20),(x0+150,50),(x0+176,150)])
    sh.put((c>=0)&(c<3),INK); sh.put(c<0,shades(np.sin(xx_/40+yy_/60)*.3+.3-xx_/500,NIGHT,(-.1,.24,.6,1.0)))
    bnd=(c<0)&(yy_>96+(xx_/170)**2*-14)&(yy_<150); sh.put(bnd,NIGHT[0]); 
    br=np.abs(yy_-(150+ (xx_/420)**2*62+10*np.sin(xx_/120)))-(30*np.sqrt(np.clip(1-(xx_/425)**2,0,1))); br=np.where(np.abs(xx_)<425,br,9)
    sh.times(face_&(yy_<232)&(br>0),.62)
    sh.put((br>=0)&(br<3),INK); sh.put(br<0,shades(.42-(yy_-150-(xx_/420)**2*62)/60+np.sin(xx_/53)*.16-xx_/900,NIGHT,(-.15,.2,.62,1.0)))
    return sh
def p7(openness=1.0,line=True):
    bg=plate['anone'].crop((300,0,620,180)).resize((W,H),Image.NEAREST).filter(ImageFilter.GaussianBlur(5)); bg=back(arr(bg)*np.array((.26,.2,.32)))
    f=img(face(openness)); bg=dark(bg,shade(f,30,16,22),.6); bg.alpha_composite(f); im=bg
    im=light(im,(.5,.45,.62),[(330,560,900,(.85,.6,.36))])
    pz=pinch(); at=(445,690); k=1.7; turn=np.pi+.12
    # seen from the front: his fingers come up from the picture's bottom
    tip=T((-66,58),at,-(np.pi)+.45,k)
    st=canvas(); st_=staff(0,12,4); put(st,st_,290-st_.width/2,470-st_.height/2); eyes(st,292,340,2,0,4,4)
    a=canvas(); sh=Sheet(W,H)
    def fgr(base,a0,l,b,r): finger(sh,seg(base,a0,l,b),r,1,(0,0),0)
    # thumb (near) and forefinger (behind) hold the staff's lower half
    fgr((545,752),2.22,(140,100,66),(0,-.3,-.2),(46,40,34,27))
    s2=Sheet(W,H)
    finger(s2,seg((80,770),-2.5,(150,112),(0,.38)),(50,42,32),1,(0,0),0)
    for bx,a0 in ((640,2.62),(720,2.75)): finger(s2,seg((bx,800),a0,(110,80,56),(0,-.45,-.5)),(42,37,31,25),1,(0,0),0)
    A=img(s2); B=img(sh); im=dark(im,shade(A,26,14,16),.5); 
    A2=light2(A);im.alpha_composite(A2)
    im.alpha_composite(st); im=dark(im,shade(B,10,16,10),.4); im.alpha_composite(light2(B))
    im=back(arr(im)+glow(300,420,300,2)[...,None]*np.array((40,28,14)))
    im=vig(im,.45)
    if line:
        im=back(arr(im)*(1-.88*np.clip((yy-590)/70,0,1))[...,None]); text(im,'"Huh. Still works."',640,656,14)
    return im
def light2(o):
    a=np.asarray(o).astype(float); a[...,:3]*=np.array((1.02,.93,.88)); return Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA')
def p8():
    im=high((1,2,3),False); im=light(im,(.60,.52,.62),[(620,420,560,(.45,.34,.26))])
    hx_,hy=ws((432,296)); pz=pinch(); k=1.05; tip=(hx_+4,hy-322)
    at0=T((-66,58),(0,0),.72,k); at=(tip[0]-at0[0],tip[1]-at0[1])
    o2=king(-4,OPEN,.8,(.98,.94,.95)); st=canvas(); put(st,o2,tip[0]-o2.width/2+2,tip[1]-22)
    def bt(s):
        a=np.asarray(st).astype(float); m=a[...,3]>127; s.pixels[m]=a[m]
    sx,sy=ws((660,136))
    h=handpic(at,.72,k,(sx-8,sy,24),pz,bt)
    im=dark(im,shade(h,-16,46,11),.55); im.alpha_composite(h)
    return vig(im,.5)
def shaft(top=1.0,seed=5):
    sh=Sheet(W,H); d=np.random.default_rng(seed); X,Y=sh.xx,sh.yy
    l=330+26*np.sin(Y/97)+12*np.sin(Y/31+1); r=950+24*np.sin(Y/83+2)+13*np.sin(Y/29)
    row=np.floor(Y/46); off=np.where(row%2==0,0,52); col=np.floor((X+off)/104)
    n=chance(col,row); fx=np.mod(X+off,104); fy=np.mod(Y,46); wall=(X<l)|(X>r)
    dist=np.where(X<l,l-X,X-r)
    base=(n*.35+.42)-dist/560
    v=base+((fx<4)|(fy<4))*.22-((fx>98)|(fy>41))*.35
    S=ramp("#0d0a18","#1a1629","#2b2840","#3b3654","#4f4869")
    sh.put(wall,shades(v,S,(.0,.2,.42,.62),0)); seam=wall&((fx<2)|(fy<2)); sh.put(seam,hx("#0a0814"))
    back_=~wall; m=np.minimum(X-l,r-X); vb=(chance(np.floor((X+off*.6)/62),np.floor(Y/28))*.2)+.08+ np.clip(.12-m/600,0,1)
    sh.put(back_,shades(vb,ramp("#08060f","#0c0916","#120e1f"),(.12,.24),0)); 
    sh.put(back_&(m<4),hx("#05040a"))
    im=img(sh); a=arr(im); beam=np.clip(1-np.abs(X-640-(Y*.02))/(120+Y*.22),0,1)*np.clip(1-Y/760,0,1)*top
    a=a*(.72+beam[...,None]*1.0)+beam[...,None]*np.array((60,46,34)); return back(a)
def p9():
    im=shaft()
    for (x,y,row,c) in ((250,150,3,5),(150,470,4,5),(1040,250,4,3),(1130,560,3,3),(228,650,5,5)):
        e=EY.crop((c*32,row*16,c*32+20,row*16+16)).resize((40,32),0); im.alpha_composite(e,(x,y))
    o=king(152,OPEN,1.0,(.9,.84,.95)); c=canvas(); put(c,o,776-o.width/2,360-o.height/2)
    st=np.zeros((H,W)); 
    d=np.random.default_rng(2); a=arr(im)
    for i in range(26):
        x=int(d.integers(560,930)); y=int(d.integers(0,520)); l=int(d.integers(40,150)); a[y:y+l,x:x+2]+=np.linspace(0,46,l)[:,None,None][:H-y]*np.array((1,.9,.7))
    im=back(a); im.alpha_composite(c); dust(im,780,120,60,140,110,9,(240,200,110),.8)
    y=150
    for s,z,col in (("SPELLMERGE",24,(242,194,48)),("",8,0),("Written, drawn and composed by",9,(163,159,184)),("Claude, an AI",14,(244,241,234)),("",9,0),("Vision and direction",9,(163,159,184)),("peterdk31",14,(244,241,234)),("",9,0),("Shaped by everyone who",9,(163,159,184)),("plays, reports and suggests",9,(163,159,184)),("",9,0),("Made with Godot Engine",9,(163,159,184))):
        if s: text(im,s,500,y,z,col)
        y+=z*2+8
    return vig(im,.4)
def p10():
    a=np.zeros((H,W,3))+np.array((9,7,15)); im=back(a)
    fl=np.clip((yy-500)/220,0,1); g=glow(700,560,430,1.5,1.7)
    n=noise(H,W,60,4,3); ston=shades(n*.7+.1+g*.35,ramp("#0b0912","#13101f","#1c1830","#2b2840"),(.35,.55,.72),3)
    a=np.where((yy>470+12*np.sin(xx/140))[...,None],ston*(.25+g[...,None]*1.0),np.array((8,6,14))); 
    beam=np.clip(1-np.abs(xx-700)/(26+yy*.20),0,1)*(yy<600); a=a+beam[...,None]*np.array((40,31,24))*np.clip(1-yy/900,0,1)[...,None]
    a=a+glow(700,-6,60,1)[...,None]*np.array((230,180,110)); im=back(a)
    o=king(94,OPEN,1.0,(.62,.58,.74)); c=canvas(); put(c,o,700-o.width/2,560-o.height/2); im=dark(im,shade(c,3,12,5),.7); im.alpha_composite(c)
    dust(im,700,600,160,330,40,4,(150,140,170),.6)
    k=KEEP.crop((64*2,0,128,112)) if False else KEEP.crop((128,0,192,112)); a=np.asarray(k).astype(float); a[...,:3]*=np.array((.62,.56,.74)); im.alpha_composite(Image.fromarray(a.astype(np.uint8),'RGBA'),(400,428))
    dr=glow(446,444,46,2)[...,None]*np.array((90,46,12)); im=back(arr(im)+dr)
    text(im,'"Oops."',860,84,12,(212,208,224),.95)
    # and here come the next ones: far up, falling
    for s,(x,y,r) in enumerate(((676,300,30),(735,214,-40),(690,140,80),(716,78,10))):
        st=staff(s,12,1,r); im.alpha_composite(st,(x-48,y-48)); 
    return vig(im,.35)
if __name__=='__main__':
    names=dict(p1='01_it_falls',p2='02_the_shadow',p3='03_the_hand',p4='04_not_that_one',p5='05_this_one',p6='06_lifted',p7='07_huh_still_works',p8='08_down_the_hole',p9='09_the_credits',p10='10_the_bottom')
    import os; os.makedirs(D+'story',exist_ok=True)
    for w in (sys.argv[1:] or names): globals()[w]().convert('RGB').save(D+f'story/{names[w]}.png',optimize=True); print(w)

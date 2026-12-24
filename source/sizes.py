from cast import *; from strips import man,cstick
BG='4a4663'
def pic(black):
    p=Pic(1400,1250,2.,0,0,bg=hx(BG)); 
    giant(p,left=(140,186),right=(500,150),rt=.2,look=(.1,.8),drop=False,held=lambda q:staff(q,(536,120),'sun',3.55,1.3,awake=1,tag=True)); player(p,(330,290),0,14,1)
    y=572; player(p,(38,y-18),1,14,1); p.paste(KING['still'],(110,y-3),1.,anchor=(.5,213/220)); wizard(p,(236,y-4)); wizard(p,(352,y-4),mode='bald',angry=1,singed=True,left=(-44,-60),right=(48,-66))
    shadowman(p,(628,452),140,.62,-52,man,eyescale=1.,alpha=1. ); wizard(p,(628,458),k=.62,right=(60,-64),left=(-42,-52),held=dict(draw=cstick)); flame(p,(664,396),.95)
    a=np.clip(p.img+p.glow*(0 if black else 1),0,255)
    if black: m=np.abs(p.img-hx(BG)).sum(-1)>1; m&=~(np.abs(p.img/np.maximum(p.img.sum(-1,keepdims=True),1)-hx(BG)/hx(BG).sum()).sum(-1)<.02)|(p.img.sum(-1)<150); a=np.where(m[...,None],hx('0c0a14'),hx('b9b4cc'))
    im=Image.fromarray(a.astype(np.uint8)); d=ImageDraw.Draw(im); c=(20,18,31) if black else (244,241,234)
    for x,yy,t in ((20,640,'A. The giant, down on his knees, and a player'),(24,1150,'a player'),(150,1150,'the Favourite, 210'),(400,1150,'B. The man, 195'),(610,1150,'B, third phase'),(860,1212,'C. The man, 140, and his shadow')): d.text((x,yy),t,font=FB(16),fill=c)
    im.save('out/size_%s.png'%('black' if black else 'colour'),optimize=True)
import sys; pic(sys.argv[1]=='1')

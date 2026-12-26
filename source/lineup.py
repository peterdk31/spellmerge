import numpy as np
from PIL import Image,ImageDraw,ImageFont
S='/tmp/claude-0/s/220989068895/scratchpad/'
g=np.array(Image.open(S+'out/foes_16.png').convert('RGB')).astype(int)
g2=np.array(Image.open(S+"out/foes_10.png").convert("RGB")).astype(int)
def cut(cx,y0,y1,hw,g=g):
    a=g[y0:y1,cx-hw:cx+hw]; m=~((a[...,1]>1.6*np.maximum(a[...,0],a[...,2])+12)&(a[...,1]>45)&(a[...,0]<90)&(a[...,2]<90)); m[-14:]&=False if 0 else m[-14:]
    o=np.dstack([a,m*255]).astype('uint8'); im=Image.fromarray(o,'RGBA'); return im.crop(im.getbbox())
C=Image.new('RGBA',(1280,720),(52,46,60,255)); d=ImageDraw.Draw(C); d.rectangle((0,560,1280,720),fill=(196,188,176,255))
try: F=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',15)
except OSError: F=ImageFont.load_default(15)
def black(im): a=np.array(im); a[...,:3]=(16,12,20); return Image.fromarray(a,'RGBA')
T=[('A player',cut(642,310,370,24)),('Grave Lantern',cut(132,150,246,32)),('Cinder Rod',cut(300,154,250,26)),('Rime Crook',cut(480,190,246,30,g2)),('Bone Scepter',cut(790,154,246,26)),('Tomb Cudgel',cut(960,146,250,28)),('Storm Fork',cut(1122,154,248,28))]
N=[('Candelabra','candelabra'),('Feather Duster','duster'),('Door Knocker','knocker'),('Latchkey','latchkey'),('Snow Globe','globe')]
def label(x,y,t): w=d.textlength(t,font=F); d.text((x-w/2,y),t,font=F,fill=(236,228,210,255))
for i,(n,im) in enumerate(T):
    x=110+i*177; b=im.resize((im.width*2,im.height*2),0); C.alpha_composite(b,(x-b.width//2,214-b.height)); label(x,220,n); k=black(im); C.alpha_composite(k,(36+i*78-k.width//2,694-k.height))
for i,(n,f) in enumerate(N):
    im=Image.open(S+f'art/f_{f}.png'); im=im.crop(im.getbbox()); x=140+i*250; b=im.resize((im.width*2,im.height*2),0); C.alpha_composite(b,(x-b.width//2,536-b.height)); label(x,538,n); k=black(im); C.alpha_composite(k,(650+i*132-k.width//2,706-k.height))
C.convert('RGB').save(S+'final/09_the_enemies.png')

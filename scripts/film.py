import sys, os
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import cast, sprite_rules as sr
REF='/tmp/claude-0/s/440583002525/scratchpad/ref/'
IDLE,GIVE=20,46
FPS=12
W,H=240,288
def one(j):
    n,k=j; p=Path(f'f/{n}_{k:02}.png')
    t,g=(k/IDLE,None) if k<IDLE else (((k-IDLE)/IDLE)%1,(k-IDLE+.5)/GIVE)
    p.write_bytes(sr.draw(cast.CAST[n](t,g),*cast.SIZE).png()); return k
def player():
    im=Image.open(REF+'b28.png').convert('RGBA').crop((30,352,80,422)); px=im.load()
    keys=[im.getpixel((0,0))[:3],im.getpixel((0,60))[:3]]
    for y in range(im.height):
        for x in range(im.width):
            if px[x,y][:3] in keys or (y>60 and sum(px[x,y][:3])<110 and px[x,y][:3]!=(20,18,31)): px[x,y]=(0,0,0,0)
    return im.crop(im.getbbox())
F=lambda s:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',s)
WORDS={'angel':('The Angel','gives'),'mentor':('The Mentor','teaches a card'),'trickster':('The Trickster','offers three deals'),'veteran':('The Veteran','falls in beside you')}
def shade(d,cx,y,rx,ry,c): d.ellipse((cx-rx,y-ry,cx+rx,y+ry),fill=c)
def build(n):
    K=3; top=70; big=(W*K,H*K-60); w=W+big[0]; h=big[1]+top
    FL,BK,SH=(64,56,52),(46,40,40),(40,34,34)
    frames=[]
    pl=player()
    foot=int(cast.FY*2)
    for k in range(IDLE+GIVE):
        im=Image.new('RGB',(w,h),BK); d=ImageDraw.Draw(im)
        hor=h-210; d.rectangle((0,hor,w,h),fill=FL); d.rectangle((W,top,W+2,h),fill=(30,26,30)); d.rectangle((0,0,w,top),fill=(24,21,30))
        d.text((20,15),WORDS[n][0],font=F(34),fill=(242,194,48))
        d.text((w-20,20),'waiting' if k<IDLE else WORDS[n][1],font=F(27),fill=(244,241,234),anchor='ra')
        sp=Image.open(f'f/{n}_{k:02}.png').convert('RGBA')
        b=sp.resize((W*K,H*K),0); by=h-70-foot*K; cx=int(cast.FX*2)
        shade(d,W+cx*K,h-64,100,20,SH); im.paste(b,(W,by),b)
        sy=h-90-foot; shade(d,cx+16,h-88,34,7,SH); im.paste(sp,(16,sy),sp)
        shade(d,40,h-76,15,4,SH); im.paste(pl,(20,h-80-pl.height),pl)
        d.text((W//2,h-44),'size in the game',font=F(20),fill=(212,208,224),anchor='ma')
        frames.append(im)
    # One palette for the whole film.
    st=Image.new('RGB',(w,h*3)); 
    for i,k in enumerate((0,IDLE+18,IDLE+30)): st.paste(frames[k],(0,h*i))
    pal=st.quantize(160,method=2,dither=0)
    q=[f.quantize(palette=pal,dither=0) for f in frames]
    o=f'out/{n}.png'; q[0].save(o,save_all=True,append_images=q[1:],duration=[round(1000/FPS)]*len(q),loop=0,optimize=True)
    print(n,(w,h),os.path.getsize(o)//1024,'KB')
    s=Image.new('RGB',(W*8,H*2),(64,56,52))
    for i in range(16):
        sp=Image.open(f'f/{n}_{IDLE+i*3-2 if i else 5:02}.png').convert('RGBA'); s.paste(sp,((i%8)*W,(i//8)*H),sp)
    s.save(f'strip_{n}.png')
if __name__=='__main__':
    os.makedirs('f',exist_ok=True); os.makedirs('out',exist_ok=True)
    names=sys.argv[1:] or list(cast.CAST)
    with ProcessPoolExecutor(4) as ex: list(ex.map(one,[(n,k) for n in names for k in range(IDLE+GIVE)]))
    for n in names: build(n)

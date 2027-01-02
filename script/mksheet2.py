import glob
from PIL import Image, ImageDraw, ImageFont
S='/tmp/claude-0/s/399432314058/scratchpad'
im=Image.open(glob.glob(S+'/runs/sheet/data/godot/app_userdata/*/screenshots/sheet%s.png'%__import__('sys').argv[1])[0]).convert('RGB')
F=ImageFont.truetype(glob.glob('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf')[0],22)
names=['Cinder Rod','Rime Crook','Storm Fork','Brand Stave','Tide Rod','Hoar Stave','Whirl Rod','Glare Rod','Twain Staff','Root Stave']
ids=[None]*3+['brand_stave','tide_rod','hoar_stave','whirl_rod','glare_rod','twain_staff','root_stave']
step=42*2.22222; cx=[640+step*(-4.5+n) for n in range(10)]
def cut(n): x=round(cx[n]); return im.crop((x-45,Y,x+46,Y+126))
Y=int(__import__("sys").argv[2])
W=1280; top=im.crop((0,Y-70,1280,Y+290))
out=Image.new('RGB',(W,40+360+2*(40+420)),(24,22,28)); d=ImageDraw.Draw(out)
d.text((12,8),"At the game's size, in one row with the others",font=F,fill='white'); out.paste(top,(0,40))
def row(ns,y,t):
    d.text((12,y+8),t,font=F,fill='white')
    x=(W-len(ns)*290)//2+8
    for n in ns:
        c=cut(n).resize((273,378),0); out.paste(c,(x,y+40))
        b=d.textlength(names[n],font=F); d.text((x+136-b/2,y+40+384),names[n],font=F,fill='white'); x+=290
row([0,6,8],400,'For comparison, three times as big: Cinder Rod is in the game, the other two are from the first six')
row([3,4,5],860,'New, with a modifier and an element')
out.save(S+'/out/sheet2.png',optimize=True); print(out.size)

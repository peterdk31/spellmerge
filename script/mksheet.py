import glob
from PIL import Image, ImageDraw, ImageFont
S='/tmp/claude-0/s/399432314058/scratchpad'
im=Image.open(glob.glob(S+'/runs/sheet/data/godot/app_userdata/*/screenshots/sheet0.png')[0]).convert('RGB')
F=ImageFont.truetype(glob.glob('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf')[0],22)
names=['Cinder Rod','Rime Crook','Storm Fork','Root Stave','Glare Rod','Rune Stave','Hush Staff','Whirl Rod','Twain Staff']
ids=[None]*3+['root_stave','glare_rod','rune_stave','hush_staff','whirl_rod','twain_staff']
step=75.5556; cx=[640+step*(-4+n) for n in range(9)]
def cut(n): x=round(cx[n]); return im.crop((x-37,141,x+38,267))
W=1280; top=im.crop((0,70,1280,430))
out=Image.new('RGB',(W,40+360+2*(40+ 420)),(24,22,28)); d=ImageDraw.Draw(out)
d.text((12,8),"At the game's size",font=F,fill='white'); out.paste(top,(0,40))
y=400
def row(ns,y,t):
    d.text((12,y+8),t,font=F,fill='white')
    w=len(ns)*213; x=(W-w)//2
    for n in ns:
        c=cut(n).resize((75*3,126*3),0).crop((6,0,219,378)); out.paste(c,(x,y+40)); 
        b=d.textlength(names[n],font=F); d.text((x+106-b/2,y+40+384),names[n],font=F,fill='white'); x+=213
row([0,1,2],y,'In the game today, three times as big')
row([3,4,5,6,7,8],y+460,'New')
out.save(S+'/out/sheet.png',optimize=True); print(out.size)
for n in range(3,9): cut(n).resize((75*6,126*6),0).save(f'{S}/out/{ids[n]}.png',optimize=True)

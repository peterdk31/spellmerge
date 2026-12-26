from PIL import Image
import numpy as np
D='/root/.local/share/godot/app_userdata/Spellmerge/screenshots/'
a=np.array(Image.open(D+'king_2.png').convert('RGBA')); bg=a[5,5,:3].astype(int)
m=(np.abs(a[:,:,:3].astype(int)-bg).sum(2)>6)
a[~m]=0
ys,xs=np.nonzero(m); print(bg,xs.min(),xs.max(),ys.min(),ys.max())
im=Image.fromarray(a).crop((540,140,760,580))
im.save('/tmp/claude-0/s/822057332840/scratchpad/king_raw.png')
P='content/bosses/favourite/'
eyes=Image.open(P+'eyes@2x.png').convert('RGBA'); face=Image.open(P+'face@2x.png').convert('RGBA'); drop=Image.open(P+'face_dropped@2x.png').convert('RGBA'); brows=Image.open(P+'brows@2x.png').convert('RGBA')
print(face.size,drop.size,brows.size)
s=Image.new('RGBA',(700,460),(60,60,80,255)); s.alpha_composite(im);s.alpha_composite(face,(240,0));s.alpha_composite(drop,(360,0));s.alpha_composite(brows.crop((0,0,min(460,brows.width),min(300,brows.height))),(230,130)); s.save('/tmp/claude-0/s/822057332840/scratchpad/ref/kk.png')
raw=np.array(im).astype(int); f=np.array(face).astype(int)
best=None
for oy in range(50,80):
    for ox in range(45,70):
        r=raw[oy+66:oy+100,ox+20:ox+90]; q=f[66:100,20:90]; k=q[:,:,3]>0
        e=np.abs(r-q)[k].sum()
        if best is None or e<best[0]: best=(e,ox,oy)
print(best); _,ox,oy=best
# the head's hole: clear the old face, lay the new under ring and ruff
W=np.array(im); plate=np.zeros(W.shape[:2],bool); pf=nd=None
fa=np.array(face)[:,:,3]>0; plate[oy:oy+112,ox:ox+108]=fa
ringish=(W[:,:,0]>150)&(W[:,:,2].astype(int)<130)&(W[:,:,1].astype(int)>90)  # gold
def make(new,name):
    o=W.copy(); n=np.array(new); al=n[:,:,3]>0
    keep=np.zeros_like(plate); keep[oy+97:]=True   # the ruff lies over the chin
    from scipy import ndimage as nd2
    band=np.zeros_like(plate); band[oy-6:oy+12]=True; around=nd2.binary_dilation(plate,iterations=5)&~plate&band; o[around]=0
    reg=o[oy:oy+112,ox:ox+108]; kk=keep[oy:oy+112,ox:ox+108]
    reg[al&~kk]=n[al&~kk]
    Image.fromarray(o).save('content/bosses/the_wizard/king_%s@2x.png'%name)
make(drop,'open')
sh=face.copy(); d=np.array(drop); top=d.copy(); br=(d[:,:,0].astype(int)-d[:,:,2]>30)&(np.arange(112)[:,None]<34)|((d[:,:,:3].sum(2)<150)&(np.arange(112)[:,None]<26)&(np.array(face)[:,:,3]>0)&(d[:,:,3]>0)); top[~br]=0
blink=np.array(eyes.crop((1080,0,1200,100))); ys,xs=np.nonzero(blink[:,:,3]); b=Image.fromarray(blink[ys.min():ys.max()+1,xs.min():xs.max()+1]); 
sh.alpha_composite(Image.fromarray(top)); sh.alpha_composite(b,(54-b.width//2,46)); make(sh,'shut')
s=Image.new('RGBA',(700,460),(60,60,80,255))
for i,n in enumerate(['open','shut']): s.alpha_composite(Image.open('content/bosses/the_wizard/king_%s@2x.png'%n),(i*230,0))
s.save('/tmp/claude-0/s/822057332840/scratchpad/ref/kk.png')

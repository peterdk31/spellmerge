import stage
from stage import *
import round2
from wizard import _body
import sprite_rules as sr, shapes, io
OUT=stage.OUT=S+'out2/'
stage.design=lambda n,p:round2.make(n,p)
N=[('gardener','1: The Head Gardener'),('pair','2: Left and Right'),('cap','3: The Nightcap')]
F=lambda z:ImageFont.load_default(z)
from multiprocessing import Pool
with Pool(4) as pool: pool.starmap(scene,[(n,p) for n,_ in N for p in('still','wind','halves')],1)
def old(n): i=Image.open(S+f'old/{n}.png').convert('RGBA');return i.crop(i.getbbox())
def on(i,lawn):
    im=room('lawn_0' if lawn else 'fountain_0');x,y=(850,430) if lawn else (790,440)
    im=ground(im,x,y+2,40);im.paste(i,(x-i.width//2,y-i.height+6),i);return im.crop((x-140,y-390,x+160,y+40))
m=room('mourner').crop((534,0,834,430))
row=[('The Last Mourner',m),('Rake today (stays)',on(old('rake.crown.still'),True)),('Shears today',on(old('shears.leaf.still'),False)),*[(t,Image.open(OUT+f'{n}_still.png').crop((650,50,950,480))) for n,t in N]]
b=Image.new('RGB',(6*306+6,466),(20,18,31));d=ImageDraw.Draw(b)
for c,(t,i) in enumerate(row): b.paste(i,(6+c*306,30));d.text((10+c*306,8),t,(244,241,234),font=F(16))
b.save(OUT+'0_board_beside.png',optimize=True)
mi=Image.open('/home/user/spellmerge/content/bosses/last_mourner/shroud@2x.png').convert('RGBA');mi=mi.crop(mi.getbbox())
def black(i): a=np.asarray(i.split()[3])>0;o=np.full((*a.shape,3),(212,208,224),np.uint8);o[a]=INK;return Image.fromarray(o)
def bb(b): i=b.image();return i.crop(i.getbbox())
R=[[('Last Mourner',mi),('Rake today',old('rake.crown.still')),('Shears today',old('shears.leaf.still')),*[(t[3:],bb(round2.make(n))) for n,t in N]],
 [*[(t[3:]+', winding up',bb(round2.make(n,'wind'))) for n,t in N],*[(t[3:]+', halves',bb(round2.make(n,'halves'))) for n,t in N]]]
W2=1920;b=Image.new('RGB',(W2,880),(212,208,224));d=ImageDraw.Draw(b)
for r,rw in enumerate(R):
    gap=(W2-sum(i.width for _,i in rw))/(len(rw)+1);x=gap
    for t,i in rw: y=405+r*430;b.paste(black(i),(int(x),y-i.height));d.text((x+i.width/2,y+8),t,INK,font=F(15),anchor='ma');x+=i.width+gap
b.save(OUT+'0_silhouettes.png',optimize=True)
b=Image.new('RGB',(3*480,500),(74,70,99));d=ImageDraw.Draw(b)
pic=lambda parts:Image.open(io.BytesIO(sr.draw(parts,290,232).png())).convert('RGBA')
for k,(n,t) in enumerate(N):
    gx,gy={'gardener':(-10,-72),'pair':(7,-66),'cap':(-14,-68)}[n];hx,hy=134.,222+gy/2;x,y=70.,222.;o=20+k*480
    w=pic(_body(x,y));b.paste(w,(o,30),w);i=round2.make(n).image();b.paste(i,(int(o+hx*2-gx-OX),474-OY),i)
    arm=[(x+14,y-92),((x+hx)/2+4,max(y-78,hy+8)),(hx-9,hy+1)]
    w=pic([shapes.ball((hx-9,hy),7,8,material='Skin'),shapes.relit(shapes.limb(arm,[8,9.6,11],material='Void'),.4,.8)]+[shapes.limb([(hx-8,hy-5+q*3.7),(hx+9,hy-6+q*3.7)],[2.6,2.4],material='Skin') for q in range(4)])
    b.paste(w,(o,30),w);d.text((o,10),t,(244,241,234),font=F(16))
b.save(OUT+'0_in_a_wizards_hand.png',optimize=True)
o=Image.new('RGB',(1920,1080))
for i,(n,p) in enumerate([(n,p) for p in('still','wind','halves') for n,_ in N]): o.paste(Image.open(OUT+f'{n}_{p}.png').resize((640,360),1),(i%3*640,i//3*360))
o.save(S+'full2.png')

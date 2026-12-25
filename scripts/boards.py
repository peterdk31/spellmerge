from stage import *
from wizard import _body
import sprite_rules as sr, shapes
F=lambda z:ImageFont.load_default(z)
TAKES=[('grass','Rake 1: The Long Grass'),('web','Rake 2: The Spider\'s Bed'),('view','Shears 1: The View'),('plumb','Shears 2: The Plumb Line')]
for n in('grass','web'):
    for p in('still','wind','lying'): scene(n,p)
for n in('view','plumb'):
    for p in('still','wind','halves'): scene(n,p)
def foot(i): return i
def old(n): # today's drawing, its foot on the canvas's lower middle
    i=Image.open(S+f'old/{n}.png').convert('RGBA');return i.crop(i.getbbox())
mi=Image.open('/home/user/spellmerge/content/bosses/last_mourner/shroud@2x.png').convert('RGBA');mi=mi.crop(mi.getbbox())
# 1. side by side, same size, each in its own room
def panel(im,box): return im.crop(box)
g=room('fountain_0')
def on_garden(i,lawn=False):
    im=room('lawn_0' if lawn else 'fountain_0').copy();x,y=(850,430) if lawn else (790,440)
    im=ground(im,x,y+2,40);im.paste(i,(x-i.width//2,y-i.height+6),i);return im.crop((x-150,y-350,x+150,y+40))
def take(n):
    x,y=(850,430) if n in('grass','web') else (790,440);x2=x+(10 if n!='grass' else 5);return Image.open(OUT+f'{n}_still.png').crop((x2-150,y-350,x2+150,y+40))
m=room('mourner');cells=[('The Last Mourner (the bar)',m.crop((534,0+0,834,390)))]
rows=[[('The Last Mourner (the bar)',m.crop((534,20,834,410))),('Rake today',on_garden(old('rake.crown.still'),True)),*[(t,take(n)) for n,t in TAKES[:2]]],
      [('The Last Mourner (the bar)',m.crop((534,20,834,410))),('Shears today',on_garden(old('shears.leaf.still'))),*[(t,take(n)) for n,t in TAKES[2:]]]]
b=Image.new('RGB',(4*306+6,2*424+6),(20,18,31));d=ImageDraw.Draw(b)
for r,row in enumerate(rows):
    for c,(t,i) in enumerate(row): b.paste(i,(6+c*306,30+r*424));d.text((10+c*306,8+r*424),t,(244,241,234),font=F(16))
b.save(OUT+'0_board_beside.png',optimize=True)
# 2. silhouettes
def black(i): a=np.asarray(i.split()[3])>0;o=np.full((*a.shape,3),(212,208,224),np.uint8);o[a]=INK;return Image.fromarray(o)
def bb(b): i=b.image();return i.crop(i.getbbox())
R=[[('Last Mourner',mi),('Rake today',old('rake.crown.still')),('Shears today',old('shears.leaf.still')),*[(t.split(': ')[1],bb(design(n,'still'))) for n,t in TAKES]],
   [*[(t.split(': ')[1]+(', struck' if 0 else ', winding up'),bb(design(n,'wind'))) for n,t in TAKES],*[(t.split(': ')[1]+', halves',bb(design(n,'halves'))) for n,t in TAKES[2:]]]]
b=Image.new('RGB',(1600,840),(212,208,224));d=ImageDraw.Draw(b)
for r,row in enumerate(R):
    gap=(1600-sum(i.width for _,i in row))/(len(row)+1);x=gap
    for t,i in row: y=390+r*410;b.paste(black(i),(int(x),y-i.height));d.text((x+i.width/2,y+8),t,INK,font=F(15),anchor='ma');x+=i.width+gap
b.save(OUT+'0_silhouettes.png',optimize=True)
# 3. in a wizard's hand (question 1)
b=Image.new('RGB',(4*480,500),(74,70,99));d=ImageDraw.Draw(b)
grip={'grass':(-18,-62),'web':(-8,-52),'view':(0,-66),'plumb':(10,-66)}
def pic(parts): return Image.open(__import__('io').BytesIO(sr.draw(parts,290,232).png())).convert('RGBA')
for k,(n,t) in enumerate(TAKES):
    hx,hy=130.,222+grip[n][1]/2;x,y=70.,222.
    arm=[(x+14,y-92),((x+hx)/2+4,max(y-78,hy+8)),(hx-9,hy+1)]
    s=[shapes.relit(shapes.limb(arm,[8,9.6,11],material='Void'),.4,.8)]+[shapes.limb([(hx-8,hy-5+q*3.7),(hx+7,hy-6+q*3.7)],[2.6,2.4],material='Skin') for q in range(4)]
    o=20+k*480;w=pic(_body(x,y));b.paste(w,(o,30),w)
    i=design(n,'still').image();b.paste(i,(int(o+hx*2-grip[n][0]-OX),int(30+444-OY)),i)
    w=pic([shapes.ball((hx-9,hy),7,8,material='Skin')]+s);b.paste(w,(o,30),w);d.text((o,10),t,(244,241,234),font=F(16))
b.save(OUT+'0_in_a_wizards_hand.png',optimize=True)

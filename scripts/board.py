from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
S='/tmp/claude-0/s/485885358223/scratchpad/'; O=Path(S+'out');O.mkdir(exist_ok=True)
V=('today','light','firmer'); f=ImageFont.load_default(16)
g=lambda v,b,n: Image.open(S+f'film/{v}/zz_{b}_{n}.png').convert('RGB')
R=Image.open(S+'ref/round3/0_board_beside.png').convert('RGB')
shears=R.crop((618,30,918,410)); rake=R.crop((924,30,1224,410))
mourner=g('today','last_mourner','rest').crop((540,90,840,470))
def row(cells,path,k=1):
    w=sum(i.width for _,i in cells)+6*(len(cells)+1); h=max(i.height for _,i in cells)+36
    b=Image.new('RGB',(w,h),(20,18,31)); d=ImageDraw.Draw(b); x=6
    for t,i in cells: b.paste(i,(x,30)); d.text((x+4,7),t,(244,241,234),font=f); x+=i.width+6
    if k>1: b=b.resize((w*k,h*k),0)
    b.save(path,optimize=True)
for b,name,box in(('spade','Spade',(550,100,850,480)),('fishing_rod','Rod',(310,110,610,490))):
    row([(f'{name} {v}',g(v,b,'rest').crop(box)) for v in V]+[('Shears firmer',shears),('Rake today',rake),('Last Mourner',mourner)],O/f'0_board_{b}.png')
    for v in V:
        for n,m in(('rest','rest'),('windup','windup'),('strike_0','strike'),('fight','fight')): g(v,b,n).save(O/f'{b}_{v}_{m}.png',optimize=True)
    b2=Image.new('RGB',(3*640,4*390),(20,18,31)); d=ImageDraw.Draw(b2)
    for c,v in enumerate(V):
        for r,n in enumerate(('rest','windup','strike_0','fight')): b2.paste(g(v,b,n).resize((640,360),1),(c*640,30+r*390)); d.text((c*640+8,7+r*390),f'{v}, {n.split("_")[0]}',(244,241,234),font=f)
    b2.save(O/f'2_{b}_poses.png',optimize=True)
for b,a in(('spade','spade'),('fishing_rod','rod')):
    row([(v,Image.open(S+f'{a}_{x}.png').convert('RGB')) for v,x in zip(V,('today','light','firm'))],O/f'1_{b}_drawing_4x.png')

import sys;sys.path.insert(0,'/tmp/claude-0/s/425289855734/scratchpad/looks')
from stage import *
from pathlib import Path
O=Path(S+'out3');O.mkdir(exist_ok=True);F=lambda z:ImageFont.load_default(z)
V=[('today_shears','today'),('v_light','light'),('v_firm','firmer')]
g=lambda v,n:Image.open(f'{S}film3/{v}/rework_{n}.png').convert('RGB')
SPLIT=sys.argv[1]
for v,t in V:
    for n,m in(('rest','rest'),('windup','windup'),(SPLIT,'split'),('fight','fight')): g(v,n).save(O/f'{t}_{m}.png',optimize=True)
def old(n): i=Image.open(S+f'old/{n}.png').convert('RGBA');return i.crop(i.getbbox())
im=room('lawn_0');im=ground(im,850,432,40);i=old('rake.crown.still');im.paste(i,(850-i.width//2,436-i.height),i);rake=im.crop((720,100,1020,480))
b=Image.new('RGB',(4*306+6,416),(20,18,31));d=ImageDraw.Draw(b)
box=tuple(map(int,sys.argv[2].split(',')))
for c,(t,i) in enumerate([*[('Shears '+t,g(v,'rest').crop(box)) for v,t in V],('Rake today (stays)',rake)]): b.paste(i,(6+c*306,30));d.text((10+c*306,8),t,(244,241,234),font=F(16))
b.save(O/'0_board_beside.png',optimize=True)
b=Image.new('RGB',(3*640,4*390),(20,18,31));d=ImageDraw.Draw(b)
for c,(v,t) in enumerate(V):
    for r,n in enumerate(('rest','windup',SPLIT,'fight')): b.paste(g(v,n).resize((640,360),1),(c*640,30+r*390));d.text((c*640+8,8+r*390),t+', '+('split' if 'split' in n else n),(244,241,234),font=F(16))
b.save(S+'all3.png')

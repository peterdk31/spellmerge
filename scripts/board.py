from PIL import Image, ImageDraw, ImageFont
import glob
F=lambda z:ImageFont.load_default(z)
rgb=lambda p:Image.open(p).convert('RGB')
kc=(540,60,840,540)
cells=[('King today',rgb('film/today/king_0_rest.png').crop(kc)),('King light',rgb('film/light/king_0_rest.png').crop(kc)),('King firmer (my pick)',rgb('film/firm/king_0_rest.png').crop(kc)),
('Shears firmer (picked)',rgb('ref/round3/firmer_rest.png').crop((620,60,920,540))),('Rake today',rgb('ref/round3/0_board_beside.png').crop((924,30,1224,410))),('Last Mourner',rgb('film/mourner/king_mourner.png').crop((230,120,530,600)))]
b=Image.new('RGB',(len(cells)*306+6,516),(20,18,31));d=ImageDraw.Draw(b)
for i,(t,c) in enumerate(cells): b.paste(c,(6+i*306,30));d.text((10+i*306,8),t,(244,241,234),font=F(16))
b.save('out/0_board_beside.png',optimize=True)
st=[('0_rest','at rest'),('2_windup','winding up'),('1_fight','mid-fight'),('4_undoing_1','coming undone'),('5_undone','undone'),('7_dropped_1','dropped')]
for n in ('today','light','firm'):
    for s,l in st: rgb(f'film/{n}/king_{s}.png').save(f"out/{'firmer' if n=='firm' else n}_{l.replace(' ','_').replace('-','')}.png",optimize=True)
b=Image.new('RGB',(3*480+24,len(st)*390),(20,18,31));d=ImageDraw.Draw(b)
for c,n in enumerate(('today','light','firm')):
    for r,(s,l) in enumerate(st):
        x0,y0=(330,40) if s!='7_dropped_1' else (640,240)
        b.paste(rgb(f'film/{n}/king_{s}.png').crop((x0,y0,x0+640,y0+480)).resize((480,360),1),(6+c*486,28+r*390));d.text((10+c*486,7+r*390),f"{'firmer' if n=='firm' else n}, {l}",(244,241,234),font=F(16))
b.save('out/0_board_stages.png',optimize=True)
b=Image.new('RGB',(2*606+6,516),(20,18,31));d=ImageDraw.Draw(b)
from os.path import exists
for i,(t,n) in enumerate((('Firmer, the curl as the code shades it now','firm'),('Proposal: harder bands on the curl (two numbers in the code; not in the branch)','coil'))):
    q=rgb(f'film/{n}/king_5_undone.png'); d.text((10+i*606,8),t,(244,241,234),font=F(15)); 
    b.paste(q.crop((560,60,860,300)).resize((600,480),0),(6+i*606,30))
b.save('out/0_proposal_curl.png',optimize=True)

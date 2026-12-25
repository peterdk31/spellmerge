from PIL import Image,ImageDraw,ImageFont
S='/tmp/claude-0/s/206935619249/scratchpad/';O=S+'out/'
F=lambda z:ImageFont.load_default(z)
V=('today','light','firmer')
g=lambda v,n:Image.open(f'{S}film/{v}/pair_{n}.png').convert('RGB')
M=(('rest','rest'),('windup','windup'),('fight_0','fight'),('crutch_lies','cane_falls'),('crutch_holds','crutch_holds_cane'),('cane_lies','crutch_falls'),('cane_holds','cane_holds_crutch'))
for v in V:
    for n,t in M: g(v,n).save(f'{O}{v}_{t}.png',optimize=True)
# The board: every one at the game's own size, the same crop size.
W,H=300,380
cells=[(f'Pair {v}',g(v,'rest').crop((520,300,820,680))) for v in V]
cells.append(('Shears firmer',Image.open(S+'ref/round3/firmer_rest.png').convert('RGB').crop((620,90,920,470))))
cells.append(('Last Mourner',Image.open(S+'film/mourner/pair_mourner.png').convert('RGB').crop((480,280,780,660))))
b=Image.new('RGB',(len(cells)*(W+6)+6,H+36),(20,18,31));d=ImageDraw.Draw(b)
for i,(t,c) in enumerate(cells): b.paste(c,(6+i*(W+6),30));d.text((10+i*(W+6),8),t,(244,241,234),font=F(16))
b.save(O+'0_board_beside.png',optimize=True)
# Close: the same moments, twice the size, a row a moment.
R=(('rest','at rest',(520,440)),('windup','winding up',(580,470)),('crutch_holds','the Crutch holds the Cane',(500,435)),('cane_holds','the Cane holds the Crutch',(560,435)))
b=Image.new('RGB',(3*606+6,len(R)*466+6),(20,18,31));d=ImageDraw.Draw(b)
for r,(n,t,(x,y)) in enumerate(R):
    for c,v in enumerate(V):
        b.paste(g(v,n).crop((x,y,x+300,y+218)).resize((600,436),0),(6+c*606,28+r*466));d.text((10+c*606,6+r*466),f'{v}: {t}',(244,241,234),font=F(16))
b.save(O+'0_close_up.png',optimize=True)
# The intro portraits.
b=Image.new('RGB',(3*396+6,232),(40,38,54));d=ImageDraw.Draw(b)
for c,v in enumerate(V):
    i=Image.open(f'{S}art/{v}/portrait@2x.png').convert('RGBA').crop((0,0,384,192));b.paste(i,(6+c*396,34),i);d.text((10+c*396,8),v,(244,241,234),font=F(16))
b.save(O+'0_portraits.png',optimize=True)

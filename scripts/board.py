from pathlib import Path;from PIL import Image,ImageDraw,ImageFont
S='/tmp/claude-0/s/549288362589/scratchpad/';F=lambda z:ImageFont.load_default(z)
O=Path(S+'out');O.mkdir(exist_ok=True)
f=lambda r,n:Image.open(f'{S}film/{r}/{n}.png').convert('RGB')
def beside(name,cells):
    b=Image.new('RGB',(6+306*len(cells),416),(20,18,31));d=ImageDraw.Draw(b)
    for i,(t,im,(x,y)) in enumerate(cells): b.paste(im.crop((x-150,y-340,x+150,y+40)),(6+i*306,30));d.text((10+i*306,8),t,(244,241,234),font=F(16))
    b.save(O/name,optimize=True)
others=[('Shears firmer (picked)',Image.open(S+'ref/round3/firmer_rest.png').convert('RGB'),(775,435)),('Last Mourner',f('others','last_mourner_rest'),(390,480)),('Rake today',f('others','rake_rest'),(840,412))]
C=[('today','today'),('light','c1'),('firmer','c3')];T=[('today','today'),('new','c3')]
beside('0_board_castaway.png',[(f'Castaway {t}',f(r,'castaway_rest'),(840,412)) for t,r in C]+others)
beside('0_board_bound_three.png',[(f'Bound Three {t}',f(r,'bound_three_rest'),(792,415)) for t,r in T]+others)
def stages(name,boss,runs,st):
    b=Image.new('RGB',(306*len(st)+6,350*len(runs)),(20,18,31));d=ImageDraw.Draw(b)
    for r,(t,run) in enumerate(runs):
        for c,(l,n) in enumerate(st): b.paste(f(run,f'near_{boss}_{n}'),(6+c*306,28+r*350));d.text((10+c*306,6+r*350),f'{t}: {l}',(244,241,234),font=F(16))
        for l,n in st:
            p=O/boss;p.mkdir(exist_ok=True);f(run,f'{boss}_{n}').save(p/f'{t}_{l.replace(" ","_")}.png',optimize=True)
    b.save(O/name,optimize=True)
stages('1_stages_castaway.png','castaway',C,[('rest','rest'),('windup','windup'),('fight','fight'),('jungle','stage2'),('high tide','stage3_a')])
stages('1_stages_bound_three.png','bound_three',T,[('rest','rest'),('windup','windup'),('fight','fight'),('straining','stage2_a'),('apart','apart')])

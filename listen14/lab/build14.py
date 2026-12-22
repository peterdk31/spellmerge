import build6 as b6; from build6 import *; import fightsim as fs
S='/tmp/claude-0/s/502369666628/scratchpad/'; H='/home/user/spellmerge'
O=pathlib.Path(S+'listen14'); O.mkdir(exist_ok=True); b6.OUT=O
mp=next(pathlib.Path(H).rglob('boss_broom.score.json')); q=[fs.mono(analyse.read(p)) for p in sorted(mp.parent.rglob('*.ogg'))]; n=min(map(len,q)); mus=sum(x[:n] for x in q)[N(40):]
def f(roots,pl,**k): fs.sim(fs.Bank(*roots),pl,seconds=17,music=mus,**k); m,M=fs.LAST; return ends(st((m+M)*db(-3)),.02,.8)
T=[]
for pl,nm in ((1,"ONE PLAYER"),(4,"FOUR PLAYERS")): T+=[(f"{nm}   1 before the batches",f([S+'old'],pl,elhit=False)),(f"{nm}   2 remade, not balanced",f([S+'ac'],pl)),(f"{nm}   3 remade and balanced",f([H],pl,status=-8)),("   ",gap(.5))]
b6.go(T,"balance_round14.mp4",-18.)
